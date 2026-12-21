extends "res://features/bridge/bridge_board.gd"
## The truck is a movable test load. All readouts use unscaled solver results.
signal moved(x:float)
signal inspected(id:int)

const PULL:="1478df"
const PUSH:="ec6b14"
const NEUTRAL:="96a8b9"
const BEND:="7845d5"
const NAMES:={"deck":"桥面","brace":"斜撑","beam":"横梁","pier":"桥墩"}

var mode:=0:
	set(value):
		mode=clampi(value,0,2)
		refresh()
## Shared peak absolute displacement for consistent scaling across experiments.
var range_dy:=0.0
var _gain:=1.0
var _dragging:=false
var inspect_parts:=false
var selected_part:=-1:
	set(value):
		selected_part=value
		queue_redraw()
var _start:=Vector2.ZERO

func _forces_visible()->bool:
	return mode==0 and run.phase=="inspect" and run.frame.has("reactions")

func _member_at(pos:Vector2)->int:
	var nearest:=-1
	var best:=INF
	for id in run.parts:
		var s:Dictionary=run.slots[id]
		var a:=_location(s.a)
		var b:=_location(s.b)
		var p:=Geometry2D.get_closest_point_to_segment(pos,a,b)
		var dist:=pos.distance_to(p)
		if dist>23:continue
		# Favour the middle of each member at a busy shared joint.
		var cost:=dist+6*p.distance_to((a+b)*.5)/a.distance_to(b)
		if cost<best:
			best=cost
			nearest=id
	return nearest

func _gui_input(event:InputEvent):
	if not run:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_dragging=event.pressed
		accept_event()
		if not event.pressed:
			if _tap>=0 and inspect_parts and _start.distance_to(event.position)<10:
				inspected.emit(_tap)
			_tap=-1
			return
		_start=event.position
		_tap=_member_at(_start) if inspect_parts else -1
		if _tap>=0:return
	elif event is InputEventMouseMotion:
		if not _dragging or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):return
		if _tap>=0 and _start.distance_to(event.position)<10:return
		_tap=-1
	else:
		return
	var x:float=(event.position.x/size.x-.13)*run.level.n/.74
	# The inspection trace includes the approach and departure. Lessons
	# keep both wheels on the deck for the support comparison.
	var edge:float=-AXLE if inspect_parts else .5
	moved.emit(clampf(x,edge,run.level.n-edge))
	accept_event()

func refresh():
	if not run or not run.frame.has("x"):return
	# Keep a single scale for *all* points, including the truck's axle contacts.
	# Discrete magnifications let small changes remain visible while dragging.
	var peak:=range_dy
	for d in run.frame.dy:peak=maxf(peak,absf(d))
	_gain=1.0
	if mode==2:
		for scale_factor in [50.0,20.0,10.0,5.0,2.0,1.0,.5,.2,.1,.05]:
			_gain=scale_factor
			if peak*_gain<=.39:break
	elif peak>.18:
		_gain=.18/peak
	super.refresh()
	mouse_default_cursor_shape=CURSOR_HSIZE

func _deflection(id:int)->float:
	return run.frame.dy[id]*_gain

func _paint(i:int)->Color:
	if mode==1:
		var f:float=run.frame.axial[i]
		return Color(NEUTRAL if absf(f)<EPS else (PULL if f>0 else PUSH))
	if run.slots[i].kind=="deck":return Color("ffab27" if mode==0 else "6586cb")
	return Color("7599b8")

func _bar(i:int):
	if i==selected_part:
		var s:Dictionary=run.slots[i]
		var a:=_location(s.a)
		var b:=_location(s.b)
		var half:=13 if s.kind=="deck" else (16 if s.kind=="pier" else 10)
		draw_set_transform(a,(b-a).angle())
		var box:=Rect2(0,-half,a.distance_to(b),2*half+4)
		draw_style_box(UI.box("2b375b",13),box.grow(7))
		draw_style_box(UI.box("ffdc42",11),box.grow(5))
		draw_set_transform(Vector2.ZERO)
	super._bar(i)

func _pair(center:Vector2,axis:Vector2,pull:bool,ink:Color):
	for sign_x in [-1,1]:
		var near:Vector2=center+axis*sign_x*2
		var far:Vector2=center+axis*sign_x*18
		_arrow(near if pull else far,far if pull else near,ink,4.0)

func _legend():
	var y:=_legend_y()
	_card(Vector2(145,y),258,46)
	_label("车重  %d"%run.tested,Vector2(69,y),20)
	draw_line(Vector2(124,y-11),Vector2(124,y+11),Color("c7d6ed"),2)
	_label("位置  %.2f 格"%run.frame.x,Vector2(197,y),19,"2457a3")
	var x:=size.x-16
	match mode:
		1:
			_card(Vector2(x-177,y),354,46)
			_pair(Vector2(x-318,y),Vector2.RIGHT,true,Color(PULL))
			_label("受拉",Vector2(x-268,y),20,"1056b2")
			_pair(Vector2(x-206,y),Vector2.RIGHT,false,Color(PUSH))
			_label("受压",Vector2(x-156,y),20,"b04b10")
			draw_circle(Vector2(x-103,y),7,Color(NEUTRAL),true,-1,true)
			_label("无轴力",Vector2(x-51,y),19,"495f76")
		2:
			_card(Vector2(x-163,y),326,46)
			draw_dashed_line(Vector2(x-308,y),Vector2(x-269,y),Color(UI.NAVY),3,7)
			_label("原桥面",Vector2(x-225,y),19)
			var zoom:="放大 %d 倍"%_gain if _gain>=1 else "缩小至 %d%%"%roundi(_gain*100)
			if _gain==1:zoom="原比例"
			_label("图示"+zoom,Vector2(x-95,y),19,BEND)

func _axial():
	var peaks:=[0.0,0.0]
	var names:=["",""]
	for i in run.parts:
		var force:float=run.frame.axial[i]
		if absf(force)<EPS:continue
		var k:=0 if force>0 else 1
		var s:Dictionary=run.slots[i]
		if absf(force)>peaks[k]:
			peaks[k]=absf(force)
			names[k]=NAMES[s.kind]
		var a:=_location(s.a)
		var b:=_location(s.b)
		var center:=a.lerp(b,.80 if s.kind=="pier" else .5)
		if s.kind=="deck":center.y+=5
		var axis:=a.direction_to(b)
		draw_line(center-axis*20,center+axis*20,_paint(i).darkened(.23),14,true)
		_pair(center,axis,force>0,Color.WHITE)
	var pos:=size*Vector2(.5,.9)
	if peaks[0]+peaks[1]==0:
		_card(pos,420,54)
		_label("所有积木的轴力为零，桥面仍可能弯曲",pos)
		return
	for k in 2:
		var tag:=pos+Vector2(-154 if k==0 else 154,0)
		var ink:="1056b2" if k==0 else "b04b10"
		_card(tag,290,58)
		_label(names[k] if names[k] else "—",tag-Vector2(107,0),19,ink)
		_label("最大拉力" if k==0 else "最大压力",tag-Vector2(21,0),19)
		_label(_reading(peaks[k]),tag+Vector2(81,0),23,ink)

func _mark_sag(at:int):
	var original:=_world(Vector2(at,0))
	var point:=_location(Vector2(at,0))
	var accent:=Color(BEND)
	draw_dashed_line(point,Vector2(point.x,size.y*.9),Color(BEND,.74),3,9)
	draw_line(original,point,accent,5,true)
	draw_circle(original,5,Color.WHITE,true,-1,true)
	draw_circle(point,14,Color.WHITE,true,-1,true)
	draw_circle(point,11,accent,true,-1,true)
	draw_circle(point,5,Color.WHITE,true,-1,true)

func _bending():
	var n:int=run.level.n
	var at:=0
	for i in n+1:
		if absf(run.frame.dy[i])>absf(run.frame.dy[at]):at=i
	var start:=_world(Vector2.ZERO)
	var end:=_world(Vector2(n,0))
	draw_dashed_line(start,end,Color.WHITE,6,11)
	draw_dashed_line(start,end,Color(UI.NAVY),3,11)
	var d:float=run.frame.dy[at]
	var moment:float=run.frame.moments[at]
	var tag:=size*Vector2(.5,.9)
	var where:="第 %d 格"%at
	_mark_sag(at)
	# A centered support can put equal peaks on either side of the truck.
	var other:=n-at
	if other!=at and absf(run.frame.dy[other]-d)<EPS and absf(run.frame.moments[other]-moment)<EPS:
		_mark_sag(other)
		where="第 %d、%d 格"%[mini(at,other),maxi(at,other)]
	_card(tag,size.x*.76,64)
	_label(where,tag-Vector2(297,0),20)
	_label("最大挠度",tag-Vector2(184,0),20)
	var value:="向下" if d>=0 else "向上"
	_label("%s  %.4f 格"%[value,absf(d)],tag-Vector2(32,0),23,BEND)
	draw_line(tag+Vector2(86,-14),tag+Vector2(86,14),Color("c7d6ed"),2)
	_label("此处弯矩  %+.2f"%moment,tag+Vector2(211,0),20)

func _draw():
	if not run or size.x<=0 or not run.frame.has("x"):return
	super._draw()
	match mode:
		1:_axial()
		2:_bending()
	_legend()

extends Control
## An interactive side view. Coordinates are in deck panels, with positive y down.
signal picked(index:int)
const Truck=preload("res://features/bridge/bridge_truck.gd")
const Scenery=preload("res://features/bridge/bridge_scenery.gd")
const Socket=preload("res://features/bridge/bridge_socket.gd")
const UI=preload("res://shared/ui/ui.gd")
const TINT={"deck":"ff9822","brace":"2283e4","beam":"0eac96","pier":"8b64ed"}
const GUIDE={"deck":"b75605","brace":"2267b5","beam":"087466","pier":"6942b5"}
const UP:="078978"
const DOWN:="bd365f"
const EPS:=1.0e-7
const PRESS:="6f42cc"
const AXLE:=preload("res://features/bridge/bridge_rules.gd").AXLE_OFFSET
var show_forces:=false:
	set(value):
		show_forces=value
		queue_redraw()
		_axle_layer.queue_redraw()
var _axle_layer:=Node2D.new()
var run
var filter:=""
var marked:=-1
var hover:=-1
var truck:=Truck.new()
var art:=Scenery.new()
var _tap:=-1

func setup(state):
	run=state
	clip_contents=true
	# The landscape is static; only the load diagram and truck animate.
	add_child(art)
	art.show_behind_parent=true
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.configure(run.index,run.level.n)
	add_child(truck)
	# The contact arrows have to be drawn over the turning wheels.
	add_child(_axle_layer)
	_axle_layer.draw.connect(_draw_axles)
	mouse_exited.connect(func():hover=-1;queue_redraw())
	resized.connect(refresh)
	refresh()

func _world(v:Vector2)->Vector2:
	return size*Vector2(.13+.74*v.x/run.level.n,.42+.225*v.y)

func _deflection(id:int)->float:
	if run.phase=="build":return 0.0
	return clampf(run.frame.dy[id]*1.45,-.24,.29)

func _location(v:Vector2)->Vector2:
	if v.y>1:return _world(v)
	var idx:int=roundi(v.x) if v.y==0 else run.level.n+1+floori(v.x)
	return _world(v+Vector2(0,_deflection(idx)))

func slot_center(i:int)->Vector2:
	var s:Dictionary=run.slots[i]
	# Keep the pier handle below the bottom chord, even if they cross.
	return _world(s.a.lerp(s.b,.815 if s.kind=="pier" else .5))

func _track(x:float)->Vector2:
	var unit:float=size.x*.74/run.level.n
	var target:=Vector2(size.x*.13+x*unit,size.y*.42-12)
	if x<=0 or x>=run.level.n:return target
	var i:=floori(x)
	target.y+=size.y*.225*lerpf(_deflection(i),_deflection(i+1),x-i)
	return target

func refresh():
	if not run:return
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if run.phase=="build" else Control.CURSOR_ARROW
	var unit:float=size.x*.74/run.level.n
	var x:float=(-.135 if run.level.n==4 else -.34) if run.phase=="build" else run.frame.x
	var back:=_track(x-AXLE)
	var front:=_track(x+AXLE)
	truck.position=(back+front)*.5
	truck.rotation=(front-back).angle()
	truck.scale=Vector2.ONE*unit*.01
	truck.configure(run.selected if run.phase=="build" else run.tested,x*100)
	_axle_layer.queue_redraw()
	queue_redraw()

func _enabled(i:int)->bool:
	return filter=="" or run.slots[i].kind==filter

func _nearest(pos:Vector2)->int:
	var best:=-1
	var closest:=INF
	for i in run.slots.size():
		if not _enabled(i):continue
		var s:Dictionary=run.slots[i]
		var d:=pos.distance_to(slot_center(i))
		# A tap on the bar works as well as the large circular snap point.
		var line:=Geometry2D.get_closest_point_to_segment(pos,_world(s.a),_world(s.b))
		var along:=pos.distance_to(line)
		if d>33 and along>17:continue
		var cost:=minf(d,along+minf(30,d*.32))
		if cost<closest:
			closest=cost
			best=i
	return best

func release_input():
	_tap=-1

func _gui_input(event:InputEvent):
	if not run or run.phase!="build":return
	if event is InputEventMouseMotion:
		var near:=_nearest(event.position)
		if hover!=near:
			hover=near
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		var hit:=_nearest(event.position)
		if event.canceled:release_input()
		elif event.pressed:_tap=hit
		else:
			var valid:=hit>=0 and hit==_tap
			_tap=-1
			if valid:picked.emit(hit)
		accept_event()

func _bar_face(w:float,h:float,y:float,col:Color):
	var cut:=minf(5,w*.25)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0,y-h+cut),Vector2(cut,y-h),Vector2(w-cut,y-h),Vector2(w,y-h+cut),
		Vector2(w,y+h-cut),Vector2(w-cut,y+h),Vector2(cut,y+h),Vector2(0,y+h-cut)]),col)

func _paint(i:int)->Color:
	if run.phase=="build":return Color(TINT[run.slots[i].kind])
	var u:float=run.frame.stress[i]
	if u>.98:return Color("f14646")
	if u>.72:return Color("ff9328")
	if u<.0001:return Color("97a7bd")
	return Color("18b491").lerp(Color("85ca41"),u*.84)

func _bar(i:int):
	var s:Dictionary=run.slots[i]
	var a:=_location(s.a)
	var b:=_location(s.b)
	var col:=_paint(i)
	var w:=a.distance_to(b)
	var deck:bool=s.kind=="deck"
	var pier:bool=s.kind=="pier"
	var height:=26.0 if deck else (32.0 if pier else 20.0)
	draw_set_transform(a,(b-a).angle())
	_bar_face(w,height*.5,4,col.darkened(.32))
	_bar_face(w,height*.5,0,col)
	draw_line(Vector2(5,-height*.5+2),Vector2(w-5,-height*.5+2),col.lightened(.37),3,true)
	if deck:
		draw_rect(Rect2(0,-12,w,9),Color("374962"))
		for j in 3:
			var dx:float=w/3
			draw_rect(Rect2(j*dx+dx*.26,-9,dx*.48,3),Color("ffffff"))
		for j in maxi(1,int(w/25)-1):
			Socket.paint(self,Vector2(w*(j+1)/maxi(2,int(w/25)),4),5.5,col)
	else:
		var count:=maxi(2,int(w/23))
		for j in range(1,count):
			Socket.paint(self,Vector2(w*j/count,-.5),6.5,col)
	draw_set_transform(Vector2.ZERO)
	if run.phase=="build" and (hover==i or marked==i):
		draw_line(a,b,Color("ffffff55"),height+5,true)
	if pier:
		draw_style_box(UI.box(col.darkened(.21).to_html(),6),Rect2(b-Vector2(30,9),Vector2(60,18)))
		draw_style_box(UI.box(col.lightened(.12).to_html(),5),Rect2(b-Vector2(24,18),Vector2(48,12)))

func _guide(i:int):
	var s:Dictionary=run.slots[i]
	var a:=_world(s.a)
	var b:=_world(s.b)
	var col:=Color(GUIDE[s.kind])
	var gap:bool=s.kind=="deck"
	if gap:draw_line(a,b,Color("fff5d6bd"),26,true)
	if s.kind=="pier":
		draw_style_box(UI.box("dcd6ff",7,"9270d4",2),Rect2(b-Vector2(28,8),Vector2(56,16)))
	draw_dashed_line(a,b,Color(col,.72 if gap else .49),4 if gap else 3,10.0)
	if hover==i or marked==i:draw_line(a,b,Color(col,.24),17,true)

func _handle(i:int):
	var s:Dictionary=run.slots[i]
	var pos:=slot_center(i)
	var highlighted:=i==hover or i==marked
	var radius:=20.0 if highlighted or s.kind in ["pier","deck"] else 14.0
	var tint:=Color(GUIDE[s.kind])
	if marked==i:
		draw_circle(pos,radius+9,Color("ffcf4075"),true,-1,true)
		draw_circle(pos,radius+5,Color("ffb11f"),true,-1,true)
	draw_circle(pos+Vector2(0,2),radius+2,Color(tint,.20),true,-1,true)
	draw_circle(pos,radius+1,tint,true,-1,true)
	draw_circle(pos,radius-1,tint if highlighted else Color("fffffff5"),true,-1,true)
	var ink:=Color.WHITE if highlighted else tint
	var d:=radius*.52
	draw_line(pos-Vector2(d,0),pos+Vector2(d,0),ink,3.5,true)
	if i not in run.parts:draw_line(pos-Vector2(0,d),pos+Vector2(0,d),ink,3.5,true)

func _label(content:String,pos:Vector2,px:int=20,ink:String=UI.NAVY):
	var width:=UI.BOLD.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var baseline:=(UI.BOLD.get_ascent(px)-UI.BOLD.get_descent(px))*.5
	draw_string(UI.BOLD,(pos+Vector2(-width*.5,baseline)).round(),content,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(ink))

func _card(center:Vector2,w:float,h:float,fill:String="ffffffef"):
	var dim:=Vector2(w,h)
	draw_style_box(UI.box(fill,15,"ffffff",1,4),Rect2(center-dim*.5,dim))

func _arrow(tail:Vector2,tip:Vector2,ink:Color,w:float,layer:CanvasItem=null):
	if layer==null:layer=self
	var axis:=tail.direction_to(tip)
	var base:=tip-axis*w*1.75
	var flare:=axis.orthogonal()*w
	layer.draw_line(tail,base+axis,ink,w,true)
	layer.draw_circle(tail,w*.5,ink,true,-1,true)
	layer.draw_colored_polygon(PackedVector2Array([tip,base+flare,base-flare]),ink)

func _reading(value:float,signed_value:bool=false)->String:
	if absf(value)<EPS:return "0"
	var sign_text:="" if not signed_value else ("+" if value>0 else "-")
	if absf(value)<.00005:return "约 0"
	return sign_text+(("%.4f" if absf(value)<.005 else "%.2f")%absf(value))

func _supports():
	var n:int=run.level.n
	var total:float=run.frame.weights.reduce(func(a,b):return a+b,0.0)
	var supports:={0:"左岸",n:"右岸"}
	for i in run.parts:
		var part:Dictionary=run.slots[i]
		if part.kind=="pier":
			var pos:=int(part.a.x)
			supports[pos]="桥墩" if run.level.piers.size()==1 else ("左桥墩" if pos<n*.5 else "右桥墩")
	for id in supports:
		var f:float=run.frame.reactions[id]
		var col:=UP if f>=0 else DOWN
		var p:=_location(Vector2(id,0))+Vector2(0,23)
		var length:=clampf(size.y*.24*absf(f)/maxf(total,EPS),21,size.y*.26)
		var foot:=p+Vector2(0,length)
		var tag:=Vector2(p.x,size.y*.9)
		if absf(f)>EPS:
			draw_dashed_line(foot+Vector2.DOWN*8,tag-Vector2(0,34),Color("ffffffac"),3,8)
			var a:=foot if f>0 else p
			var b:=p if f>0 else foot
			var d:=a.direction_to(b)
			var thickness:=minf(11,length*.31)
			_arrow(a-d,b+d*5,Color.WHITE,thickness+4)
			_arrow(a,b,Color(col),thickness)
		else:
			col="57677e"
		_card(tag,124,74)
		_label(supports[id],tag-Vector2(0,17),18)
		_label(_reading(f,true),tag+Vector2(0,12),25,col)

func _forces_visible()->bool:
	return show_forces and run.phase in ["run","result"] and run.frame.has("reactions")

# Reflect the same axle / bank boundary used by Rules.at. The other
# half of the truck's load stays on land during entry and exit.
func _loaded_axles()->Array[float]:
	var wheels:Array[float]=[]
	for offset in [-AXLE,AXLE]:
		var at:float=run.frame.x+offset
		if at>0 and at<run.level.n:wheels.append(at)
	return wheels

func _draw_axles():
	if not run or size.x<1 or not _forces_visible():return
	var length:=clampf(truck.scale.x*20.0,25,43)
	var width:=clampf(length*.22,6,8)
	for at in _loaded_axles():
		var tip:=_track(at)
		var tail:=tip-Vector2.DOWN*length
		_arrow(tail,tip+Vector2.DOWN*5,Color.WHITE,width+3,_axle_layer)
		_arrow(tail,tip,Color(PRESS),width,_axle_layer)

# The inspection graph leaves less headroom for the tallest truck.
func _legend_y()->float:
	return 26.0 if size.y<530 else 37.0

func _force_key():
	var center:=Vector2(size.x-280,_legend_y())
	_card(center,528,46)
	for i in 3:
		var ink:String=[PRESS,UP,DOWN][i]
		var p:=center+Vector2([-240,-61,52][i],0)
		var along:=Vector2.DOWN*(9 if i!=1 else -9)
		_arrow(p-along,p+along,Color(ink),6)
	var count:=_loaded_axles().size()
	var load_text:="轮压 %d × %.1f"%[count,run.tested*.5] if count>0 else "车轮在岸上"
	_label(load_text,center-Vector2(157,0),19,PRESS)
	_label("向上托",center-Vector2(13,0),19,UP)
	_label("向下拉",center+Vector2(102,0),19,DOWN)
	_label("含桥自重",center+Vector2(206,0),19)

func _draw():
	if not run or size.x<1:return
	var editing:bool=run.phase=="build"
	if editing:
		for i in run.slots.size():
			if _enabled(i) and i not in run.parts:_guide(i)
	var joints:={}
	for kind in ["pier","brace","beam","deck"]:
		for i in run.parts:
			var s:Dictionary=run.slots[i]
			if s.kind!=kind:continue
			_bar(i)
			joints[s.a]=true
			if kind!="pier":joints[s.b]=true
	for point in joints:
		var p:=_location(point)
		if point.y==0:p.y+=4
		Socket.paint(self,p,10,Color("384e6d"))
		Socket.paint(self,p,6.6,Color("c0e4fa"))
	if _forces_visible():
		_supports()
		_force_key()
	if editing:
		for i in run.slots.size():
			if _enabled(i) and (i not in run.parts or i==marked):_handle(i)
	elif run.phase=="result" and not run.report.ok:
		var weak:Dictionary=run.slots[run.report.weak]
		var p:=_location(weak.a).lerp(_location(weak.b),.82 if weak.kind=="pier" else .5)
		if weak.kind=="deck":p.y+=6
		draw_circle(p,24,Color("ff5c5444"),true,-1,true)
		draw_circle(p,18,Color("ffffff"),true,-1,true)
		draw_circle(p,15,Color("e43236"),true,-1,true)
		draw_line(p-Vector2(0,9),p+Vector2(0,2),Color.WHITE,4,true)
		draw_circle(p+Vector2(0,7),2,Color.WHITE)

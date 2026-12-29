extends Control
## UI hit testing follows the rendered miniature or its collision-avoiding
## caption. Every roster button remains available when the field is zoomed.
const Lens=preload("res://shared/rendering/operations/diorama.gd")
const Motion=preload("res://shared/rendering/operations/motion.gd")
const Gesture=preload("res://features/strategy/command_input.gd")
const Orders=preload("res://core/turns/operations/orders.gd")
const Plan=Orders.Plan
const Squad=Orders.Squad
const Arena=Orders.Arena
const Goals=Orders.Game.Goals
const FX=Motion.FX
const UI=FX.UI
const INK=["0e54b9","bb392d"]
const RIM=["75dbff","ffb092"]
const GOLD="ffce48"
const NAVY="112d49"
signal unit(id:int)
signal cell(index:int)
signal inspect(index:int)
var lens:=Lens.new()
var paint:=Control.new()
var navigator:=preload("res://features/turns/operations/navigator.gd").new()
var pointer:=Gesture.new()
var a:Arena
var orders:Orders
var state:Dictionary
var labels:={}
var sites:={}
var unloading:=Rect2()
var selected:=-1
var style:={}
var highlight:=0
var clock:=0.
var weather:=0
var _blockers:=[]
var _pulse:=0.
var _playing:=false
var _mask:=[]
var _range:=0.
var _post_names:=[]
var fronts:=[]
var boundary:=0.

func _ready():
	clip_contents=true
	mouse_filter=MOUSE_FILTER_STOP
	add_child(lens)
	add_child(paint)
	add_child(navigator)
	add_child(navigator.tab)
	for child in [lens,paint]:
		child.mouse_filter=MOUSE_FILTER_IGNORE
		child.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	paint.draw.connect(_paint)
	pointer.tapped.connect(_tap)
	pointer.pressed_long.connect(_inspect)
	pointer.panned.connect(_pan)
	pointer.pinched.connect(_pinch)
	resized.connect(_layout.call_deferred)

func _gui_input(event:InputEvent):
	if not a:return
	if navigator.watching:
		accept_event()
		return
	pointer.handle(event)
	if event is InputEventMouseButton or event is InputEventScreenTouch:accept_event()

func _inspect(at:Vector2):
	if _playing:return
	var id:=lens.pick(at)
	if id>=0:inspect.emit(id)

func _pan(start:Vector2,end:Vector2):
	lens.pan(end-start)
	_layout()

func _pinch(at:Vector2,delta:Vector2,ratio:float,_angle:float):
	lens.zoom_at(at,ratio,delta)
	_layout()

func zoom(factor:float):
	if not a:return
	if factor==0:lens.home()
	else:lens.zoom_at(size*.5,factor)
	_layout()

func pan_to(point:Vector2,minimum_zoom:=1.):
	lens.pan_to(point,minimum_zoom)
	_layout()

func opening():
	if not a or not a.expedition or lens.close>1.06:return
	# Begin with our deployment and the full depth of all three
	# objectives visible. Keep an explicitly chosen close-up.
	var base:=Vector2(a.grid.xy(a.board.marks[0]))
	var target:=Vector2(a.grid.xy(a.posts[0]))
	pan_to(base.lerp(target,.50),1.80)

func locate(id:int):
	if not a or id not in lens.active:return
	lens.focus_cell(state.cells[id])
	_layout()

func _tap(at:Vector2,twice:bool):
	if _playing:return
	if twice and orders and orders.tool=="" and selected in lens.active and at.distance_to(_car(selected))<38.:
		locate(selected)
		return
	if not orders or orders.tool.is_empty():
		for id in labels:
			if labels[id].has_point(at):
				unit.emit(id)
				return
		var hit:=-1
		var dist:=28.
		for id in lens.active:
			var d:=at.distance_to(_car(id))
			if d<dist:
				dist=d
				hit=id
		if hit>=0:
			unit.emit(hit)
			return
	if unloading.has_area() and unloading.has_point(at):
		cell.emit(a.board.marks[0])
		return
	for j in sites:
		if sites[j].has_point(at):
			cell.emit(a.anchor(j,0))
			return
	cell.emit(lens.pick(at))

func forecast(sim,show_paths:bool):
	boundary=Goals.perimeter(sim.area,sim.level) if sim.area.mode==Arena.M.DEFENSE else 0.
	fronts=Goals.forecast(sim) if show_paths else []

func display(map:Arena,s:Dictionary,climate:int,draft:Orders,record:Dictionary={},part:=-1.):
	a=map
	state=s
	weather=climate
	_post_names=a.labels()
	orders=draft
	selected=orders.selected if orders else -1
	if selected<0:highlight=0
	_playing=part>=0
	lens.present(map,s,climate,record,part)
	apply_layer()
	_layout()

func apply_layer():
	var id:=-1
	var origin:=-1
	var kit:=0
	_mask=[]
	if orders and selected>=0:
		kit=orders.game.kit
		if orders.draft.art==Plan.Art.SMOKE:_mask=[orders.draft.point]
		if highlight==2 and state.life[selected] and orders.draft.orders[selected].stance not in [Plan.Stance.REST,Plan.Stance.GUARD]:
			id=selected
			origin=orders.walks[id].stop
			_range=a.reach(id,origin,kit)
	if not _playing:
		var vision:int=weather if lens.outcome.is_empty() else a.weather(lens.outcome.no+1)
		lens.world.survey.show(a,state,vision,id,origin,kit,_mask,highlight==3)
	lens.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	paint.queue_redraw()

func progress(part:float):
	lens.sample(part)
	_layout()

func _process(dt:float):
	if not is_visible_in_tree() or not a:return
	pointer.step(dt)
	clock+=dt
	_pulse+=dt
	if _pulse>.05 and (_playing or selected>=0 or weather in [3,4,5]):
		_pulse=0.
		paint.queue_redraw()

func _car(id:int)->Vector2:
	var h:float=lens.bodies[id].scale.x*lens.pixel*sqrt(1.-lens.tilt*lens.tilt)
	return lens.project(lens.spots[id])-Vector2(0,h)

func _space(where:Vector2,extent:Vector2)->Rect2:
	var point:=where.clamp(extent*.5+Vector2.ONE*4,size-extent*.5-Vector2.ONE*4)
	return Rect2((point-extent*.5).round(),extent)

func _free(where:Vector2,extent:Vector2,offsets:Array)->Rect2:
	for delta in offsets:
		var rect:=_space(where+delta,extent)
		if _blockers.any(func(r):return r.intersects(rect.grow(2))):continue
		_blockers.append(rect)
		return rect
	return Rect2()

func _layout():
	if not a or size.x<50 or size.y<50:return
	labels={}
	sites={}
	_blockers=[]
	navigator.refresh(self)
	if navigator.visible:_blockers.append(navigator.get_rect().grow(5))
	if navigator.tab.visible:_blockers.append(navigator.tab.get_rect().grow(3))
	var bounds:=Rect2(Vector2.ZERO,size).grow(4)
	for id in lens.active:
		var mid:=_car(id)
		if bounds.has_point(mid):_blockers.append(Rect2(mid-Vector2(22,15),Vector2(44,30)))
	for j in 3:
		var beacon:=lens.project_cell(a.posts[j])
		_blockers.append(Rect2(beacon-Vector2(27,29),Vector2(54,47)))
	for ghost in Plan.Recon.memory(state,0):
		_blockers.append(Rect2(lens.project_cell(ghost[0])-Vector2.ONE*17,Vector2.ONE*34))
	unloading=Rect2()
	if a.transport():
		var camp:int=a.board.marks[0]
		var base:=lens.project_cell(camp)
		if bounds.has_point(base):
			var dx:=a.radius(camp)*lens.pixel+49.
			var dy:=a.radius(camp)*lens.pixel*lens.tilt+32.
			var offsets:=[Vector2(-dx,0),Vector2(0,dy),Vector2(0,-dy),Vector2(dx,0)]
			for offset in [dy,-dy,dy+36.,-dy-36.]:
				offsets.append_array([Vector2(-dx*.64,offset),Vector2(dx*.64,offset)])
			unloading=_free(base,Vector2(78,34),offsets)
	var ids:=lens.active.duplicate()
	if selected in ids:
		ids.erase(selected)
		ids.push_front(selected)
	for j in 3:
		var p:=lens.project_cell(a.posts[j])
		if not bounds.has_point(p):continue
		var tag:=Vector2(_post_names[j].length()*17+45,31)
		var off:=Vector2(tag.x*.5+maxf(29,lens.pixel*a.vicinity[j]+7),0)
		var spaces:=[off,-off,off+Vector2(0,-37),Vector2(-off.x,-37),off+Vector2(0,37),Vector2(-off.x,37),Vector2(0,-54),Vector2(0,47),Vector2(0,-85),Vector2(0,80)]
		var rect:=_free(p,tag,spaces)
		if rect.has_area():sites[j]=rect
	for id in ids:
		var here:=_car(id)
		if not bounds.has_point(here):continue
		var gap:=clampf(lens.bodies[id].scale.x*lens.pixel*1.41+17,32.,65.)
		var slots:=[Vector2(0,gap),Vector2(0,-gap),Vector2(-50,gap),Vector2(50,gap),Vector2(50,-gap),Vector2(-50,-gap),Vector2(73,0),Vector2(-73,0),Vector2(0,-gap-32),Vector2(0,gap+32)]
		for distance in [91.,119.,145.]:
			for d in [1.,-1.]:
				slots.append_array([Vector2(0,d*distance),Vector2(-70,d*distance),Vector2(70,d*distance),Vector2(d*distance,37),Vector2(d*distance,-37)])
		var rect:=_free(here,Vector2(78,29),slots)
		if rect.has_area():labels[id]=rect
	paint.queue_redraw()

func _box(rect:Rect2,color:String,rounding:=9):
	var key:=color+str(rounding)
	if not style.has(key):style[key]=UI.box(color,rounding)
	paint.draw_style_box(style[key],rect)

func _text(point:Vector2,title:String,dim:int,tint:="ffffff"):
	var dx:=UI.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,dim).x*.5
	paint.draw_string(UI.BOLD,(point+Vector2(-dx,dim*.35)).round(),title,HORIZONTAL_ALIGNMENT_LEFT,-1,dim,Color(tint))

func _circle(at:Vector2,r:float,tint:String,weight:=2.,dash:=false):
	var stretch:=Vector2(r,r*lens.tilt)
	var pts:=PackedVector2Array()
	for j in 61:
		var end:=at+Vector2.from_angle(TAU*j/60)*stretch
		if dash and j%2==1:paint.draw_line(pts[-1],end,Color(tint),weight,true)
		pts.append(end)
	if not dash:paint.draw_polyline(pts,Color(tint),weight,true)

func _path(id:int):
	if not state.life[id]:return
	var walk:Dictionary=orders.walks[id]
	var focus:=id==selected
	var future:=PackedVector2Array()
	var points:=PackedVector2Array()
	for i in walk.path.size():
		var p:=lens.project_cell(walk.path[i])
		if i<=walk.last:points.append(p)
		if i>=walk.last:future.append(p)
	var tint:=Color("fff075" if focus else "9ffcf9")
	if future.size()>1:
		for j in range(1,future.size()):
			var end:=future[j-1].lerp(future[j],.60)
			paint.draw_line(future[j-1],end,Color("13385ec4"),5,true)
			paint.draw_line(future[j-1],end,tint,2.7,true)
	if points.size()>1:
		paint.draw_polyline(points,Color("103454c7"),8 if focus else 6,true)
		paint.draw_polyline(points,tint,4.6 if focus else 2.8,true)
		for j in range(1,points.size(),maxi(2,a.scale)):
			var d:Vector2=points[j].direction_to(points[j-1])
			var head:Vector2=points[j]
			var pts:=PackedVector2Array([head+d.rotated(.60)*7,head,head+d.rotated(-.60)*7])
			paint.draw_polyline(pts,Color(NAVY),5,true)
			paint.draw_polyline(pts,tint,2.5,true)
		var dot:=fposmod(clock*4.,points.size()-1.)
		paint.draw_circle(points[floori(dot)].lerp(points[ceili(dot)],dot-floori(dot)),5,Color.WHITE)
	if focus and walk.path.size()>1:
		var stop:=points[-1]
		paint.draw_circle(stop,11,Color(NAVY))
		paint.draw_circle(stop,8,tint)
		paint.draw_circle(stop,3,Color(NAVY))
		var goal:=lens.project_cell(walk.path.back())
		if goal.distance_to(stop)>17:
			_circle(goal,15.,NAVY,7.)
			_circle(goal,15.,"fff075",3.)
		var via:int=orders.draft.orders[id].via
		if via>=0:
			var at:=lens.project_cell(via)
			paint.draw_circle(at,12,Color("134896"))
			_text(at,"经",16)

func _depot():
	# Project the exact reachable unloading cells, including irregular
	# edges on custom terrain. The label is also a large return target.
	if not a.transport():return
	var cells:Dictionary=a.bays[0]
	var dims:=Vector2(1,lens.tilt)*lens.pixel
	var bounds:=Rect2(Vector2.ZERO,size).grow(lens.pixel)
	for cell in cells:
		var center:=lens.project_cell(cell)
		if not bounds.has_point(center):continue
		var tile:=Rect2(center-dims*.5,dims)
		paint.draw_rect(tile,Color("24e9ed46"))
		var corner:=[tile.position,Vector2(tile.end.x,tile.position.y),tile.end,Vector2(tile.position.x,tile.end.y)]
		var origin:=a.grid.xy(cell)
		var side:=0
		for dir in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
			if not cells.has(a.grid.index(origin+dir)):
				paint.draw_line(corner[side],corner[(side+1)%4],Color("0a4773"),4.5,true)
				paint.draw_line(corner[side],corner[(side+1)%4],Color("88ffff"),2.5,true)
			side+=1
	if unloading.has_area():
		var hub:=lens.project_cell(a.board.marks[0])
		var direction:=hub.direction_to(unloading.get_center())
		var start:=hub+direction*lens.pixel*a.radius(a.board.marks[0])*lens.tilt
		paint.draw_line(start,unloading.get_center(),Color("0a4773"),4.5,true)
		paint.draw_line(start,unloading.get_center(),Color("95ffff"),2.,true)
		_box(unloading.grow(1.6),"95ffff")
		_box(unloading,"005d76",8)
		_text(unloading.get_center(),"卸货区",16)

func _warning():
	if boundary<=0:return
	var base:=lens.project_cell(a.board.marks[0])
	_circle(base,boundary*lens.pixel,"154988a6",7)
	_circle(base,boundary*lens.pixel,"9fffff",3.5,true)
	# A single arrow with a count for overlapping waves. Cloud trails
	# use the exact grid cells the simulation will visit this turn.
	var count:={}
	for wave in fronts:
		var start:int=wave.trail[0]
		count[start]=count.get(start,0)+1
	for wave in fronts:
		var start:int=wave.trail[0]
		if not count.has(start):continue
		var path:=PackedVector2Array()
		for cell in wave.trail:path.append(lens.project_cell(cell)+Vector2.UP*6)
		if path.size()>1:
			var ink:=Color("ff7254" if wave.arrives else "c4d7ff")
			paint.draw_polyline(path,Color(NAVY),7,true)
			paint.draw_polyline(path,ink,4,true)
			var v:=path[-1].direction_to(path[-2])
			var end:=PackedVector2Array([path[-1]+v.rotated(.6)*12,path[-1],path[-1]+v.rotated(-.6)*12])
			paint.draw_polyline(end,Color(NAVY),9,true)
			paint.draw_polyline(end,ink,5,true)
		if start in a.posts:
			var bubble:=path[0]+Vector2(-13,-21)
			Motion.puff(paint,bubble,.83,Motion.SKY)
			if count[start]>1:
				paint.draw_circle(bubble+Vector2(16,-8),11,Color(NAVY))
				_text(bubble+Vector2(16,-8),str(count[start]),16)
		count.erase(start)

func _travelled():
	# Only the player's footsteps belong on the end-of-round map.
	var t:Dictionary=lens.outcome
	for id in 5:
		var points:=PackedVector2Array()
		var prev:=-1
		for cell in t.paths[id]:
			if cell!=prev:points.append(lens.project_cell(cell))
			prev=cell
		if points.size()<2:continue
		var ink:=Color("ffca48" if t.halts[id]!="" or id in t.detours else "b4ffff")
		paint.draw_polyline(points,Color("163653b5"),6,true)
		paint.draw_polyline(points,ink,2.7,true)
		paint.draw_circle(points[0],6,Color(NAVY))
		paint.draw_circle(points[0],4,ink)
		for i in range(1,points.size(),2*a.scale):
			var v:=points[i].direction_to(points[i-1])
			paint.draw_polyline(PackedVector2Array([points[i]+v.rotated(.7)*6,points[i],points[i]+v.rotated(-.7)*6]),ink,2.6,true)

func _posts():
	for j in 3:
		var p:=lens.project_cell(a.posts[j])
		if a.tab=="armor":p.x-=lens.pixel*.5
		var owner:int=state.owners[j]
		var color:String=GOLD if owner<0 else RIM[owner]
		_circle(p,lens.pixel*a.vicinity[j],"16344393",5)
		_circle(p,lens.pixel*a.vicinity[j],color,3,true)
		if not sites.has(j):continue
		var rect:Rect2=sites[j]
		var fill:String=NAVY if owner<0 else INK[owner]
		paint.draw_line(p+p.direction_to(rect.get_center())*14.,rect.get_center(),Color("172745a3"),2,true)
		_box(rect.grow(1.8),color,10)
		_box(rect,fill,8)
		var icon:=rect.position+Vector2(17,15)
		paint.draw_circle(icon,11,Color("ffdb80"))
		_text(icon,str(j+1),15,"643400")
		_text(rect.get_center()+Vector2(12,0),_post_names[j],16)

func _pieces():
	var now:=state
	if _playing and lens.motion>.80:now=lens.outcome.after
	for id in lens.active:
		var foot:=lens.project(lens.spots[id])
		if id==selected:
			var r:float=lens.bodies[id].scale.x*lens.pixel*1.85+3.*sin(clock*3.)
			_circle(foot,r,"193657",7.)
			_circle(foot,r,"ffed6a",4.)
		if not labels.has(id):
			paint.draw_circle(_car(id),6,Color(RIM[id/5]))
			continue
		var rect:Rect2=labels[id]
		var pt:=rect.get_center()
		var hp:int=now.life[id]
		var from:=_car(id)
		paint.draw_line(pt,pt.lerp(from,.7),Color("142c4dbe"),2,true)
		_box(rect.grow(1.7),GOLD if selected==id else "ffffffdf",10)
		_box(rect,INK[id/5],8)
		_text(pt-Vector2(0,3),Squad.SHORT[id%5]+" "+str(hp),15)
		var bar:=Rect2(rect.position+Vector2(7,22),Vector2(64,4))
		_box(bar,"0a254b94",2)
		bar.size.x*=float(hp)/Squad.HEALTH[id%5]
		_box(bar,"76ffcb" if 2*hp>Squad.HEALTH[id%5] else GOLD,2)
		if now.load[id]>0:FX.parcel(paint,pt+Vector2(37,-11),10.)
	for ghost in Plan.Recon.memory(now,0):
		var p:=lens.project_cell(ghost[0])
		paint.draw_circle(p,16,Color("7b3845cd"))
		paint.draw_arc(p,16,0,TAU,26,Color("ffbc9f"),2,true)
		_text(p,"?",20)
	if _playing:Motion.paint(paint,lens)
	else:
		for cloud in state.clouds:Motion.puff(paint,lens.project_cell(cloud.at)-Vector2(0,18),1.,Motion.SKY)

func _paint():
	if not a or size.y<20:return
	FX.air(paint,weather,clock)
	_depot()
	_warning()
	if orders:
		if highlight==1:
			for id in 5:
				if id!=selected:_path(id)
		if highlight==2 and state.life[selected] and orders.draft.orders[selected].stance not in [Plan.Stance.REST,Plan.Stance.GUARD]:
			_circle(lens.project_cell(orders.walks[selected].stop),lens.pixel*_range,"ffdfa5",3,true)
		if orders.draft.art in [Plan.Art.SMOKE,Plan.Art.SCAN]:
			var scanning:bool=orders.draft.art==Plan.Art.SCAN
			var point:=lens.project_cell(orders.draft.point)
			_circle(point,lens.pixel*a.scale*(8 if scanning else 3),"9ffbff" if scanning else "ffffff",3,true)
			if not scanning:Motion.fog(paint,lens,orders.draft.point)
			else:paint.draw_arc(point,12,0,TAU,18,Color("ccffff"),4,true)
		_path(selected)
		if highlight==3:
			var goal:=lens.project_cell(orders.walks[selected].stop)
			var foes:=orders.exposure()
			for foe in foes:
				var point:=_car(foe)
				paint.draw_dashed_line(point,goal,Color("752130"),5,8)
				paint.draw_dashed_line(point,goal,Color("ff9b81"),2.4,8)
			if foes:
				paint.draw_arc(goal,17,0,TAU,24,Color("fff5d2"),5,true)
				paint.draw_arc(goal,17,0,TAU,24,Color("ff4838"),3,true)
	elif not _playing and not lens.outcome.is_empty():_travelled()
	_posts()
	_pieces()

extends Control
## Classroom input ends here. No reference to the command desk or camera.
signal inspected(cell:int)
const Mini=preload("res://features/battle/field_minimap.gd")
const Reader=preload("res://core/strategy/terrain_reader.gd")
const UI=preload("res://shared/ui/ui.gd")
const LINES=[Color("06fff3"),Color("ff8524")]
const SIDE:=368
var reader:Reader
var sim
var picture:ImageTexture
var selected:=-1
var show_paths:=false
var _finger:=-1

func setup(s,r:Reader):
	name="StudyMap"
	reader=r
	sim=s
	picture=Mini.terrain(s.board)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size=Vector2.ONE*SIDE
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	clip_contents=true
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	accessibility_name="上北下南。轻点或拖动查看地形，不会派出队伍。"
	selected=reader.end

func _gui_input(event):
	if event is InputEventScreenTouch:
		if not event.pressed:
			if event.index==_finger:_finger=-1
			return
		if _finger!=-1:return
		_finger=event.index
	elif event is InputEventScreenDrag:
		if _finger!=event.index:return
	elif event is InputEventMouseButton:
		if not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:return
	elif event is InputEventMouseMotion:
		if (event.button_mask&MOUSE_BUTTON_MASK_LEFT)==0:return
	else:return
	accept_event()
	var point:Vector2=event.position
	if not Rect2(Vector2.ZERO,size).has_point(point):return
	var cell:=Vector2i(point*sim.n/size)
	inspected.emit(cell.x+cell.y*int(sim.n))

func _point(cell:int)->Vector2:
	return (Vector2(cell%sim.n,cell/sim.n)+Vector2.ONE*.5)*size/sim.n

func _pin(cell:int,label:String,team:=-1):
	var at:=_point(cell)
	var pin:=at.clamp(Vector2.ONE*13,size-Vector2.ONE*13)
	if label=="起" and at.distance_to(_point(sim.board.marks[0]))<28:
		pin.y+=-26 if at.y>45 else 26
		draw_circle(at,4,Color.WHITE)
	var color:Color=Mini.TEAMS[team] if team>=0 else Mini.GOLD
	if at!=pin:draw_line(at,pin,Mini.INK,3.0)
	draw_circle(pin,13,Mini.INK,true,-1,true)
	draw_circle(pin,11,color,true,-1,true)
	var ink:=Color.WHITE if team>=0 else Mini.INK
	draw_string(UI.BOLD,pin+Vector2(-11,5),label,HORIZONTAL_ALIGNMENT_CENTER,22,15,ink)

func _routes():
	for i in reader.routes.size():
		var pts:=PackedVector2Array()
		for cell in reader.routes[i].path:pts.append(_point(cell))
		if pts.size()<2:continue
		# Wider first trace remains visible where both paths overlap.
		if i==0:
			draw_polyline(pts,Mini.INK,10,true)
			draw_polyline(pts,LINES[0],7,true)
		else:
			draw_polyline(pts,Mini.INK,4,true)
			draw_polyline(pts,LINES[1],2.8,true)
	if reader.start>=0:_pin(reader.start,"起")
	var dest:=_point(reader.end)
	draw_arc(dest,17,0,TAU,48,Mini.INK,4,true)
	draw_arc(dest,17,0,TAU,48,Color.WHITE,2,true)

func _draw():
	if not picture:return
	draw_texture_rect(picture,Rect2(Vector2.ZERO,size),false)
	for u in sim.units:
		if not u.active or u.get("respawn",0) or (u.kind==4 and u.wait):continue
		var at:Vector2=(Vector2(u.pos.x,u.pos.z)+Vector2.ONE*.5)*size/sim.n
		var radius:=5 if u.kind==2 else 3
		draw_circle(at,radius+1,Color.WHITE,true,-1,true)
		draw_circle(at,radius,Mini.TEAMS[u.team],true,-1,true)
	if show_paths:_routes()
	for side in 2:_pin(sim.board.marks[side],["蓝","红"][side],side)
	if reader.armor:
		for i in 3:_pin(reader.targets[i][1],["A","B","C"][i],sim.owners[i])
	elif sim.mode!=Reader.M.Id.DEFENSE:
		_pin(sim.board.marks[2],"旗" if sim.mode==Reader.M.Id.CAPTURE else "中",sim.owners[0] if reader.rts and sim.mode==Reader.M.Id.CAPTURE else -1)
	if reader.rts:
		for i in 2:_pin(sim.board.posts[i],["北","南"][i],sim.post_owners[i])
	if selected>=0:
		var at:=_point(selected)
		var radius:=maxf(7,1+size.x/sim.n*.56)
		if selected in sim.board.marks or selected in sim.board.get("posts",[]) or selected in sim.board.get("flags",[]) or reader.armor and reader.end==selected:radius=14
		var rect:=Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2)
		draw_rect(rect,Mini.INK,false,4,true)
		draw_rect(rect,Color.WHITE,false,2,true)
	draw_rect(Rect2(Vector2.ZERO,size),Mini.INK,false,3)

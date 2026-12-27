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
var lesson:=-1
var finding:=false
var guess:=-1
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

func focus_hint()->String:
	if finding:return "上方是北   ·   试着在图上点出答案"
	match lesson:
		0:return "金圈   ·   中央旗和两座补给站" if reader.rts else "金圈   ·   上下路转弯点和黄旗"
		1:return "从中央粮点找回蓝营的路"
		3:return "金圈   ·   山顶的中央旗"
		4:return "从中央泉眼找回蓝营的路"
	return "金圈是营前路口   ·   建塔后显示白圈" if reader.rts else "白圈是塔的范围   ·   找找重叠的地方"

# A location question belongs only to the pre-match map. No camera, order,
# placement, answer or seal in the live game is changed by pointing at it.
func find_prompt()->String:
	match lesson:
		0:return "轻车去争旗。请点出收集积木的北补给站。" if reader.rts else "点出上路的转弯点。哪一边是北？"
		1:return "伙伴带着粮食，送到哪里才得分？"
		2:return "从浮桥往蓝营看。点一点蓝营前的路口。"
		3:return "点出翻过山坡后要守住的那面旗。"
		4:return "山下有水。请点出伙伴们取水的泉眼。"
	return "沿着云团来时的路，找到它们出发的红营。"

func find_target()->int:
	match lesson:
		0:return int(sim.board.posts[0]) if reader.rts else sim.route_turn(1)
		1:return int(sim.board.marks[0])
		5:return int(sim.board.marks[1])
	return focus_cell()

func found()->bool:
	# A fingertip-sized tolerance independent of the number of cells.
	return guess>=0 and _point(guess).distance_to(_point(find_target()))<=22.0

func find_feedback()->String:
	if guess<0:return find_prompt()
	if not found():
		match lesson:
			0:return "再找找。北在地图上方，看看旗的上面。"
			1:return "还差一点。我们是蓝队，找一找蓝色的营地。"
			2:return "沿着中间的路靠近蓝营，点营地右边的金圈。"
			3:return "山路很多，先找中间写着“旗”的圆点。"
			4:return "泉眼在地图中央，找一找金圈里的“中”字。"
		return "跟着小路往右看，找一找写着“红”的圆点。"
	match lesson:
		0:return "找到了！北站供积木，中央旗给分数。" if reader.rts else "找到了！走上路要先到这里，再拐向黄旗。"
		1:return "找到了！装粮在中央，送回左边的蓝营才得分。"
		2:return "找到了！从这里往回看，哪两条路最接近？"
		3:return "找到了！观察先到山顶的伙伴能守多久。"
		4:return "找到了！从泉眼往左，还要走一段才能到蓝营。"
	return "找到了！从红营到蓝营还有一段路，冰晶可以再等等。"

func focus_cell()->int:
	if lesson in [2,5]:return int(sim.board.marks[0])+4
	if lesson==0 and not reader.rts:return sim.route_turn(1)
	return int(sim.board.marks[2])

func _spot(cell:int):
	var at:=_point(cell)
	draw_arc(at,18,0,TAU,48,Mini.INK,6,true)
	draw_arc(at,18,0,TAU,48,Mini.GOLD,3,true)

func _spots():
	if lesson in [2,5]:
		if reader.rts or (finding and lesson==2):_spot(focus_cell())
		for u in sim.units:
			if u.team!=0 or u.kind!=2 or not u.active or u.repair or u.get("left",0):continue
			if reader.rts and u.design!="tower":continue
			var radius:=Reader.S.Fire.reach(u) if reader.rts else sqrt(Reader.World.TOWER_RANGE_SQUARED)
			var at:=_point(u.origin)
			radius*=size.x/sim.n
			draw_circle(at,radius,Color("207fff38"),true,-1,true)
			draw_arc(at,radius,0,TAU,64,Color.WHITE,2,true)
		return
	_spot(sim.board.marks[2])
	if lesson in [1,4]:_spot(sim.board.marks[0])
	if lesson==0:
		if reader.rts:
			for station in sim.board.posts:_spot(station)
		else:
			for i in [1,2]:_spot(sim.route_turn(i))

func _draw():
	if not picture:return
	draw_texture_rect(picture,Rect2(Vector2.ZERO,size),false)
	if lesson>=0:_spots()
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
	if finding and guess>=0:
		var at:=_point(find_target() if found() else guess)
		draw_arc(at,22,0,TAU,48,Mini.INK,6,true)
		draw_arc(at,22,0,TAU,48,Color("77ffbb" if found() else "ff922c"),3,true)
	if selected>=0 and lesson<0:
		var at:=_point(selected)
		var radius:=maxf(7,1+size.x/sim.n*.56)
		if selected in sim.board.marks or selected in sim.board.get("posts",[]) or selected in sim.board.get("flags",[]) or reader.armor and reader.end==selected:radius=14
		var rect:=Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2)
		draw_rect(rect,Mini.INK,false,4,true)
		draw_rect(rect,Color.WHITE,false,2,true)
	draw_rect(Rect2(Vector2.ZERO,size),Mini.INK,false,3)

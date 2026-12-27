extends Control
## One overlay per canvas. Use the displayed, interpolated model positions
## for selections and the fixed simulation cells for routes and objectives.
const UI=preload("res://shared/ui/ui.gd")
const S=preload("res://core/strategy/strategy_sim.gd")
const Pointer=preload("res://features/strategy/command_input.gd")
const Preview=preload("res://features/strategy/route_preview.gd")
var preview:=Preview.new()
const INK=Color("112e51e8")
const SIDES=[Color("46b1ff"),Color("ff6a55")]
const MINT=Color("52f6bd")
const SUN=Color("ffe080")
const WHITE=Color.WHITE
var p
var _last_camera:Transform3D
var _last_span:=0.0
var _drawing:=false
var _slots:=[]
var _dx:Vector2
var _dz:Vector2

func setup(page):
	p=page
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	offset_left=p.canvas.offset_left
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true

func _process(_dt):
	if p==null or not is_instance_valid(p.stage):return
	var cam:Camera3D=p.stage.cam
	if _last_camera!=cam.transform or _last_span!=cam.size or p.playing or _drawing or p.pointer.state==Pointer.State.BOX:
		_last_camera=cam.transform
		_last_span=cam.size
		queue_redraw()

func pt(v:Vector3)->Vector2:
	return p.stage.cam.unproject_position(v)

func _cell(i:int)->Vector2:
	return pt(p.stage.cell(i))

func _ring(center:Vector2,r:float,ink:Color,width:=2.3,dash:=false):
	var path:=PackedVector2Array()
	for i in 49:
		var theta:=TAU*i/48
		path.append(center+r*(cos(theta)*_dx+sin(theta)*_dz))
	if dash:
		for i in range(0,48,2):draw_line(path[i],path[i+1],ink,width,true)
	else:draw_polyline(path,ink,width,true)

func _pill(at:Vector2,title:String,color:Color,priority:=false):
	var font:=UI.BOLD
	var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+20
	var rect:=Rect2(at-Vector2(width/2,14),Vector2(width,28))
	if not Rect2(Vector2.ZERO,size).intersects(rect):return
	for row in _slots:
		if rect.intersects(row) and not priority:return
	_slots.append(rect)
	draw_style_box(UI.box("143255ef",10),rect)
	draw_string(font,rect.position+Vector2(10,20),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)

func _bar(at:Vector2,fraction:float,color:Color,w:=45.0):
	var start:=at-Vector2(w*.5,0)
	draw_rect(Rect2(start-Vector2(2,2),Vector2(w+4,9)),INK)
	draw_rect(Rect2(start,Vector2(w*clampf(fraction,0,1),5)),color)

func _line(path:PackedVector2Array,tint:Color):
	if path.size()<2:return
	draw_polyline(path,INK,5,true)
	draw_polyline(path,tint,2.7,true)
	draw_circle(path[-1],6,INK)
	draw_circle(path[-1],4,tint)

func _landmarks(s):
	var b:Dictionary=s.board
	var editing:bool=p.sim==null
	var wide:bool=p.stage.cam.size>48
	for i in 2:
		var mark:=_cell(b.posts[i])
		var owner:int=s.post_owners[i]
		var color:Color=SIDES[owner] if owner>=0 else MINT
		_ring(mark,2.6,Color(color,.8),2)
		var height:=clampf(_dz.length()*2.3+18,24,82)
		var title:String=["北补给站","南补给站"][i]
		if owner>=0:title+=("  蓝" if owner==0 else "  红")
		_pill(mark-Vector2(0,height),title,color)
		if s.post_control[i]!=0:
			_bar(mark-Vector2(0,height-17),absf(s.post_control[i])*.01,SIDES[0 if s.post_control[i]>0 else 1],62)
	for i in b.flags.size():
		var mark:=_cell(b.flags[i])
		var owner:int=s.owners[i]
		var color:Color=SIDES[owner] if owner>=0 else SUN
		_ring(mark,3.6,color,2.2,true)
		if b.flags.size()==1:_pill(mark-Vector2(0,40),"中央据点",color)
		if s.control[i]!=0:_bar(mark+Vector2(0,12),absf(s.control[i])*.01,SIDES[0 if s.control[i]>0 else 1],52)
	if s.mode in [S.Modes.Id.CRYSTAL,S.Modes.Id.TRANSPORT]:
		_pill(_cell(b.marks[2])-Vector2(0,42),"物资" if s.mode==0 else "建材",SUN)
	for i in 2:
		var pin:=_cell(b.mines[i])
		draw_circle(pin,6,INK)
		draw_circle(pin,4,SUN)
		if editing or not wide:_pill(pin-Vector2(0,28),"积木堆",SUN)
		if editing or wide:_pill(_cell(b.marks[i])+Vector2(0,20),["蓝营","红营"][i],SIDES[i])

func _routes(s,list:Array):
	preview.refresh(s)
	for id in list:
		var u:Dictionary=s.units[id]
		var at:=pt(p.stage.pawns[id].root.position)
		_ring(at,1.32 if u.kind in [0,2] else .88,INK,6)
		_ring(at,1.32 if u.kind in [0,2] else .88,SUN,3)
		if list.size()<=4:
			var reach:=S.Fire.reach(u)
			if u.design=="station":reach=5
			if reach>0 and not u.offline and not u.left:
				_ring(at,reach,Color("29395790"),3.9,true)
				_ring(at,reach,SUN,1.9,true)
		if u.marching and not preview.replaced.has(id):
			var points:=PackedVector2Array([at])
			for cell in Preview.bends(s.board,u.path,u.index+1):points.append(_cell(cell))
			_line(points,MINT)
			at=points[-1]
		var anchor:int=u.dest
		for j in range(1,u.jobs.size()):
			var job:Dictionary=u.jobs[j]
			if job.action not in S.Duties.GROUND or preview.replaced.has(id):continue
			var next:=_cell(job.target)
			_forecast(s,at,s.grid.path(anchor,job.target,u.broad),SUN)
			_pill(next,str(j+1),SUN)
			anchor=job.target
			at=next
		if u.rally>=0:
			_line(PackedVector2Array([at,_cell(u.rally)]),MINT)
			_pill(_cell(u.rally),"集结",MINT)
		if u.lock_id>=0:draw_dashed_line(pt(u.pos),pt(s.units[u.lock_id].pos),SIDES[1],2,8,true,true)
	for id in preview.lines:
		var steps:Array=preview.lines[id]
		for j in steps.size():
			var leg:Dictionary=steps[j]
			if leg.path.is_empty():continue
			var start:=_cell(leg.path.front())
			if j==0 and preview.replaced.has(id):start=pt(s.units[id].pos)
			_forecast(s,start,leg.path,SUN)
			var label:String=S.Orders.CAPTIONS[leg.action]
			if steps.size()>1:label+=" "+str(j+1)
			if preview.lines.size()<5:_pill(_cell(leg.end),label,SUN)
	for order in s.logbook.pending:
		if order.team!=0 or order.target<0:continue
		var dest:int=order.target
		if order.action in ["focus","repair","escort"]:dest=s.grid.cell_at(s.units[dest].pos)
		elif order.action not in ["rally","build","harvest"]:continue
		var at:=_cell(dest)
		for id in order.ids:draw_dashed_line(pt(s.units[id].pos),at,SUN,2.5,9,true,true)
		_pill(at,S.Orders.CAPTIONS[order.action],SUN)
	if p.orders.action=="build":
		_ring(_cell(s.board.marks[0]),clampi(s.n/4,8,15),MINT,3,true)
		for i in 2:
			if s.post_owners[i]==0:_ring(_cell(s.board.posts[i]),8,MINT,3,true)
		if p.orders.ghost>=0:
			var spot:=_cell(p.orders.ghost)
			var tint:=MINT if p.orders.problem.is_empty() else SIDES[1]
			_ring(spot,1.1,tint,4)
			_pill(spot-Vector2(0,42),S.R.NAMES[p.orders.building],tint,true)

func _forecast(s,at:Vector2,road:Array,tint:Color):
	for id in Preview.bends(s.board,road,1):
		var next:=_cell(id)
		draw_dashed_line(at,next,INK,5,9,true,true)
		draw_dashed_line(at,next,tint,2.6,9,true,true)
		at=next
	draw_circle(at,6,INK)
	draw_circle(at,4,tint)

func _units(s,list:Array):
	var view:=Rect2(Vector2.ZERO,size).grow(50)
	for u in s.units:
		var a:Dictionary=p.stage.pawns[u.id]
		if not a.root.visible:continue
		var v:Vector3=a.root.position
		var at:=pt(v)
		if not view.has_point(at):continue
		if u.kind!=4 and u.design!="hq":
			draw_circle(at,5,INK)
			draw_circle(at,3.6,SIDES[u.team])
		var above:=pt(v+Vector3.UP*(2.7 if u.kind==2 else 1.65))-Vector2(0,10)
		if u.left>0:
			_bar(above,1.0-float(u.left)/S.R.TIME[u.design],SUN)
		elif u.repair>0:
			_bar(above,1.0-float(u.repair)/u.repair_total,MINT)
		elif u.max_hp>0 and (u.hp<u.max_hp or u.id in list):
			_bar(above,float(u.hp)/u.max_hp,SIDES[u.team] if u.hp*3>=u.max_hp else Color("ff8a32"))
		if u.kind==2 and u.design!="hq" and p.stage.cam.size<35:
			_pill(above-Vector2(0,19),S.R.NAMES[u.design],SIDES[u.team])
		elif u.id in list and list.size()<=3:
			_pill(above-Vector2(0,19),S.R.NAMES[u.design],SUN)
		elif u.team==0 and u.offline and u.repair==0:_pill(above-Vector2(0,19),"抢修",SIDES[1])

func _draw():
	var s=p.sim if p.sim!=null else p.prep.preview
	if s==null or p.stage.pawns.size()!=s.units.size():return
	_dx=pt(Vector3.RIGHT)-pt(Vector3.ZERO)
	_dz=pt(Vector3.BACK)-pt(Vector3.ZERO)
	_slots.clear()
	if p._prior_camera.is_empty():
		_landmarks(s)
		if p.sim!=null:
			var list:Array=p.orders.ids()
			_routes(s,list)
			_units(s,list)
	_drawing=p.pointer.state==Pointer.State.BOX
	if _drawing:
		var rect:=Rect2(p.pointer.start,p.pointer.point-p.pointer.start).abs()
		draw_rect(rect,Color("318cf637"))
		draw_rect(rect,WHITE,false,2)

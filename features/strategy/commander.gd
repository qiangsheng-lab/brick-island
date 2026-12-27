extends RefCounted
## Translate gestures to orders. All positions here are canvas-local. No UI
## operation changes a unit directly, including paused placement previews.
const Groups=preload("res://features/strategy/squads.gd")
const S=preload("res://core/strategy/strategy_sim.gd")
const R=S.R
const O=S.Orders
const TARGETS={"attack_move":"点地面，沿途迎战","escort":"点要护送的蓝队单位","focus":"点一个红队目标",
	"repair":"点受损单位或施工中的建筑","rally":"点地面设置新单位的集结点","move":"点地面移动"}
var p
var group:=Groups.new()
var site:=-1
var action:=""
var building:=""
var ghost:=-1
var candidate:=-1
var problem:=""
var wheel:Control
var last_command:=""

func reset():
	group=Groups.new()
	site=-1
	last_command=""
	_clear_target()

func _clear_target():
	if is_instance_valid(wheel):
		wheel.hide()
		wheel.queue_free()
		wheel=null
	action=""
	building=""
	ghost=-1
	candidate=-1
	problem=""
	p.stage.select(-1)

func cancel()->bool:
	if not action.is_empty() or is_instance_valid(wheel):
		_clear_target()
		p._update_score()
		return true
	return false

func ids()->Array:
	return [site] if site>=0 else group.ids

func prune():
	group.prune(p.sim.units)
	if site>=0 and not p.sim.units[site].active:site=-1
	if p.focus_i>=0 and not p.sim.units[p.focus_i].active:p.focus_i=-1
	if (not action.is_empty() or is_instance_valid(wheel)) and ids().is_empty():_clear_target()

func choose(list:Array):
	_clear_target()
	if not p.replaying and p.focus_i>=0 and p.focus_i not in list:p.focus_i=-1
	group.select(p.sim.units,list)
	site=-1
	if list.size()==1 and p.sim.units[list[0]].kind==2:site=list[0]
	p._update_score()

func home():
	choose([p.sim.economy.headquarters[0]])
	p.locate(p.sim.board.marks[0])
	p.stage.zoom=maxf(1.25,p.sim.n/19.0)
	p.stage.focus.x=clampf(p.stage.focus.x+6,0,p.sim.n-1)
	p.stage.update_camera()

func squad(index:int,save:bool):
	if save:
		if group.save(index):
			p.host.toast("已编入 %d 队，共 %d 个单位"%[index+1,group.ids.size()])
		else:p.host.toast("先选中队员或车辆，再长按队号")
	elif group.recall(p.sim.units,index):
		site=-1
		_clear_target()
		var u:Dictionary=p.sim.units[group.ids[0]]
		p.locate(p.sim.grid.cell_at(u.pos))
	else:p.host.toast("选中单位后，长按队号保存编队")
	p._update_score()

func _pick(at:Vector2)->int:
	var best:=-1
	var near:=INF
	for i in p.stage.pawns.size():
		var pawn:Dictionary=p.stage.pawns[i]
		if not pawn.root.visible:continue
		var u:Dictionary=p.sim.units[i]
		var root:Vector3=pawn.root.position
		var bottom:Vector2=p.stage.cam.unproject_position(root)
		var height:=2.3 if u.kind==2 else .95
		var top:Vector2=p.stage.cam.unproject_position(root+Vector3.UP*height)
		var d:float=at.distance_to(Geometry2D.get_closest_point_to_segment(at,bottom,top))
		var radius:=clampf(p.canvas.size.y/p.stage.cam.size*(1.1 if u.kind==2 else .82),17,54)
		if d<=radius and d<near:
			best=i
			near=d
	return best

func _visible(id:int)->bool:
	var pawn:Dictionary=p.stage.pawns[id]
	if not pawn.root.visible:return false
	var screen:Vector2=p.stage.cam.unproject_position(pawn.root.position)
	return Rect2(Vector2.ZERO,p.canvas.size).has_point(screen)

func _select(id:int,twice:bool):
	var u:Dictionary=p.sim.units[id]
	if twice and u.kind!=2:
		var same:=[]
		for member in p.sim.units:
			if member.team==0 and member.design==u.design and member.active and _visible(member.id):same.append(member.id)
		choose(same)
	else:choose([id])

func box(rect:Rect2):
	if p.sim==null or p.replaying or p.sim.finished():return
	var list:=[]
	for u in p.sim.units:
		if not Groups.eligible(p.sim.units,u.id) or not _visible(u.id):continue
		var pt:Vector2=p.stage.cam.unproject_position(p.stage.pawns[u.id].root.position+Vector3.UP*.55)
		if rect.has_point(pt):list.append(u.id)
	choose(list)
	if list.is_empty():p.host.toast("框内没有可调度的蓝队单位")

func hold(at:Vector2):
	if p.sim==null or p.replaying or p.sim.finished():return
	var id:=_pick(at)
	if id<0 or p.sim.units[id].team!=0:return
	p.pointer.consume()
	if id not in ids():choose([id])
	else:_clear_target()
	wheel=p.desk.wheel(at)

func tap(at:Vector2,twice:bool):
	if p.sim==null:return
	if is_instance_valid(wheel):
		cancel()
		return
	var cell:int=p.stage.pick(at)
	var id:=_pick(at)
	if p.replaying or p.sim.finished():
		if id>=0:
			p._focus(id)
			choose([id] if p.sim.units[id].team==0 else [])
		else:
			p.focus_i=-1
			choose([])
		return
	if action=="build":
		place(cell)
		return
	if action in ["escort","repair","focus"]:
		send(action,id)
		return
	if action in ["rally","move","attack_move"]:
		send(action,cell)
		return
	if id>=0:
		var u:Dictionary=p.sim.units[id]
		if u.team==0:_select(id,twice)
		elif not ids().is_empty():send("focus",id)
		else:inspect(u)
		return
	if cell>=0 and not group.ids.is_empty():
		var sim=p.sim
		var mine:=near_mark(at,sim.board.mines)
		if mine>=0 and group.ids.any(func(key):return sim.units[key].design=="worker"):
			send("harvest",mine)
		elif sim.mode in [S.Modes.Id.CRYSTAL,S.Modes.Id.TRANSPORT] and near_mark(at,[sim.board.marks[2]])>=0 and group.ids.any(func(key):return S.Duties.eligible(sim.units[key],"deliver")):
			send("deliver")
		else:
			var mark:=near_mark(at,sim.board.posts+sim.board.flags)
			send("move",mark if mark>=0 else cell)
	else:choose([])

func inspect(u:Dictionary):
	var text:String=R.NAMES[u.design]+"   ·   "+u.state
	if u.max_hp>0:text+="   %d/%d"%[u.hp,u.max_hp]
	p.host.toast(text)

func near_mark(at:Vector2,cells:Array)->int:
	var best:=-1
	var near:=22.0
	for cell in cells:
		var pt:Vector2=p.stage.cam.unproject_position(p.stage.cell(cell))
		if at.distance_to(pt)<near:
			near=pt.distance_to(at)
			best=cell
	return best

func hover(at:Vector2):
	if p.sim==null or p.replaying or p.sim.finished():return
	if action=="build" and ghost<0:
		var cell:int=p.stage.pick(at)
		if cell==candidate:return
		candidate=cell
		p.stage.select(cell,0,cell>=0 and not S.Economy.site_error(p.sim,0,cell).is_empty())

func target(verb:String):
	_clear_target()
	if verb in TARGETS:
		action=verb
		p._update_score()
	elif verb=="harvest":send(verb,p.sim.board.mines[0])
	else:send(verb)

func builder()->int:
	var free:=-1
	for id in group.ids:
		if p.sim.working(id,0,"worker"):return id
	for u in p.sim.units:
		if not p.sim.working(u.id,0,"worker"):continue
		if u.jobs.is_empty() or u.jobs[0].action in ["guard","harvest"]:return u.id
		if u.jobs[0].action!="repair":free=u.id
	return free

func build(design:String):
	var worker:=builder()
	if worker<0:
		p.host.toast("工程队忙碌中，请选择队员或从指挥部增派")
		return
	p._close_popup()
	choose([worker])
	action="build"
	building=design
	p.locate(p.sim.grid.cell_at(p.sim.units[worker].pos))
	p._update_score()

func place(cell:int):
	ghost=cell
	var c:=O.order(0,"build",group.ids,cell,building)
	problem=p.sim.validate_order(c,p.sim.logbook.pending)
	p.stage.select(cell,0,not problem.is_empty())
	if not problem.is_empty():p.host.toast(problem)
	p._update_score()

func confirm():
	if action=="build" and ghost>=0:send(action,ghost,building)

func send(verb:String,cell:=-1,item:="",list:Array=[])->bool:
	if p.sim==null or p.replaying or p.sim.finished():return false
	var request:=group.draft(verb,cell)
	if verb not in O.MOVE:request.append=false
	request.item=item
	request.ids=ids().duplicate() if list.is_empty() else list.duplicate()
	var reason:String=p.sim.logbook.submit(p.sim,request)
	if not reason.is_empty():
		if verb in S.Duties.GROUND and cell>=0:p.stage.select(cell,0,true)
		p.host.toast(reason)
		return false
	last_command=verb
	_clear_target()
	p._update_score()
	return true

func undo():
	if not p.sim.logbook.undo():p.host.toast("没有待执行的指令")
	p._update_score()

func formation():
	group.next_form()
	p._update_score()

func queue():
	group.append=not group.append
	p._update_score()

extends RefCounted
## Input intent is separate from spending a turn. In particular, selecting
## a scan centre cannot reveal a contact until the child commits.
const Game=preload("res://core/turns/operations/operation.gd")
const Plan=Game.Plan
const Arena=Game.Arena
const Squad=Game.Squad
const Stance=Plan.Stance
const Art=Plan.Art
var game:Game
var selected:=0
var draft:Dictionary
var walks:=[]
var undo:=[]
var notice:=""
var tool:=""

func _init(sim:Game,initial:Dictionary):
	game=sim
	draft=initial.duplicate(true)
	for role in ([3,1,0,2,4] if game.area.transport() else [1,0,2,3,4]):
		if game.state.life[role]:
			selected=role
			break
	_routes()

func _routes():
	walks=[]
	for id in 5:walks.append(Plan.route(game,draft,id))

func _commit(candidate:Dictionary)->bool:
	var plan:=Plan.normal(game,candidate,0)
	if plan.is_empty():
		notice="请看看计策点和车辆状态。"
		return false
	tool=""
	if plan==draft:return false
	undo.append(draft)
	if undo.size()>36:undo.pop_front()
	draft=plan
	_routes()
	return true

func select(id:int):
	if id not in range(5):return
	selected=id
	tool=""
	notice=""

func tap(at:int)->bool:
	notice=""
	var a:=game.area
	if at<0 or at>=a.n*a.n:
		notice="请点地图里面。"
		return false
	var next:=draft.duplicate(true)
	if tool in ["scan","smoke"]:
		next.art=Art.SCAN if tool=="scan" else Art.SMOKE
		next.point=at
		next.driver=0
		return _commit(next)
	if not game.state.life[selected]:
		notice="这辆车正在回营维修。"
		return false
	if not a.reachable(at):
		notice=a.title(at)+"不能到达。试试附近的路或桥面。"
		return false
	var op:Dictionary=next.orders[selected]
	if op.stance in [Stance.WATCH,Stance.REST,Stance.ESCORT]:op.stance=Stance.MOVE
	if tool=="via":
		if at==op.to or at==game.state.cells[selected]:
			notice="途经点要和起点、终点分开。"
			return false
		op.via=at
	else:
		op.to=at
		op.via=-1
	return _commit(next)

func issue(key:String,value:=0)->bool:
	notice=""
	var next:=draft.duplicate(true)
	var op:Dictionary=next.orders[selected]
	var alive:bool=game.state.life[selected]>0
	if not alive and key in ["state","target","via","stay"]:
		notice="回营维修一轮后才能出发。"
		return false
	match key:
		"undo":
			tool=""
			if undo.is_empty():return false
			draft=undo.pop_back()
			_routes()
			return true
		"via":
			tool="" if tool=="via" else "via"
			return false
		"clear":
			tool=""
			return false
		"state":
			if value<0 or value>=Plan.ACTIONS.size():return false
			if value==Stance.ESCORT and selected==3:
				notice="请选另一辆车来保护运输车。"
				return false
			op.stance=value
			if value in [Stance.ESCORT,Stance.WATCH,Stance.REST]:op.via=-1
		"target":
			if value not in game.state.seen[0] and value!=-1:return false
			op.aim=value
			if op.stance in [Stance.REST,Stance.GUARD]:op.stance=Stance.WATCH
		"stay":next.orders[selected]=Plan.at(game.state.cells[selected])
		"form":
			if value<0 or value>=Game.Staff.SHAPES.size():return false
			next.orders=Game.Staff.suggest(game,0,value).orders
		"art":
			if value<0 or value>=Plan.COST.size():return false
			if game.state.stock[0]<Plan.COST[value]:
				notice="计策点不足。回合结束会恢复 1 点。"
				return false
			if value==Art.SPECIAL and not alive:
				notice="请先选一辆能出发的车。"
				return false
			if value in [Art.SCAN,Art.SMOKE]:
				tool="scan" if value==Art.SCAN else "smoke"
				return false
			next.art=value
			next.driver=selected if value==Art.SPECIAL else 0
			next.point=-1
		_:return false
	return _commit(next)

func exposure()->Array:
	# A child can consider a worst case from the contacts already visible.
	# This is neither a forecast of hidden units nor a read of game.red.
	var s:=game.state
	var threats:=[]
	if not s.life[selected]:return threats
	var fog:=[draft.point] if draft.art==Art.SMOKE else []
	for id in s.seen[0]:
		if Game.March.can_hit(game,fog,id,s.cells[id],walks[selected].stop):threats.append(id)
	return threats

# Estimate this plotted line only, without running an enemy turn, moving
# allies, changing the pathfinder's weather or consuming a one-turn bonus.
# A road step that exceeds the remaining budget waits for the next turn.
func travel_rounds()->int:
	var walk:Dictionary=walks[selected]
	if draft.orders[selected].stance not in [Stance.MOVE,Stance.GUARD] or walk.path.size()<2:return 0
	var usual:=draft.duplicate()
	usual.art=Art.NONE
	var budget:=Plan.budget(game,usual,selected)
	var left:int=walk.budget
	var elapsed:=1
	var climate:=game.weather()
	for j in range(1,walk.path.size()):
		var cost:=game.area.expense(walk.path[j-1],walk.path[j],climate)
		if left<cost:
			if walk.path[j-1] in walk.bay:break
			elapsed+=1
			climate=game.area.weather(game.number()+elapsed-1)
			left=budget
			cost=game.area.expense(walk.path[j-1],walk.path[j],climate)
			if cost>left:return -1
		left-=cost
	return elapsed

func hint()->String:
	match tool:
		"via":return "点一个途经点，终点不变。"
		"scan":return "点侦察中心。确认回合后才能看见圈里的红车。"
		"smoke":return "点烟幕中心。双方都不能隔烟发射。"
	var s:=game.state
	if not s.life[selected]:return "下轮会满耐久回到蓝营。"
	var op:Dictionary=draft.orders[selected]
	if op.stance!=Stance.MOVE:return Plan.EXPLAIN[op.stance]
	if op.aim>=0:return "优先瞄准红队%s。到达后还要有视野和射程。"%Squad.NAMES[op.aim%5]
	if s.load[selected]:
		if walks[selected].stop in game.area.bays[0]:return "如果顺利停在卸货区，这轮能送到 %d 份%s。"%[s.load[selected],game.area.goods()]
		return "载着 %d 份%s，停进蓝营青色卸货区就能交货。"%[s.load[selected],game.area.goods()]
	if s.life[selected]*2<=Squad.HEALTH[selected]:return "耐久不超过一半，速度下降。可休整，或让修理车靠近。"
	if not game.history.is_empty() and game.history.back().halts[selected]!="":return "上轮"+game.history.back().halts[selected]+"。试试换一条路。"
	return Arena.ROLES[selected]

extends RefCounted
## Every order is a destination, an optional waypoint, a posture and an
## optional visible priority target. Drafts have no write access to the board.
const Recon=preload("res://core/turns/operations/recon.gd")
const Arena=Recon.Arena
const Schema=Arena.Squad.Schema
enum Stance { MOVE, GUARD, WATCH, REST, ESCORT }
enum Art { NONE, SCAN, SMOKE, SPECIAL }
const ACTIONS=["机动","掩护","警戒","休整","护送"]
const EXPLAIN=[
	"沿路线前进，停稳后发射。选中视野里的红车可优先瞄准。",
	"走半程，抵挡冲击，也保护身边的车。本轮不发射。",
	"留在原地。拦住第一辆进入射程的红车，没拦到也能发射。",
	"原地恢复 5 点耐久，放弃发射、装货和占点。",
	"跟到运输车身边，替它挡冲击。运输车停驶时改为守在原地。"]
const COST=[0,2,2,3]
const TALENT=["急行军","坚壁","紧急维修"]
const SPECIALS=["让一辆车多走 4 格道路。","给一辆车挡下 6 点冲击。","给一辆车恢复 6 点耐久。"]
const ARTS=["不用计","侦察气球","烟幕","军师计"]
const DESCRIPTION=["保留计策点，留到后面的回合。","吹起气球，看清圈内红车，持续到下轮下令。","在圈内放烟幕，双方都无法隔烟发射，本轮结束消散。",""]

static func at(cell:int,stance:=Stance.MOVE,via:=-1,aim:=-1)->Dictionary:
	return {"to":cell,"via":via,"stance":stance,"aim":aim}

static func blank(s:Dictionary,team:int)->Dictionary:
	var actions:=[]
	for j in 5:actions.append(at(s.cells[team*5+j]))
	return {"orders":actions,"art":0,"point":-1,"driver":0}

static func skill(art:int,captain:int)->String:
	return TALENT[captain] if art==Art.SPECIAL else ARTS[art]

static func normal(game,raw:Variant,team:int)->Dictionary:
	# Collapse JSON numbers and whitelist a bounded set of primitive fields.
	if not raw is Dictionary or not raw.get("orders") is Array or raw.orders.size()!=5:return {}
	var a:Arena=game.area
	var s:Dictionary=game.state
	if not Schema._index(raw.get("art"),COST.size()) or not Schema._index(raw.get("driver"),5):return {}
	if COST[int(raw.art)]>s.stock[team]:return {}
	var plan:=blank(s,team)
	plan.art=int(raw.art)
	plan.driver=int(raw.driver)
	if plan.art in [Art.SCAN,Art.SMOKE]:
		if not Schema._index(raw.get("point"),a.n*a.n):return {}
		plan.point=int(raw.point)
	elif plan.art==Art.SPECIAL and not s.life[team*5+plan.driver]:return {}
	for j in 5:
		var id:=team*5+j
		var op=raw.orders[j]
		if not op is Dictionary or not Schema._index(op.get("to"),a.n*a.n) or not a.reachable(int(op.to)):return {}
		if not Schema._index(op.get("stance"),ACTIONS.size()):return {}
		if typeof(op.get("via")) not in [TYPE_INT,TYPE_FLOAT] or typeof(op.get("aim")) not in [TYPE_INT,TYPE_FLOAT]:return {}
		if op.via!=-1 and (not Schema._index(op.get("via"),a.n*a.n) or not a.reachable(int(op.via))):return {}
		if op.aim!=-1 and (not Schema._index(op.get("aim"),10) or int(op.aim) not in s.seen[team]):return {}
		if op.stance==Stance.ESCORT and j==3:return {}
		if not s.life[id] and (op.to!=s.cells[id] or op.stance!=Stance.MOVE or op.via!=-1 or op.aim!=-1):return {}
		plan.orders[j]=at(int(op.to),int(op.stance),int(op.via),int(op.aim))
	return plan

static func budget(game,plan:Dictionary,id:int)->int:
	var j:=id%5
	var team:=id/5
	var s:Dictionary=game.state
	var op:Dictionary=plan.orders[j]
	if not s.life[id] or op.stance in [Stance.REST,Stance.WATCH]:return 0
	var speed:int=Arena.SPEED[j]
	if id==1 and game.kit==1:speed+=2
	if s.load[id]>0 and not (id==3 and game.kit==2):speed-=1
	if plan.art==Art.SPECIAL and plan.driver==j and game.captains[team]==0:speed+=4
	if s.life[id]*2<=Arena.Squad.HEALTH[j]:speed-=1
	return maxi(1,speed)*game.area.scale*(5 if op.stance==Stance.GUARD else 10)

# A homebound driver may move further into the depot but must never
# follow a bypass back out of it while waiting for a partner to move.
# Respect a deliberate waypoint or a different destination.
static func unload_path(path:Array,bay:Dictionary,via:int)->Array:
	if bay.is_empty():return path
	var start:=maxi(0,path.find(via)) if via>=0 else 0
	for j in range(start+1,path.size()):
		if path[j-1] in bay and path[j] not in bay:return path.slice(0,j)
	return path

static func route(game,plan:Dictionary,id:int)->Dictionary:
	# Only our own route is knowable before the turn. Interception and
	# blocked crossings can shorten it; no actual red trajectory leaks here.
	var a:Arena=game.area
	var s:Dictionary=game.state
	var start:int=s.cells[id]
	var op:Dictionary=plan.orders[id%5]
	var to:int=op.to
	var via:int=op.via
	if op.stance==Stance.ESCORT:
		var truck:=id/5*5+3
		var next:=route(game,plan,truck)
		to=next.stop if s.life[truck] else start
		via=-1
	if op.stance in [Stance.WATCH,Stance.REST] or not s.life[id]:
		to=start
		via=-1
	var bay:Dictionary={}
	if s.load[id] and to==a.board.marks[id/5] and op.stance!=Stance.ESCORT:bay=a.bays[id/5]
	var path:=unload_path(a.route(start,to,via),bay,via)
	var limit:=budget(game,plan,id)
	var index:=0
	var used:=0
	var total:=0
	var climate:int=game.weather()
	for step in range(1,path.size()):
		total+=a.expense(path[step-1],path[step],climate)
		if total<=limit:
			used=total
			index=step
	return {"path":path,"bay":bay,"last":index,"stop":path[index],"budget":limit,"used":used,"total":total}

# Positions already occupied by a stationary teammate or one about to
# move head on into the return convoy. Compare only friendly previews.
static func blockers(s:Dictionary,side:int,walks:Array)->Array:
	var offset:=5*side
	var queue:=[]
	if not s.load[offset+3]:return queue
	var truck:Dictionary=walks[3]
	for step in range(1,truck.last+1):
		for role in [0,1,2,4]:
			var id:int=offset+role
			if not s.life[id] or s.load[id] or s.cells[id]!=truck.path[step]:continue
			if not walks[role].last or walks[role].path[1]==truck.path[step-1]:
				queue.append(role)
	return queue

static func carried(game,previous:Dictionary,walks:Array)->Dictionary:
	var s:Dictionary=game.state
	var p:=blank(s,0)
	for id in 5:
		if not s.life[id] or not game.history.back().before.life[id]:continue
		var op:Dictionary=previous.orders[id].duplicate()
		if op.via in walks[id]:op.via=-1
		if op.stance==Stance.REST:op=at(s.cells[id])
		if op.aim not in s.seen[0]:op.aim=-1
		if s.load[id] and (not game.history.back().before.load[id] or op.to==s.cells[id]):
			op=at(game.area.board.marks[0])
		elif game.history.back().before.load[id] and not s.load[id]:op=at(s.cells[id])
		p.orders[id]=op
	return p

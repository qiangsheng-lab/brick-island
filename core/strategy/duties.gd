extends RefCounted
## A squad order expands to stable per-unit destinations. Unsupported members
## (for example an unarmed truck in a fire group) keep their old tasks.
const Traffic=preload("res://core/strategy/traffic.gd")
const Orders=preload("res://core/strategy/command_log.gd")
const Modes=preload("res://core/simulation/game_modes.gd")
const GROUND=["move","attack_move"]

static func mobile(u:Dictionary)->bool:
	return u.active and u.kind in [0,1,3]

# The classroom and campaign tasks count the same four-cell escort range.
static func escorted_cargo(sim, u:Dictionary) -> int:
	if u.team != 0 or not u.active or u.repair or u.offline or u.jobs.is_empty(): return -1
	var cmd:Dictionary = u.jobs[0]
	if cmd.action != "escort" or cmd.target < 0 or cmd.target >= sim.units.size(): return -1
	var other:Dictionary = sim.units[cmd.target]
	if not other.active or other.team != 0 or not other.load or other.ore or other.repair or other.offline: return -1
	return int(cmd.target) if u.pos.distance_squared_to(other.pos) <= 16.0 else -1

static func shooter(u:Dictionary)->bool:
	return u.weapons.any(func(k):return k!="shield_emitter")

static func eligible(u:Dictionary,action:String)->bool:
	match action:
		"harvest","repair":return u.design=="worker"
		"deliver":return u.design in ["truck","worker","bot","custom"]
		"focus":return shooter(u)
		_:return mobile(u)

static func plan(sim,c:Dictionary,pending:Array)->Dictionary:
	var action:String=c.action
	var target:int=c.target
	if action not in Orders.MOVE:return {"error":"未知指令"}
	if action in GROUND and not sim.grid.legal(target):return {"error":"目标不可通行，请避开建筑、深水和陡坡"}
	if action in ["escort","focus","repair"]:
		if target<0 or target>=sim.units.size() or not sim.units[target].active:return {"error":"请选择有效单位"}
		var other:Dictionary=sim.units[target]
		if action=="focus":
			if other.team==c.team or other.design=="hq" or other.repair>0:return {"error":"只可集火能被命中的对方单位"}
		elif other.team!=c.team or (action=="escort" and not mobile(other)):
			return {"error":"请选择己方移动单位"}
		elif action=="repair" and other.left==0 and other.hp>=other.max_hp:return {"error":"目标状态完好"}
	if action=="harvest" and target not in sim.board.mines:return {"error":"请选择资源堆"}
	if action=="deliver" and sim.mode not in [Modes.Id.CRYSTAL,Modes.Id.TRANSPORT]:return {"error":"此关没有运输任务"}
	var assigned:={}
	var group:=[]
	for id in c.ids:
		if id>=sim.units.size() or sim.units[id].team!=c.team:return {"error":"请选择自己的队伍"}
		var u:Dictionary=sim.units[id]
		if not u.active or not eligible(u,action) or u.repair>0 or u.left>0:continue
		if action in ["escort","repair"] and id==target:continue
		var count:int=u.jobs.size()
		if count==1 and u.jobs[0].action=="guard":count=0
		for cmd in pending:
			if id in cmd.ids and cmd.action in Orders.MOVE:
				if cmd.action=="guard" and not cmd.append:count=0
				else:count=count+1 if cmd.append else 1
		if c.append and count>=Orders.LIMIT:return {"error":"最多安排四段指令"}
		if action in GROUND:
			group.append({"id":id,"from":Traffic.anchor(u),"broad":u.broad})
		else:
			if action=="guard":assigned[id]=Traffic.anchor(u)
			elif action=="retreat":assigned[id]=int(sim.board.marks[c.team])
			elif action=="deliver":assigned[id]=int(sim.board.marks[2])
			else:assigned[id]=target
	if not group.is_empty():
		assigned=sim.grid.formation(group,target,c.form)
		if assigned.is_empty():return {"error":"没有可到达的路线，请检查河道、坡度和车身宽度"}
	if assigned.is_empty():
		match action:
			"focus":return {"error":"请选择带有武器的战车或防御塔"}
			"repair","harvest":return {"error":"请选择可行动的工程队员"}
			_:return {"error":"请选择可执行该任务的单位"}
	return assigned

static func _finish(sim,u:Dictionary):
	sim.traffic.stop(u)
	u.jobs.pop_front()
	u.lock_id=-1
	u.delay=0
	u.retry=0
	u.state="待命"

static func _near(sim,u:Dictionary,cell:int,radius:int)->bool:
	if u.crossing:return false
	var offset:Vector2i=sim.grid.xy(Traffic.anchor(u))-sim.grid.xy(cell)
	return maxi(absi(offset.x),absi(offset.y))<=radius

static func _toward(sim,u:Dictionary,cell:int,radius:int):
	if sim.ticks<u.retry:return
	if u.marching and sim.grid.xy(u.dest).distance_squared_to(sim.grid.xy(cell))<=2*radius*radius:return
	var dest:int=sim.approach(u,cell,radius)
	if dest>=0:
		sim.traffic.go(u,dest)
	else:
		u.state="等候空位"
		u.retry=sim.ticks+8

static func _shuttle(sim,u:Dictionary,c:Dictionary):
	var ore:bool=c.action=="harvest"
	# Switching a worker between mining and a convoy never converts cargo.
	if (ore and u.load and u.ore==0) or (not ore and u.ore>0):
		u.ore=0
		u.load=false
	var loaded:bool=(u.ore>0 if ore else u.load)
	var site:int=sim.board.marks[u.team] if loaded else c.target
	var radius:=2 if loaded else 1
	if u.broad:radius+=1
	if not _near(sim,u,site,radius):
		_toward(sim,u,site,radius)
		return
	sim.traffic.stop(u)
	if loaded:
		if ore:
			sim.economy.add(u.team,u.ore)
			u.ore=0
		else:
			u.delivered+=1
			sim.convoys[u.team]+=1
			if sim.mode==Modes.Id.TRANSPORT:
				sim.score[u.team]=int(sim.convoys[u.team])/3
				sim.report(u.team,"送达建材 · %d / 9 批"%sim.convoys[u.team],site)
				if sim.score[0]>sim.post_owners.count(0) and sim.score[0]<sim.goal:
					var missing:int=sim.post_owners.find(-1)
					sim.report(0,"派队占领补给站，接通下段桥的供料线",sim.board.posts[missing])
			else:
				sim.score[u.team]+=1
				sim.report(u.team,"送达物资 · %d / %d"%[sim.score[u.team],sim.goal],site)
		u.load=false
		u.state="交付完成"
		if u.jobs.size()>1:_finish(sim,u)
		return
	if not ore and sim.mode==Modes.Id.TRANSPORT and sim.score[0]>sim.post_owners.count(0):
		u.state="等待补给站接通"
		return
	if not ore and sim.ticks<sim.next_cargo[u.team]:
		u.state="等待下一批物资"
		return
	u.state="采集中" if ore else "装货中"
	u.delay+=1
	if u.delay>=(70 if ore else 15):
		u.delay=0
		u.load=true
		if ore:u.ore=10
		else:sim.next_cargo[u.team]=sim.ticks+(500 if sim.mode==Modes.Id.CRYSTAL else 540)

static func tick(sim,u:Dictionary):
	if u.jobs.is_empty():return
	var c:Dictionary=u.jobs.front()
	var dest:int=c.target
	match c.action:
		"move","attack_move":
			if _near(sim,u,dest,0):
				_finish(sim,u)
			elif not u.marching and sim.ticks>=u.retry:
				if not sim.traffic.go(u,dest):u.retry=sim.ticks+12
			elif u.blocked_ticks>=24 and _near(sim,u,dest,2):_finish(sim,u)
		"guard":
			u.state="原地防守"
			if u.jobs.size()>1:_finish(sim,u)
		"retreat":
			var radius:=3 if u.broad else 2
			if _near(sim,u,dest,radius):
				if u.hp<u.max_hp:sim.economy.service(u)
				_finish(sim,u)
			else:_toward(sim,u,dest,radius)
		"harvest","deliver":_shuttle(sim,u,c)
		"focus","escort","repair":
			var target:Dictionary=sim.units[dest]
			if not target.active or (c.action=="focus" and target.repair>0):
				_finish(sim,u)
				return
			var cell:int=sim.grid.cell_at(target.pos)
			if c.action=="repair":
				if target.left==0 and (target.hp>=target.max_hp or target.repair>0):
					_finish(sim,u)
					if u.jobs.is_empty():sim.default_job(u)
				elif _near(sim,u,cell,1):
					sim.traffic.stop(u)
					u.state="施工" if target.left else "抢修"
					sim.economy.assist(sim,u,target)
				else:_toward(sim,u,cell,1)
			elif c.action=="escort":
				if _near(sim,u,cell,2):
					sim.traffic.stop(u)
					u.state="护送中"
					if u.jobs.size()>1 and not target.marching:_finish(sim,u)
				else:_toward(sim,u,cell,2)
			elif u.lock_id!=dest:_toward(sim,u,cell,1)

extends RefCounted
## A planner, not another simulation. It can only submit red orders to the
## public validator. Playback consumes the recorded decisions, not this AI.
const R=preload("res://core/strategy/roster.gd")
const Orders=preload("res://core/strategy/command_log.gd")
const M=preload("res://core/simulation/game_modes.gd")
const CADENCE=[130,75,42]
var _due:=0
var _decisions:=0
var _last_build:=0

static func request(sim,verb:String,units:Array,target:=-1,item:="")->bool:
	return sim.logbook.submit(sim,Orders.order(1,verb,units,target,item)).is_empty()

func reinforce(sim):
	var hq:int=sim.economy.headquarters[1]
	if hq>=0:request(sim,"train",[hq],-1,"bot")
	_due=sim.ticks

func _build(sim,worker:Dictionary,kind:String,center:int)->bool:
	if sim.economy.stock[1]<R.COST[kind] or sim.ticks<_last_build+60:return false
	_last_build=sim.ticks
	var tested:=0
	for cell in sim.grid.around(center,8):
		var d:float=sim.grid.xy(cell).distance_to(sim.grid.xy(center))
		if d<4 or not sim.grid.legal(cell) or not sim.economy.Place.dry(sim.board.tiles[cell]):continue
		if request(sim,"build",[worker.id],cell,kind):return true
		tested+=1
		if tested==10:break
	return false

func _invest(sim,army:Dictionary):
	var red:=1
	var hq:int=sim.economy.headquarters[red]
	var camp:int=sim.board.marks[red]
	var workers:Array=army.worker
	var factories:Array=army.factory
	var builder:Dictionary={}
	for worker in workers:
		if not worker.repair and (worker.jobs.is_empty() or worker.jobs[0].action=="harvest"):
			builder=worker
			break
	if not builder.is_empty():
		if factories.is_empty() and _build(sim,builder,"factory",camp):return
		if sim.level>0 and not factories.is_empty() and sim.ticks>1100 and army.station.is_empty():
			var claimed:int=sim.post_owners.find(1)
			if _build(sim,builder,"station",sim.board.posts[claimed] if claimed>=0 else camp):return
		if sim.level==2 and army.tower.size()<2 and sim.post_owners.has(1):
			if _build(sim,builder,"tower",sim.board.posts[sim.post_owners.find(1)]):return
	if workers.size()<2+sim.level and sim.units[hq].queue.is_empty():
		if request(sim,"train",[hq],-1,"worker"):return
	if factories.is_empty() or factories[0].left>0:return
	var factory:Dictionary=factories[0]
	if factory.queue.size()>=1+sim.level:return
	var choice:="light"
	if sim.mode==M.Id.CRYSTAL and army.truck.size()<1:choice="truck"
	elif sim.board.has("armor") and sim.level>0:
		choice=["medium","light","heavy"][sim.economy.made[1]%3]
	elif army.scout.is_empty() and _decisions>7:choice="scout"
	elif sim.level>0 and sim.economy.made[1]%3==1:choice="medium"
	if not request(sim,"train",[factory.id],-1,choice) and choice not in ["light","truck"]:
		request(sim,"train",[factory.id],-1,"light")

func _direct(sim,army:Dictionary):
	var targets:Array=sim.board.flags
	var combatants:Array=army.light+army.medium+army.heavy+army.bot
	var miners:Array=army.scout
	for i in miners.size():
		var id:int=miners[i].id
		var post:int=sim.board.posts[(i+1)%2]
		if not miners[i].marching and miners[i].pos.distance_to(sim.pos(post))>2:
			request(sim,"move",[id],post)
	for j in combatants.size():
		var u:Dictionary=combatants[j]
		if u.repair>0:continue
		var task:Dictionary=u.jobs.front() if not u.jobs.is_empty() else {}
		if sim.level>=1 and u.hp*3<u.max_hp and task.get("action")!="retreat":
			request(sim,"retreat",[u.id])
			continue
		if u.marching or u.engaged:continue
		var cell:int=sim.board.marks[2]
		if sim.mode==M.Id.CRYSTAL and j==0 and not army.truck.is_empty():
			if task.get("action")!="escort":request(sim,"escort",[u.id],army.truck.front().id)
			continue
		if targets.size()>1:
			var k:=(j+1)%targets.size()
			if sim.level==2 and j>=3 and sim.owners.has(0):k=sim.owners.find(0)
			cell=targets[k]
		elif sim.level>0 and j%4==2:cell=sim.board.posts[(j/4)%2]
		if u.pos.distance_to(sim.pos(cell))<=2.5:continue
		var dest:int=sim.approach(u,cell,2)
		if dest>=0:request(sim,"attack_move",[u.id],dest)

func think(sim):
	if _due==0:_due=CADENCE[sim.level]
	if sim.ticks<_due:return
	_due=sim.ticks+CADENCE[sim.level]
	_decisions+=1
	var army:={}
	for name in R.NAMES:army[name]=[]
	for u in sim.units:
		if u.team!=1 or not u.active:continue
		army[u.design].append(u)
		if u.kind==0 and not u.repair and (u.offline or u.move_factor<=0):
			request(sim,"service",[u.id])
	_invest(sim,army)
	_direct(sim,army)

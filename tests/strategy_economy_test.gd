extends SceneTree
const Game=preload("res://core/strategy/strategy_sim.gd")
const Arena=preload("res://core/strategy/strategy_map.gd")
const Fields=preload("res://core/maps/world_battlefields.gd")
const R=Game.R
const PAD=1674
var checks:=0
var errors:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func _new()->Game:
	var s:=Game.new()
	var map:Dictionary=Arena.make(Fields.create(1)).map
	var custom:=R.personal({"parts":R.Presets.starter(),"title":"家庭战车"})
	var input:=Game.snapshot(map,0,custom)
	custom.parts.clear()
	s.start(input)
	s.opponent=null # Isolate purchases from the bot's production and attacks.
	return s

func _state(s:Game)->Array:
	var out:=[s.ticks,s.score.duplicate(),s.economy.income.duplicate(),s.economy.spent.duplicate(),s.economy.stock.duplicate()]
	for u in s.units:out.append([u.design,u.pos,u.hp,u.load,u.repair,u.shots,u.active,u.delivered,u.left,u.queue.size()])
	return out

func _economy():
	var s:=_new()
	check(s.units.size()==10 and s.economy.stock==[200,200],"Opening resources and production")
	check(s.issue("build",[1],PAD,"factory")=="","Start factory")
	check(s.issue("build",[1],PAD+1,"factory")!="","Reserve worker")
	check(s.issue("build",[2],PAD,"station")!="","Reserve site")
	check(s.issue("train",[0],-1,"bot")=="","Queue first bot")
	check(s.issue("train",[0],-1,"bot")=="","Queue second bot")
	check(s.issue("train",[0],-1,"bot")!="","No overspending within one paused tick")
	check(s.logbook.undo() and s.logbook.undo() and s.economy.stock[0]==200,"Undo before spending")
	var trace:=[]
	for j in 820:
		match j:
			1:
				check(s.economy.stock[0]==100 and s.units.back().left>0,"Charge building once")
				check(s.issue("train",[10],-1,"scout")!="","No unfinished construction")
			220:
				check(s.economy.built[0]==1 and not s.grid.legal(PAD),"Construction and nav changes")
				check(s.issue("train",[10],-1,"custom")=="","Build own car")
				check(s.issue("rally",[10],26*64+17)=="","Set assembly point")
			240:check(s.issue("cancel",[10],0)=="","Cancel job")
			241:
				check(s.economy.spent[0]==100,"Refund queue")
				check(s.issue("train",[10],-1,"custom")=="","Queue again")
			520:
				check(s.units.back().design=="custom" and s.units.back().speed>0,"Spawn a powered custom build")
				check(s.units.back().kit_id!=s.units[4].kit_id and s.units[4].weapons==["pulse_cannon"] and s.units.back().weapons.is_empty(),"Independent mixed chassis")
				check(s.issue("move",[4],28*64+14)=="","Move")
				for k in 3:check(s.issue("move",[4],28*64+15+k,"",true)=="","Queue waypoints")
				check(s.issue("move",[4],28*64+18,"",true)!="","Queue limit")
			670:check(s.issue("escort",[4],3)=="","Support convoy")
		s.step()
		trace.append(_state(s))
		check(s.economy.stock[0]==200+s.economy.income[0]-s.economy.spent[0],"Resource balance")
	check(s.score[0]>=1 and s.economy.income[0]>=80,"Harvest and deliver")
	var replay:=Game.new()
	replay.start(JSON.parse_string(JSON.stringify(s.snap)),true)
	check(replay.issue("guard",[4])!="","Read only")
	for j in trace.size():
		replay.step()
		if _state(replay)!=trace[j]:
			check(false,"Replay drift at tick "+str(j+1))
			break
	check(s.events==replay.events and s.snap.commands.size()>6,"Reproduce events")

func _limits():
	var s:=_new()
	s.economy.add(0,2000)
	for j in 5:check(s.issue("train",[0],-1,"worker")=="","Worker queue")
	check(s.issue("train",[0],-1,"worker")!="","Max five")
	s.step()
	var base:Dictionary=s.units[0]
	s.units[0].queue[0].left=1
	var occupied:=s.traffic.owners.duplicate()
	for i in s.grid.around(base.origin,3):s.traffic.owners[i]=2
	var before:int=s.economy.stock[0]
	s.economy.advance(s)
	check(base.queue.size()==5 and base.state=="出口堵塞","Blocked factory waits")
	s.traffic.owners=occupied
	s.ticks=10
	s.economy.advance(s)
	check(base.queue.size()==4 and s.economy.stock[0]==before,"Spawn after a space clears")
	for cell in range(40*64+7,40*64+15):s.spawn(0,"bot",cell)
	check(s.issue("train",[0],-1,"worker")!="","Limit with pending production")
	check(s.issue("build",[4],PAD,"station")!="","Only workers build")
	check(s.issue("build",[1],s.board.mines[0],"station")!="","Protect supply points")
	check(s.issue("build",[1],s.board.marks[1],"tower")!="","Outside influence")
	check(s.issue("build",[1],PAD,"factory")=="","Start removable building")
	s.step()
	var site:int=s.units.size()-1
	check(s.issue("cancel",[site])=="","Stop construction")
	s.step()
	check(s.grid.legal(PAD) and not s.units[site].active,"Clear cancelled site")

func _drafts():
	var s:=_new()
	for j in R.QUEUE:check(s.issue("train",[0],-1,"bot")=="","Fill all five slots")
	var preview:=s.economy.projection(s,0,s.logbook.pending,0)
	check(preview.bricks==0 and preview.population==9 and preview.slots==5,"Pending jobs reserve all resources")
	s.step()
	check(s.issue("cancel",[0],2)=="","Remove one queued job")
	check(s.issue("cancel",[0],2)!="","Cannot refund twice")
	check(s.issue("train",[0],-1,"worker")=="","Reuse both the pending refund and its slot")
	preview=s.economy.projection(s,0,s.logbook.pending,0)
	check(preview.bricks==15 and preview.population==9 and preview.slots==5,"Substitute an affordable worker")
	check(s.economy.stock[0]==0 and s.units[0].queue[2].design=="bot","Projection is read-only")
	s.step()
	check(preview==s.economy.projection(s,0,[],0),"Header agrees with executed orders")
	check(s.units[0].queue.back().design=="worker" and s.economy.spent[0]==185,"Debit the replacement once")
	s=_new()
	check(s.issue("build",[1],PAD,"factory")=="","Place a factory")
	s.step()
	var site:int=s.units.size()-1
	check(s.issue("cancel",[site])=="" and s.issue("cancel",[site])!="","Refund a single construction draft")
	preview=s.economy.projection(s,0,s.logbook.pending)
	check(preview.sites==0 and preview.bricks==200,"Recover a reserved site and unspent materials")
	check(s.logbook.undo() and s.economy.projection(s,0,s.logbook.pending).sites==1,"Undo releases the pending refund")

func _damage():
	var s:=_new()
	var truck:Dictionary=s.units[3]
	var tank:Dictionary=s.units[4]
	var personal:=s.spawn(0,"custom",101)
	for u in [truck,tank,personal]:
		s.integrity.impact(s,s.units[9],u,50,"测试")
		check(not u.broken.is_empty() and u.hp<u.max_hp,"Broken vehicle "+u.design)
		for id in u.broken:check(id<s.snap.rosters[0][u.design].parts.size(),"Damage uses correct model")
	check(s.issue("service",[tank.id])=="","Manual repair")
	for i in 22:s.step()
	check(tank.hp==tank.max_hp and tank.broken.is_empty(),"Repair restores parts")
	s.integrity.impact(s,s.units[9],personal,500,"测试")
	s.step()
	check(not personal.active and s.casualties[0]==1,"Recycle on zero durability")
	var worker:Dictionary=s.units[1]
	s.integrity.impact(s,s.units[9],worker,200)
	for i in 42:s.step()
	check(worker.active and worker.hp==worker.max_hp and worker.jobs.front().action=="harvest","Rest and resume")
	check(not R.personal({"parts":[]}).fault.is_empty(),"Reject powerless work")
	check(not R.personal({"parts":R.Presets.starter(),"program":{"start":[["both",0]]}}).fault.is_empty(),"Respect drive program")

func _initialize():
	_economy()
	_limits()
	_drafts()
	_damage()
	print("Strategy economy: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

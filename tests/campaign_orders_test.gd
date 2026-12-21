extends SceneTree

const Battle=preload("res://core/simulation/campaign_sim.gd")
const Bricks=preload("res://shared/rendering/bricks.gd")
const ROW=16*32
var checks:=0
var errors:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func _map(mode:int)->Dictionary:
	var board:=Battle.create_map(32,true)
	board.mode=mode
	board.marks=[ROW+1,ROW+30,ROW+16]
	board.units=[[0,1,ROW+2],[1,1,ROW+29]]
	var parts:=[]
	if mode==2:
		board.units=[[0,2,ROW+11]]
		parts=Bricks.starter()
		Bricks._add(parts,"plate_4x8",-2,-4,22,"ffffff")
		Bricks._add(parts,"bubble_cannon",-2,-3,23,"ff7700")
	var rules:={"goal":3,"time":80,"wave":6,"pace":.5,"left":1.0,"right":1.0,"route":0,
		"events":[{"when":"time","n":2,"action":"blue"},{"when":"time","n":2,"action":"red"}]}
	return {"map":board,"stats":{"speed":1.0,"grip":1.0},"parts":parts,"rules":rules}

func _movement(mode:int,key:int):
	var sim:=Battle.new()
	check(not sim.issue(key),"Cannot command before start")
	var state:=_map(mode)
	sim.start(state)
	check(not sim.issue(-1) and not sim.issue(2) and not sim.order_used(),"Unknown orders are ignored")
	for i in 3:sim.step()
	var initial:Vector3=sim.units[key].pos
	check(sim.issue(key) and sim.current_order()==key and sim.order_used(),"Button locks immediately")
	check(sim.active_ticks()==60 and sim.units[key].pos==initial and state.order.tick==4,"Effect starts next tick")
	check(not sim.issue(1-key) and not sim.issue(key),"No double taps")
	for tick in 61:
		var previous:=[]
		for u in sim.units:previous.append(u.pos)
		sim.step()
		check(sim.active_ticks()==maxi(0,59-tick),"Duration measured in simulation ticks")
		for u in sim.units:
			var factor:=1.0
			if tick<60 and u.team==key:factor=1.5 if key==0 else .5
			var from:Vector3=previous[u.id] if u.id<previous.size() else sim.pos(u.origin)
			check(is_equal_approx(u.speed,1.05),"Base speed is preserved")
			check(absf(from.distance_to(u.pos)-.105*factor)<.00001,"Speed effect includes reinforcements")
	check(not sim.issue(key) and sim.order_used(),"Order remains spent after effect")
	check(sim.events[1]==[4,"发动"+sim.order_name(key)+"，持续 6 秒"] and sim.events.back()==[63,sim.order_name(key)+"结束"],"Command log")
	sim.start(_map(mode))
	check(not sim.order_used() and sim.current_order()==-1 and sim.active_ticks()==0,"Fresh start restores the choice")

func _tower():
	var sim:=Battle.new()
	sim.start(_map(2))
	check(sim.order_name(0)=="全塔连发","Tower-specific command")
	var tower:Dictionary=sim.units.front()
	check(tower.weapons==["bubble_cannon"],"Tower uses a powered weapon")
	tower.cool=15
	tower.weapon_cool.bubble_cannon=12
	sim.issue(0)
	sim.step()
	check(tower.cool==13 and tower.weapon_cool.bubble_cannon==10,"Both cooldowns tick twice")
	for i in 7:sim.step()
	check(tower.cool==0 and tower.weapon_cool.bubble_cannon==0,"No negative cooldown")
	for i in 52:sim.step()
	tower.cool=15
	tower.weapon_cool.bubble_cannon=12
	sim.step()
	check(tower.cool==14 and tower.weapon_cool.bubble_cannon==11,"Normal cooldowns return")
	sim.start(_map(2))
	sim.issue(1)
	sim.step()
	var cloud:Dictionary=sim.units[1]
	check(absf(cloud.pos.distance_to(sim.pos(cloud.origin))-.5*cloud.speed*Battle.STEP)<.00001,"New wave slows immediately")

func _replay(mode:int,key:int):
	var live:=Battle.new()
	var state:=_map(mode)
	live.start(state)
	var issued_at:=78 if mode==2 else 35
	for tick in issued_at:live.step()
	check(live.issue(key),"Accepted live order")
	var replay:=Battle.new()
	replay.start(JSON.parse_string(JSON.stringify(state)))
	check(not replay.issue(1-key),"Cannot replace a recorded command")
	for tick in issued_at:replay.step()
	check(not replay.order_used() and replay.current_order()==-1 and replay.active_ticks()==0,"Playback hides future order")
	for tick in 800:
		live.step()
		replay.step()
		check(replay.current_order()==key and replay.active_ticks()==live.active_ticks(),"Command starts at the recorded tick")
		check(live.events==replay.events and live.score==replay.score and live.shots==replay.shots,"Playback reproduces command and score")
		if not live.result.is_empty():break
	check(not live.result.is_empty() and replay.result==live.result and replay.events.back()[1]==live.result,"Same final result and final message")
	check(not live.issue(key) and live.active_ticks()==0,"No command after finish")

func _initialize():
	for mode in 3:
		for key in 2:
			if mode!=2:_movement(mode,key)
			_replay(mode,key)
	_tower()
	var sim:=Battle.new()
	var state:=_map(0)
	state.rules.time=1
	sim.start(state)
	sim.issue(0)
	for tick in 10:sim.step()
	check(sim.active_ticks()==0 and sim.events[-2]==[10,"鸣鼓加速结束"] and sim.events.back()==[10,sim.result],"End match early without overwriting result")
	sim.start(state)
	check(not sim.order_used(),"No advance disclosure on restart")
	state=_map(0)
	state.rules.time=1
	sim.start(state)
	for tick in 10:sim.step()
	check(not sim.issue(0) and not state.has("order"),"An unused order expires with the match")
	check(sim.outcome==Battle.Outcome.TIMEOUT and sim.last_event=="时间到了，继续挑战","Campaign ties at timeout require reaching the goal")
	sim.start(state)
	check(not sim.finished() and sim.result.is_empty(),"Replay resets outcome and caption")
	sim.score[0]=1
	for tick in 10:sim.step()
	check(sim.outcome==Battle.Outcome.TIMEOUT and sim.events.back()[1]==sim.result,"A partial lead at timeout is not a mission win")
	state=_map(2)
	state.rules.time=1
	sim.start(state)
	for tick in 10:sim.step()
	check(sim.outcome==Battle.Outcome.DEFENSE_TIMEOUT and sim.result=="时间到了，云团胜利","Defense timeout is distinct from a breach")
	print("Campaign orders: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

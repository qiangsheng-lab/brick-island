extends SceneTree
## Spectating, map inspection and classroom feedback must be deterministic
## even with a saved command stream, a slow render frame or an old profile.
const S=preload("res://core/strategy/strategy_sim.gd")
const A=preload("res://core/strategy/strategy_map.gd")
const Study=preload("res://core/strategy/field_study.gd")
const Reader=preload("res://core/strategy/terrain_reader.gd")
const Records=preload("res://core/strategy/records.gd")
const Armor=preload("res://core/simulation/armor_sim.gd")
const Campaign=preload("res://core/simulation/campaign_sim.gd")
const C=S.Front.Missions
const M=S.Modes
var errors:=0
var checks:=0

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func custom(mode:int):
	var b:=A.World.create_map(32,true)
	b.mode=mode
	return b

func strategy(b:Dictionary)->S:
	var s:=S.new()
	s.start(S.snapshot(A.make(b).map,0))
	return s

func _exercise(s):
	var w:=Study.new()
	var lens:=Reader.new()
	var before:Dictionary=s.snap.duplicate(true)
	w.begin(s)
	lens.setup(s)
	check(w.card.options.size()==2 and w.card.correct in [0,1] and not w.card.why.is_empty(),"Question and explanation")
	check(w.goal>0 and w.progress==0 and w.reached==-1,"Fresh experiment")
	check(w.experiment.available() and not w.experiment.question.is_empty(),"Scenario prediction")
	w.experiment.predict(s,true)
	check(not w.card.plan.is_empty() and not w.card.move.is_empty() and not w.card.retry.is_empty(),"Plan, tactic and next try")
	check(not Study.Lessons.terrain(s.board).is_empty(),"Map question")
	for spot in lens.targets:
		lens.trace(s,spot[1])
		check(not lens.inspect(s,spot[1]).is_empty() and not lens.reasoning(s).is_empty(),"Reachable location or explanation")
		for road in lens.routes:
			if road.path.is_empty():
				check(lens.rts and road.time<0,"Unreachable has no fake arrival time")
				continue
			if lens.rts:
				check(road.path.front()==lens.start and road.path.back()==spot[1] and road.time>=0,"Identical endpoints")
			for id in road.path:check(id>=0 and id<s.n*s.n,"Valid route overlay")
	check(before==s.snap,"Lesson and route queries do not mutate snapshot")
	for i in 90:
		s.step()
		w.observe(s)
	check(w.chart(s).back().tick==s.ticks,"Chart includes partial interval")
	for text in [w.moment(s),w.trend(s),w.facts(s),w.analysis(s)]:check(not text.is_empty(),"Board-specific feedback")
	check(w.compare(s).is_empty(),"No invented previous data")
	w.experiment.finish(s)
	check(w.experiment.stop==s.ticks and not w.experiment.verdict().is_empty(),"End a short observation")

func _scenarios():
	var teams:=[C.standard(false),C.standard(true)]
	for t in teams:
		t.stats=S.R.Physics.analyze(t.parts)
		t.rules=S.R.VM.evaluate(t.program)
	for i in 6:
		var classic:=Campaign.new()
		classic.start({"map":C.create(i,32),"teams":teams,"rules":C.scenario(i,32),"seed":4729+i,"integrity":1})
		_exercise(classic)
		_exercise(strategy(C.Fields.create(i,64)))
	for i in 3:
		var original:=Armor.new()
		original.start(Armor.scenario(i,0,0,-1,32))
		_exercise(original)
		_exercise(strategy(A.Armor.create(i,64)))
	for i in 5:
		var world:=A.World.new()
		world.start({"map":custom(i),"teams":teams,"rules":{"time":90,"goal":5,"wave":8},"seed":4729,"integrity":1})
		_exercise(world)
		_exercise(strategy(custom(i)))

func _measure():
	var w:=Study.new()
	var s:=strategy(A.Armor.create(1,32))
	w.begin(s)
	w.experiment.predict(s,true)
	# A lapse resets only the current streak. Inspecting again is free.
	for i in range(1,361):
		s.ticks=i
		s.owners=[0,-1,-1] if i==155 else [0,0,1]
		w.observe(s)
		w.observe(s)
		if i==300:check(w.progress==15 and w.reached==-1,"Disconnected holds cannot be added")
	check(w.reached==355 and w.progress==20 and "20 分" in w.analysis(s),"Two beacons for twenty seconds")
	check(w.experiment.stop==300 and w.experiment.amount==15 and "一致" in w.experiment.verdict(),"Only first thirty seconds count")
	s.end_practice()
	check("00:15" in w.analysis(s),"Review explains last loss of dual control")
	s=strategy(custom(M.Id.CAPTURE))
	w.begin(s)
	w.experiment.predict(s,false)
	w.experiment.predict(s,true)
	s.owners[0]=0
	for i in range(1,251):
		s.ticks=i
		w.observe(s)
	check(w.reached==250 and w.progress==25,"Hold one flag")
	w.experiment.finish(s)
	check(w.experiment.answer==0 and "时间不足" in w.experiment.verdict(),"Short trials never mark an early miss")
	s=strategy(custom(M.Id.CRYSTAL))
	w.begin(s)
	for id in [1,4]:
		s.units[id].jobs=[{"action":"escort","target":3}]
		s.units[id].pos=s.units[3].pos
	for i in range(1,101):
		s.ticks=i
		s.units[3].load=i>10
		s.units[3].ore=10 if i<=20 else 0
		s.units[3].repair=1 if i<=30 else 0
		w.observe(s)
	check(w.duration==70 and w.reached==80,"Loaded cargo, no ore, no disabled users, count one tick for two escorts")
	s.end_practice()
	check("7.0 秒" in w.analysis(s),"Review is derived from real time with cargo")
	s=strategy(custom(M.Id.TRANSPORT))
	w.begin(s)
	s.score[0]=2
	s.convoys[0]=6
	s.units[3].state="等待补给站接通"
	s.post_owners=[-1,0]
	s.ticks=1
	w.observe(s)
	check("还缺 1 座" in w.analysis(s) and w.progress==1 and "6" in w.trend(s),"Supply blockage explains missing post")
	s.post_owners=[0,0]
	s.units[3].state="装货中"
	s.ticks=2
	w.observe(s)
	check(w.reached==2,"Supply experiment")
	s.end_practice()
	check("0.1 秒" in w.analysis(s),"Count actual wait, not all travel with missing stations")
	s=strategy(custom(M.Id.DEFENSE))
	w.begin(s)
	s.score=[6,2]
	s.ticks=10
	w.observe(s)
	check(w.progress==6 and "漏过 2 只" in w.analysis(s),"Leaks are not an opponent score")
	s.end_practice()
	check("00:01" in w.analysis(s),"First leak timestamp")
	s=strategy(custom(M.Id.FREE))
	w.begin(s)
	s.spawn(0,"worker",s.board.spawns[0][0])
	s.spawn(0,"station",s.board.spawns[0][1])
	s.economy.built[0]=1
	s.ticks=1
	w.observe(s)
	check(w.progress==0,"A worker and a station do not meet factory and vehicle goals")
	s.spawn(0,"factory",s.board.spawns[0][2])
	s.ticks=2
	w.observe(s)
	check(w.progress==1,"Factory finished")
	s.spawn(0,"scout",s.board.spawns[0][3])
	for tick in range(3,6601):
		s.ticks=tick
		w.observe(s)
	check(w.reached==3 and w.minute.blue==1,"A new vehicle counts")
	check(w.history.size()==121 and w._recent.size()==301,"Two bounded observation windows")

func _replay():
	var board:=C.Fields.create(1,32)
	var w:=Study.new()
	var s:=strategy(board)
	w.begin(s)
	check(s.issue("escort",[4],3)=="","Queue a real escort")
	var r:=Reader.new()
	for i in 675:
		s.step()
		w.observe(s)
		if i%71==0:r.setup(s)
	s.end_practice()
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.snap))
	saved.study_minute=w.minute.duplicate()
	check(Records.valid(saved,"campaign") and w.minute.tick==600,"Optional first-minute record")
	var other:=S.new()
	other.start(saved,true)
	var copy:=Study.new()
	copy.begin(other,saved)
	for t in s.ticks:
		other.step()
		copy.observe(other)
	check(s.events==other.events and s.score==other.score and s.units[4].pos==other.units[4].pos,"Reading the map did not affect simulation")
	check(w.history==copy.history and w.reached==copy.reached and w.first==copy.first,"Replay recomputes learning evidence")
	check(copy.previous.is_empty(),"Replays never compare with themselves")
	var fresh:=strategy(board)
	copy.begin(fresh,saved)
	check(not copy.previous.is_empty() and copy.compare(fresh).is_empty(),"Wait for same minute in next game")
	for i in 600:
		fresh.step()
		copy.observe(fresh)
	check("同图首分钟" in copy.compare(fresh) and "护送" in copy.compare(fresh),"Compare the same window and tactical measure after JSON")
	saved.map.tiles[0]=8 if saved.map.tiles[0]!=8 else 9
	copy.begin(fresh,saved)
	check(copy.previous.is_empty(),"Changed terrain is a different experiment")
	saved.map.tiles[0]=fresh.board.tiles[0]
	saved.study_minute.blue="bad"
	copy.begin(fresh,saved)
	check(copy.previous.is_empty() and Records.valid(saved,"campaign"),"Optional corrupt comparison ignored")
	saved.erase("study_minute")
	copy.begin(fresh,saved)
	check(copy.previous.is_empty() and Records.valid(saved,"campaign"),"Earlier saves stay playable")

func _routes():
	var board:Dictionary=custom(M.Id.CAPTURE)
	for z in board.n:board.tiles[z*board.n+14]=0
	board.tiles[16*32+14]=6
	var s:=strategy(board)
	var lens:=Reader.new()
	lens.setup(s)
	check(lens.routes[0].time>0 and lens.routes[1].time<0 and "3 × 3" in lens.reasoning(s),"One-cell bridge")
	lens.trace(s,14)
	check(lens.routes[0].time<0 and "不能通行" in lens.inspect(s,14),"Deep water")
	lens.trace(s,lens.start)
	check(lens.routes[0].time==0,"Already there")
	s=strategy(custom(M.Id.CAPTURE))
	lens.setup(s)
	var path:Array=lens.routes[0].path
	check(path.size()>1,"Non-empty example")
	for design in ["light","heavy"]:
		for weather in [0,3,4]:
			s.weather=weather
			for surface in [3,6,5,16,17,18]:
				s.board.tiles[path[1]]=surface
				var road:Array=path.slice(0,2)
				var u:Dictionary=s.spawn(0,design,path[0])
				u.path=road
				u.index=0
				u.dest=road[1]
				u.marching=true
				u.revision=s.grid.revision
				s.traffic.owners.clear()
				var ticks:=0
				while u.index==0 and ticks<100:
					s.traffic.move(s,u)
					ticks+=1
				check(Reader.estimate(s,road,design)==ticks,"ETA matches actual fixed steps for %s terrain %d weather %d"%[design,surface,weather])

func _initialize():
	_scenarios()
	_measure()
	_replay()
	_routes()
	print("Field experiments: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

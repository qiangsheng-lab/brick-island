extends SceneTree
## Play real missions with the standard powered kits. No custom program,
## team speed multiplier, artificial score or shortened clock is needed.
const R=preload("res://core/simulation/campaign_rules.gd")
const Battle=preload("res://core/simulation/campaign_sim.gd")
const Lab=preload("res://features/test_drive/lab.gd")
const Code=preload("res://features/programming/code.gd")
var teams:=[R.standard(false),R.standard(true)]
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func _play(board:Dictionary,key:=-1,at_tick:=0,damage:=0)->Battle:
	var i:int=board.battlefield
	var sim:=Battle.new()
	sim.start({"map":board,"teams":teams,"rules":R.scenario(i,board.n),"seed":4729+i,"integrity":damage})
	check(not R.won(sim) and R.rating(sim)==0,"No early stars")
	check(sim.stalled==0 and sim.paused_units==0,"All deployed units are ready")
	while sim.result.is_empty() and sim.ticks<sim.time_limit*10:
		if key>=0 and at_tick==sim.ticks:check(sim.issue(key),"Usable order")
		sim.step()
	check(not sim.result.is_empty(),"Battle terminates within the time limit")
	return sim

func _playback(live:Battle):
	var replay:=Battle.new()
	replay.start(JSON.parse_string(JSON.stringify(live.snap)))
	for t in live.ticks:
		replay.step()
	check(replay.outcome==live.outcome and replay.result==live.result and replay.ticks==live.ticks,"Replay preserves duration and outcome")
	check(replay.events==live.events and replay.score==live.score,"Replay preserves events and score")
	check(R.rating(replay)==R.rating(live),"Replay rating survives JSON conversion")

func _place(board:Dictionary,id:int,kind:int):
	var reason:=R.error(board,id,kind)
	check(reason.is_empty(),"%s unexpected deployment rejection at %d: %s"%[board.name,id,reason])
	if reason.is_empty():board.units.append([0,kind,id])

func _deployment(i:int):
	var board:=R.create(i,32)
	var budget:int=R.MISSIONS[i].budget
	check(R.spent(board)<=budget,"Starter squad fits the budget")
	for u in board.units:
		if u[0]==0:
			check(R.error(board,u[2],u[1]).is_empty(),"Starter placements are legal")
			check(R.error(board,u[2],-1).is_empty(),"Blue unit can be removed")
		else:
			check(not R.error(board,u[2],-1).is_empty(),"Cannot remove the opposition")
	board.units=board.units.filter(func(u):return u[0]!=0)
	check(R.spent(board)==0,"Red units never count against the budget")
	check(not R.error(board,board.marks[2],2).is_empty(),"No tower on objective")
	check(not R.error(board,board.marks[0]+1,2).is_empty(),"No tower inside a gate")
	check(not R.error(board,-1,1).is_empty() and not R.error(board,1024,1).is_empty(),"Outside map")
	if board.mode==2:
		check(not R.error(board,16*32+7,0).is_empty(),"Defence accepts towers only")
		for j in budget>>1:_place(board,(13+j*2)*32+7,2)
	else:
		check(not R.error(board,16*32+9,0).is_empty(),"Units cannot start beyond the front line")
		check(not R.error(board,14*32+24,2).is_empty(),"No building on the opposing side")
		_place(board,13*32+5,1)
		_place(board,13*32+6,1)
		check(not R.error(board,13*32+7,1).is_empty(),"No third unit of the same type")
		_place(board,16*32+6,0)
		_place(board,19*32+6,3)
		if budget==8:
			board.units.remove_at(R.index_at(board,13*32+5))
			_place(board,13*32+5,3)
		else:_place(board,19*32+8,3 if budget==9 else 0)
	check(R.spent(board)==budget,"Exact spend")
	check(R.error(board,18*32+5,2).contains("点数"),"One more tower would exceed the budget")
	var last:Array=board.units.back()
	check(R.error(board,last[2],last[1]).is_empty(),"Replacing a unit refunds its cost first")

func _challenge(i:int):
	var board:=R.create(i,32)
	var demo:=_play(board)
	print(board.name," starter ",demo.score," at ",demo.ticks*.1," s, stars ",R.rating(demo))
	if i==4:check(not R.won(demo),"Jieting needs a tactical change")
	else:check(R.won(demo),"Starter example can complete "+board.name)
	if board.mode==2:
		check(R.rating(demo)==2,"Tower starter protects every cloud but uses its whole budget")
		check(demo.outcome==Battle.Outcome.DEFENDED,"Successful defense code")
		var finished_tick:=demo.ticks
		for text in ["蓝队守城成功！","Castle defended",""]:
			demo.result=text
			demo.step()
			var assessment:=R.assess(demo)
			check(demo.ticks==finished_tick and R.won(demo),board.name+" remains finished after editing the caption")
			check(assessment.stars==2 and assessment.precise and not assessment.efficient,board.name+" caption does not affect medals")
		board.units.pop_back()
	var key:=1 if i==5 else 0
	var when:int=[0,20,200,0,0,300][i]
	var live:=_play(board,key,when)
	print(board.name," challenge ",live.score," at ",live.ticks*.1," s, stars ",R.rating(live))
	check(live.order_used() and R.won(live) and R.rating(live)==3,"Achievable three stars in "+board.name)
	_playback(live)
	var weak:=R.create(i,32)
	weak.units=weak.units.filter(func(u):return u[0]!=0)
	if weak.mode==2:_place(weak,20*32+5,2)
	else:_place(weak,13*32+5,1)
	var failed:=_play(weak)
	check(not R.won(failed) and R.rating(failed)==0,"An ineffective formation fails "+board.name)
	_playback(failed)
	if weak.mode==2:
		failed.result="蓝队守城成功"
		check(not R.won(failed) and R.rating(failed)==0,"A victory caption cannot award medals for a failed defense")

func _large(i:int):
	var board:=R.create(i)
	var info:=R.mission(i,board.n)
	check(board.n==64 and R.record_key(i,64)!=R.record_key(i,32) and R.record_key(i,32)==str(i),"Distinct records and original keys")
	check(info.time==(120 if board.mode==0 else 90),"Supply rounds allow longer journeys")
	for event in R.scenario(i).events:
		check(info.change.contains("第 %d 秒"%event.n),"Briefing matches the scheduled event")
	for u in board.units:
		if u[0]==0:check(R.error(board,u[2],u[1]).is_empty(),"Legal opening unit in "+board.name)
	if board.mode!=2:
		var empty:=board.duplicate(true)
		empty.units=[]
		for edge in [24*64+9,40*64+16]:check(R.error(empty,edge,0).is_empty(),"Flank is available for deployment")
		for edge in [23*64+9,40*64+17]:check(not R.error(empty,edge,0).is_empty(),"Outside the blue lines")
		check(not R.error(empty,31*64+31,2).is_empty(),"Goal is kept clear")
	var demo:=_play(board,-1,0,1)
	check(R.won(demo)==(i!=4),"New starter balance with damage in "+board.name)
	if board.mode==2:board.units.pop_back()
	var live:=_play(board,1 if i==5 else 0,[0,45,370,0,0,470][i],1)
	check(R.rating(live)==3,"Full stars achievable in "+board.name)
	print(board.name," large ",live.score," at ",live.ticks*.1," s, stars ",R.rating(live))
	_playback(live)

func _expedition(i:int):
	var board:=R.create(i,128)
	var info:=R.mission(i,128)
	if i==2:check(info.change.contains("中间三路"),"Distinguish the three cloud routes from outlying pontoon bridges")
	check(R.record_key(i,128) not in [R.record_key(i,64),R.record_key(i,32)],"Independent expedition record")
	for event in R.scenario(i,128).events:
		check(info.change.contains("第 %d 秒"%event.n),"Expedition briefing follows actual event times")
	for u in board.units:
		if u[0]==0:check(R.error(board,u[2],u[1]).is_empty(),"Legal expedition formation in "+board.name)
	var demo:=_play(board,-1,0,1)
	check(R.won(demo)==(i!=4),"Expedition starter balance in "+board.name)
	if board.mode==2:board.units.pop_back()
	var sim:=_play(board,1 if i==5 else 0,0,1)
	check(R.rating(sim)==3,"A standard powered kit can earn all expedition stars in "+board.name)
	_playback(sim)

func _initialize():
	for side in teams:
		side.stats=Lab.analyze(side.parts)
		side.rules=Code.rules(side.program)
		check(side.stats.speed>0 and side.rules.route==0 and side.rules.error=="","Powered default kit on automatic routes")
	for i in R.MISSIONS.size():
		_deployment(i)
		_challenge(i)
		_large(i)
		_expedition(i)
	print("Campaign rules: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

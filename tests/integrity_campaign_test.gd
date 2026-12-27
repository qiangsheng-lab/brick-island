extends "res://tests/campaign_rules_test.gd"
## Play all six missions through the live combat path. Preserve a trace before
## units recover, since matching the final score alone can hide replay drift.

func _frame(sim:Battle)->Array:
	var row:=[sim.score.duplicate(),sim.active_ticks()]
	for u in sim.units:
		row.append([u.hp,u.broken.duplicate(),u.repair,u.active])
	return row

func _verify_replay(live:Battle,frames:Array):
	var replay:=Battle.new()
	replay.start(JSON.parse_string(JSON.stringify(live.snap)))
	for i in frames.size():
		replay.step()
		if _frame(replay)!=frames[i]:
			check(false,"%s replay diverges at tick %d"%[live.board.name,i+1])
			return
	check(replay.ticks==live.ticks and replay.result==live.result and replay.events==live.events,
		live.board.name+" recovery and command history survive a JSON round trip")

func _mission(index:int,n:int):
	var sim:=Battle.new()
	var board:=R.create(index,n)
	var label:String=board.name
	sim.start({"map":board,"teams":teams,"rules":R.scenario(index,n),"seed":4729+index,"integrity":1})
	var frames:=[]
	var hits:=[0,0,0,0,0]
	var reinforced:=false
	var denied:=false
	var serviced:=-1
	var issued:=-1
	var finished:=false
	var bounded:=true
	var lost:=0
	for t in sim.time_limit*10:
		sim.step()
		frames.append(_frame(sim))
		for u in sim.units:
			bounded=bounded and u.max_hp>0 and u.hp>=0 and u.hp<=u.max_hp
			if u.kind==4 and u.max_hp>20 and u.active and u.hp<u.max_hp:reinforced=true
			if u.damage_tick==sim.ticks and u.last_damage>0:hits[u.kind]+=1
			lost=maxi(lost,u.broken.size())
			if not sim.result.is_empty() or u.hp<=0 or u.hp==u.max_hp or u.repair>0:continue
			if u.team==1 and u.kind!=4 and not denied:
				check(not sim.can_service(u.id) and not sim.service(u.id),label+" cannot maintain the rival team")
				denied=true
			# On supply runs wait for an actual part to fall off before servicing.
			if sim.mode==0 and u.broken.is_empty():continue
			if u.team==0 and serviced<0 and sim.can_service(u.id):
				check(sim.issue(0) and sim.service(u.id),label+" issue a tactical order and service together")
				serviced=u.id
				issued=sim.ticks
				check(not sim.service(u.id),label+" ignore a double tap")
		if serviced>=0:
			var ally:Dictionary=sim.units[serviced]
			if sim.ticks==issued+1:
				check(ally.repair==20 and sim.active_ticks()>0,label+" service and tactical order start together")
			if sim.ticks==issued+21:
				check(ally.repair==0 and ally.hp==ally.max_hp and ally.broken.is_empty(),label+" full recovery")
				finished=true
		if not sim.result.is_empty():break
	check(bounded and not sim.result.is_empty(),label+" bounded health and completed match")
	if sim.mode==2:
		check(reinforced and hits[2]>0,label+" reinforced clouds survive a hit and return fire")
		var captures:=0
		var leaks:=0
		for u in sim.units:
			if u.kind==4 and not u.active:
				if u.hp==0:captures+=1
				else:leaks+=1
		check(captures>0 and sim.score==[captures,leaks],label+" no point for a partial hit or duplicate capture")
	else:
		check(hits[0]+hits[1]+hits[3]>0 and denied,label+" actual damage in a contested match")
		if sim.mode==0:check(lost>0,label+" damage detaches vehicle parts")
	check(finished,label+" service cycle completed before debrief")
	check(not sim.can_service(serviced) and not sim.service(serviced),label+" no service after debrief")
	print(label," hits ",hits," max lost ",lost," service ",issued," score ",sim.score," time ",sim.ticks*.1)
	_verify_replay(sim,frames)

func _initialize():
	for side in teams:
		var stats:=Lab.analyze(side.parts)
		side.stats={"speed":stats.speed,"grip":stats.grip,"power":stats.power}
		side.rules=Code.rules(side.program)
	var saved:=teams.duplicate(true)
	for i in R.MISSIONS.size():
		for n in [32,64]:_mission(i,n)
	check(teams==saved,"Battle damage never changes either original build")
	print("Campaign integrity: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

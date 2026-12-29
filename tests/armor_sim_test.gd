extends SceneTree
## Run every field, force size and doctrine using the actual tank assemblies.
## An active game is also replayed from its serialized orders, tick by tick.
const Battle=preload("res://core/simulation/armor_sim.gd")
var checks:=0
var failures:=0
var captured:=[false,false,false]

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _setup(field:int,size:int,formation:int,n:=32)->Battle:
	var sim:=Battle.new()
	sim.start(Battle.scenario(field,size,formation,-1,n))
	var label:="%d/%d/%d @ %d "%[field,size,formation,n]
	check(sim.n==n and sim.board.marks[1]-sim.board.marks[0]>=n*.85,"Separated command posts")
	var counts:=[[0,0,0],[0,0,0]]
	var origins:={}
	var ready:=true
	for u in sim.units:
		counts[u.team][u.lane]+=1
		origins[u.origin]=true
		ready=ready and u.kind==0 and u.active and u.hp==u.max_hp and u.max_hp>0 and not u.path.is_empty()
		for tile in u.path:
			ready=ready and Battle.passable(sim.board.tiles[tile])
	check(ready and origins.size()==sim.units.size(),label+"distinct starting cells and live routes")
	check(counts==[[size+2,size+2,size+2],[size+2,size+2,size+2]],label+"six, nine or twelve tanks per side on three fronts")
	check(sim.owners==[-1,-1,-1] and sim.control==[0,0,0] and sim.score==[0,0],label+"neutral opening")
	return sim

# Count points from the visible field, independently of the simulator's totals.
func _match(sim:Battle,auto_order:bool,label:String):
	var away:={}
	var knockouts:=[0,0]
	var held:=[0,0]
	var spaced:=true
	var legal:=true
	for t in sim.time_limit*10:
		if auto_order and sim.ready():sim.issue(sim.snap.orders.size()%3)
		sim.step()
		var cols:={}
		for u in sim.units:
			if u.respawn:
				if not away.has(u.id):knockouts[1-u.team]+=1
				away[u.id]=true
				continue
			away.erase(u.id)
			if cols.has(u.column) and absf(cols[u.column]-u.pos.x)<Battle.GAP-.001:spaced=false
			cols[u.column]=u.pos.x
		for lane in 3:
			var owner:int=sim.owners[lane]
			var amount:int=sim.control[lane]
			legal=legal and absi(amount)<=100 and owner in [-1,0,1]
			if owner==-1:
				legal=legal and absi(amount)<100
			else:
				legal=legal and (amount>0 if owner==0 else amount<0)
				captured[lane]=true
				if sim.ticks%10==0:held[owner]+=1
		if sim.result!="":break
	check(spaced,label+"adequate headway after reinforcements")
	check(legal and sim.result!="" and (sim.score.max()>=sim.goal or sim.ticks==sim.time_limit*10),label+"valid ownership and victory conditions")
	check(held==sim.occupied and knockouts==sim.knockouts and sim.score==[held[0]+knockouts[0],held[1]+knockouts[1]],
		label+"one point per knockout and per second of possession")

func _balance(auto_order:bool,n:int):
	var wins:=[0,0,0]
	captured.fill(false)
	for field in 3:
		for size in 3:
			var outcomes:=[]
			for formation in 3:
				var sim:=_setup(field,size,formation,n)
				_match(sim,auto_order,"%d/%d/%d "%[field,size,formation])
				if sim.score[0]>sim.score[1]:wins[formation]+=1
				outcomes.append("%d:%d @ %.1fs"%[sim.score[0],sim.score[1],sim.ticks*.1])
			print(n," Armor field ",field,", ",6+size*3," vs ",6+size*3," (balanced/heavy/light): ",outcomes)
	print("Blue wins per formation (",("rotate orders" if auto_order else "no orders"),"): ",wins)
	check(captured==[true,true,true],"All three lanes can be captured")

func _boost():
	var sim:=_setup(0,0,0)
	check(sim.issue(1),"Accept middle lane order")
	for u in sim.units:
		# Remove terrain modifiers for the first two ticks.
		sim.board.tiles[u.origin]=3
		u.weapon_cool[Battle.GUN]=10
	for i in 2:sim.step()
	for u in sim.units:
		var boosted:bool=u.team==0 and u.lane==1
		var distance:float=2*Battle.STEP*u.speed*(1.3 if boosted else 1.0)
		check(is_equal_approx(absf(sim.pos(u.origin).x-u.pos.x),distance) and u.weapon_cool[Battle.GUN]==(7 if boosted else 8),
			"Only the selected blue lane moves 30% faster and reloads 50% faster")
	for i in 48:sim.step()
	check(sim.active_lane[0]==1,"Boost lasts for five seconds")
	sim.step()
	check(sim.active_lane[0]==-1 and not sim.ready(),"Boost expires before recharge")

# Freeze the opposing pairs in place to exercise a contested middle lane
# and a complete change of ownership on each flank without gunfire.
func _capture():
	var sim:=_setup(0,0,0)
	sim.time_limit=3
	for u in sim.units:
		u.weapon_cool[Battle.GUN]=100
		u.speed=0
		if u.lane==1 or u.lane==2*u.team:u.pos.x=14 if u.team==0 else 17
	for i in 9:sim.step()
	check(sim.owners==[-1,-1,-1] and sim.score==[0,0],"Partial control earns no points")
	sim.step()
	check(sim.owners==[0,-1,1] and sim.control==[100,0,-100] and sim.score==[1,1],"Only uncontested flanks score")
	for u in sim.units:
		if u.lane==1:continue
		if u.lane==2*u.team:u.pos=sim.pos(u.origin)
		else:u.pos.x=14 if u.team==0 else 17
	for i in 10:sim.step()
	check(sim.owners==[-1,-1,-1] and sim.control==[0,0,0] and sim.score==[1,1],"Neutralized beacons stop scoring")
	for i in 10:sim.step()
	check(sim.owners==[1,-1,0] and sim.score==[2,2] and sim.outcome==Battle.Outcome.DRAW and sim.result=="双方平局","Opposing capture and draw at time limit")
	sim.step()
	check(sim.ticks==30,"A finished battle stays frozen")

func _standoff():
	var sim:=_setup(0,0,0)
	var edited:Dictionary=sim.snap.duplicate(true)
	edited.services=[[1,sim.units.back().id]]
	sim.start(edited)
	for u in sim.units:
		u.hp-=10
		u.damage_tick=0
		u.disabled_weapons.append(Battle.GUN)
	sim.step()
	check(sim.units.back().team==1 and sim.units.back().repair==0,"Edited replay cannot order red repairs")
	for i in 28:sim.step()
	check(sim.units.all(func(u):return u.repair==0),"No automatic repair before three quiet seconds")
	sim.step()
	check(sim.units.all(func(u):return u.repair==20 and not u.respawn),"Broken guns trigger field repair on both teams")
	for i in 20:sim.step()
	check(sim.units.all(func(u):return u.disabled_weapons.is_empty() and u.hp==u.max_hp),"Both lines can fire again")

func _frame(sim:Battle)->Array:
	var row:=[sim.marked,sim.score.duplicate(),sim.control.duplicate(),sim.owners.duplicate(),sim.shots.duplicate(true)]
	for u in sim.units:
		row.append([u.pos,u.hp,u.repair,u.respawn,u.broken.duplicate(),u.shots])
	return row

func _replay(live:Battle,frames:Array):
	var replay:=Battle.new()
	replay.start(JSON.parse_string(JSON.stringify(live.snap)))
	for i in frames.size():
		replay.step()
		if _frame(replay)!=frames[i]:
			check(false,"Armor replay diverged at tick %d"%(i+1))
			return
	check(replay.ticks==live.ticks and replay.result==live.result and replay.events==live.events,"Replay result and combat log")

func _play(n:int):
	var sim:=_setup(0,2,0,n)
	var original:Array=sim.snap.teams.duplicate(true)
	var frames:=[]
	var fixed:=false
	var requested:=-1
	var denied:=false
	var target:=-1
	var sent:=-1
	var wreck:=-1
	var lost:=-1
	var returned:=false
	var position:=Vector3.ZERO
	var order:=0
	check(not sim.issue(-1) and not sim.issue(3),"Only valid lanes accept orders")
	check(not sim.service(-1) and not sim.service(0),"No maintenance for missing or pristine units")
	for t in sim.time_limit*10:
		if order<3 and sim.issue(order):
			check(not sim.issue((order+1)%3),"One order per charge")
			if order>0:check(sim.ticks-sent==120,"Command recharges in 12 seconds")
			sent=sim.ticks
			order+=1
		sim.step()
		frames.append(_frame(sim))
		if sim.result!="":break
		for u in sim.units:
			if u.team==0 and u.respawn and wreck<0:
				wreck=u.id
				lost=sim.ticks
				check(not sim.service(wreck),"Cannot rush a disabled tank's return")
			if u.repair>0 or u.hp<=0 or u.hp==u.max_hp:continue
			if u.team==1 and not denied:
				check(not sim.can_service(u.id) and not sim.service(u.id),"Cannot stop a rival for maintenance")
				denied=true
			if u.team==0 and target<0 and not u.broken.is_empty() and sim.can_service(u.id):
				check(sim.service(u.id) and not sim.service(u.id),"One friendly maintenance request")
				target=u.id
				requested=sim.ticks
				position=u.pos
		if target>=0 and not fixed:
			var ally:Dictionary=sim.units[target]
			var elapsed:=sim.ticks-requested
			if elapsed>0 and elapsed<=20:
				check(ally.pos==position and ally.repair==21-elapsed,"Two seconds stationary while reassembling")
			elif elapsed==21:fixed=ally.hp==ally.max_hp and ally.broken.is_empty() and ally.repair==0
		if wreck>=0 and not returned:
			var tank:Dictionary=sim.units[wreck]
			if not tank.respawn:
				check(sim.ticks-lost==40 and tank.pos.x<=Battle.Fields.launch(n,true)+1 and tank.hp==tank.max_hp and tank.broken.is_empty(),"Disabled tank returns intact after four seconds")
				returned=true
	check(order==3 and sim.snap.orders.size()==3,"Commands recorded on all lanes")
	check(fixed and denied and returned,"Both repairs and recovery occurred during play")
	check(sim.snap.teams==original,"Armor damage does not alter tank templates")
	check(sim.result!="" and not sim.issue(1) and not sim.service(target),"No commands after settlement")
	_replay(sim,frames)

func _priority():
	var sim:=_setup(0,0,0)
	var blue:Dictionary=sim.units[0]
	var first:Dictionary=sim.units[6]
	var second:Dictionary=sim.units[7]
	check(not sim.designate(-1) and not sim.designate(0) and not sim.designate(99),"Only real opponents can be marked")
	check(sim.designate(7) and not sim.designate(7),"One target order per tick")
	sim.step()
	check(sim.marked==7 and sim._enemy(blue)==-1,"Target selection cannot increase range")
	blue.pos=Vector3(13,0,6)
	first.pos=Vector3(17,0,6)
	second.pos=Vector3(18,0,10)
	check(sim._enemy(blue)==7,"Farther marked enemy comes first")
	sim.board.tiles[8*32+16]=9
	check(sim._enemy(blue)==6,"Cover still blocks marked shots")
	sim.board.tiles[8*32+16]=3
	second.hp=1
	sim.integrity.impact(sim,blue,second,10)
	sim.step()
	check(sim.marked==-1 and not sim.can_mark(7),"A knockout clears the mark")
	sim.start(Battle.scenario(2,1,1))
	var frames:=[]
	for i in 300:
		if i in [10,21,22,70,110]:sim.designate(9 if i<=21 else 12)
		sim.step()
		frames.append(_frame(sim))
		if not sim.result.is_empty():break
	_replay(sim,frames)

func _initialize():
	_priority()
	_boost()
	_capture()
	_standoff()
	for n in [32,64,128]:
		_play(n)
		_balance(false,n)
		_balance(true,n)
	print("Armor simulation: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

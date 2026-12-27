extends SceneTree
const S=preload("res://core/strategy/strategy_sim.gd")
const A=preload("res://core/strategy/strategy_map.gd")
const C=preload("res://core/maps/world_battlefields.gd")
const M=S.Modes
var checks:=0
var errors:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func start(board:Dictionary,level:=1)->S:
	var sim:=S.new()
	sim.start(S.snapshot(A.make(board).map,level))
	check(sim.units.size()==(10 if sim.has_enemy else 5),"Full deployment on "+board.name)
	return sim

func _audit(s:S):
	for side in 2:
		var e:=s.economy
		check(e.stock[side]==200+e.income[side]-e.spent[side] and e.stock[side]>=0,"Shared economy")
		check(e.count(s,side,true)<=8 and e.count(s,side,false,true)<=16,"No extra buildings or troops")
		for u in s.units:
			check(u.queue.size()<=5,"Limited queue")

func _reproduce(s:S):
	var other:=S.new()
	other.start(JSON.parse_string(JSON.stringify(s.snap)),true)
	check(other.opponent==null,"No AI during playback")
	for t in s.ticks:other.step()
	check(s.score==other.score and s.result==other.result and s.weather==other.weather,"Reproduce outcome")
	check(s.economy.stock==other.economy.stock and s.economy.spent==other.economy.spent,"Reproduce spending")
	check(s.units.size()==other.units.size() and s.events==other.events,"Reproduce roster and timeline")
	for i in mini(s.units.size(),other.units.size()):
		var a:Dictionary=s.units[i]
		var b:Dictionary=other.units[i]
		check(a.pos==b.pos and a.hp==b.hp and a.broken==b.broken and a.design==b.design and a.shots==b.shots,"Reproduce actor "+str(i))

func _campaign():
	for i in 6:
		var s:=start(C.create(i,32),i%3)
		check(s.issue("skill",[],i%2)=="","Skill")
		check(s.issue("skill",[],1-i%2)!="","Only one skill")
		if s.has_enemy:check(s.issue("attack_move",[4],s.board.marks[2])=="","Attack")
		for t in 1600:
			s.step()
			if t==9:check(s.front.end_tick>s.ticks and s.front.used==i%2,"Skill is active")
			if t==60:check(s.front.multiplier(s,0)==1 and s.front.multiplier(s,1)==1,"Skill expires")
			if t%100==0:_audit(s)
			if s.finished():break
		if s.has_enemy:
			check(s.economy.built[1]>=1 and s.economy.made[1]>=1,"Computer builds and trains")
			check(s.snap.commands.any(func(c):return c.team==1),"Recorded opposing decisions")
		else:check(s.waves_sent>=2,"Waves reach defender")
		check(s.front.challenges(s.board).size()==2,"Separate stars")
		if i==3:
			check(s.weather==3 and s.alerts.any(func(row):return "增援" in row.text),"Scripted weather and reinforcement")
			_reproduce(s)
		if i==1:check(s.weather==0,"Sun after rain")

func _supply():
	var b:=A.World.create_map(32,true)
	b.mode=M.Id.TRANSPORT
	var s:=start(b)
	check("补给站" in s.front.advice(s) and s.issue("build",[1],b.marks[0]+5,"tower")!="","Construction directs workers to posts, without towers")
	check(s.issue("move",[4],s.board.posts[0])=="","Secure first line")
	for j in 4800:
		if j==3000:
			check(s.score[0]==2 and s.convoys[0]==6 and s.units[3].state=="等待补给站接通","Bridge needs a second supply line")
			check(s.issue("move",[2],s.board.posts[1])=="","New supply line")
		s.step()
		if s.finished():break
	check(s.economy.posts[0]>0 and s.front.assessment(s).stars==3,"Complete three bridge segments")
	_reproduce(s)
	b.mode=M.Id.FREE
	s=start(b)
	for i in 75:s.step()
	s.end_practice()
	check(s.result=="演练结束","Sandbox stops on request")
	_reproduce(s)

func _defend():
	var s:=start(C.create(2,32))
	for j in 6000:
		if j in [0,250,500,1000,1500,2000,2600,3100]:
			for cell in s.grid.around(s.board.marks[0]+4,6):
				if s.issue("build",[1],cell,"tower").is_empty():break
		s.step()
		if s.finished():break
	check(s.waves_sent==10 and s.ticks>5400,"Wait for last wave to clear")
	check(s.outcome==s.Outcome.DEFENDED and s.score[1]==0,"Defense can win")
	check("30 秒" in s.front.advice(s),"Defense advice highlights the missing bonus")
	check(s.units[0].hp==s.units[0].max_hp,"Storms respect headquarters")
	_reproduce(s)

func _armor():
	var s:=start(A.Armor.create(0,32),2)
	for j in 3:check(s.issue("move",[[4,3,2][j]],s.board.flags[j])=="","All lanes reachable")
	for j in 6000:
		s.step()
		if j%200==0:_audit(s)
		if s.finished():break
	check(s.finished() and s.ticks>=4800 and s.ticks<=6000,"Three-beacon contest has a time limit")
	check(s.casualties[1]+s.casualties[0]>0 and s.score[1]+s.score[0]>0,"Active skirmish")
	_reproduce(s)

func _initialize():
	_campaign()
	_supply()
	_defend()
	_armor()
	print("Strategy objectives: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

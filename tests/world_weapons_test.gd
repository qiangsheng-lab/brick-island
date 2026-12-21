extends SceneTree
## Simulation tests use real powered pieces and the same JSON snapshot as replay.
const Sim=preload("res://core/simulation/world_sim.gd")
const Bricks=preload("res://shared/rendering/bricks.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const BUBBLE="bubble_cannon"
const FROST="frost_cannon"
const PULSE="pulse_cannon"
const SHIELD="shield_emitter"
const ROW=16*32
var checks:=0
var failures:=0

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)

func _side(keys:Array)->Dictionary:
	var parts:=Bricks.starter()
	if not keys.is_empty():
		Bricks._add(parts,"plate_4x8",-2,-4,22,"ffffff")
		for i in keys.size():
			Bricks._add(parts,keys[i],-2+2*(i%2),-3+3*(i>>1),23,"ff7700")
	return {"rules":{"time":240,"goal":10,"pace":1.0,"route":0,"wave":15,"left":1.0,"right":1.0},
		"parts":parts,"stats":{"speed":1.0,"grip":1.0}}

func _fixture(blue:Array,red:Array=[],mode:=0)->Dictionary:
	var board:=Sim.create_map(32,true)
	board.mode=mode
	board.marks=[ROW+2,ROW+29,ROW+27]
	board.units=[[0,0,ROW+9],[1,0,ROW+12]]
	var teams:=[_side(blue),_side(red)]
	return {"teams":teams,"map":board,"rules":teams[0].rules.duplicate(true)}

func _fire():
	for item in [[BUBBLE,0],[FROST,1],[PULSE,4]]:
		var key:String=item[0]
		var spec:Dictionary=Weapons.SPECS[key]
		var sim:=Sim.new()
		sim.start(_fixture([key],[],item[1]))
		var gun:Dictionary=sim.units[0]
		var target:Dictionary=sim.units[1]
		var origin:Vector3=target.pos
		sim.step()
		check(sim.shots==[{"source":0,"target":1,"kind":key,"blocked":false}],"Shot targets opponent on the current tick: "+key)
		check(gun.shots==1 and gun.weapon_cool[key]==spec.cooldown,"The selected piece starts charging")
		check(is_equal_approx(target.pos.x-origin.x,target.speed*Sim.STEP*(1-spec.slow)),"Movement uses the slowdown fraction")
		check(target.chill==(spec.duration if key==FROST else 0),"Only frost sets the ice timer")
		for i in spec.duration-1:sim.step()
		check(target.slow==spec.slow and sim.shots.is_empty(),"Effect persists without firing again")
		sim.step()
		check(target.slow==0.0 and target.chill==0,"Normal pace is restored on time")
		for i in spec.cooldown-spec.duration-1:sim.step()
		check(gun.shots==1 and gun.weapon_cool[key]==1,"No early launch")
		sim.step()
		check(gun.shots==2,"Recharges on the exact tick")
	var state:=_fixture([FROST])
	state.teams[1].actor={"gear":"能量盾"}
	var sim:=Sim.new()
	sim.start(state)
	sim.step()
	check(sim.units[1].chill==8,"Existing rider protection halves the effect")
	state.teams[1].actor={}
	state.map.units.insert(1,[0,0,ROW+8])
	sim.start(state)
	sim.step()
	check(sim.shots.size()==2 and sim.units[2].slow==.6,"Two hits do not compound or immobilize the target")
	check(sim.units[2].pos.x>12,"The target can still advance")

func _selection():
	var sim:=Sim.new()
	var state:=_fixture([BUBBLE,FROST,PULSE,SHIELD])
	var blue:Dictionary=state.teams[0].rules
	for mode in 6:
		blue.weapon=mode
		sim.start(state)
		sim.step()
		var u:Dictionary=sim.units[0]
		check(u.weapons.size()==[4,2,2,2,1,0][mode],"Program filters installed pieces")
		if mode in [1,2,3]:
			check(sim.shots.size()==1 and sim.shots[0].kind==[BUBBLE,FROST,PULSE][mode-1],"Use selected launcher")
		elif mode>=4:
			check(sim.shots.is_empty() and (SHIELD in u.weapons)==(mode==4),"Defend only and off are distinct")
	blue.weapon=0
	state.map.units[1][2]=ROW+15
	sim.start(state)
	sim.step()
	check(sim.shots.size()==1 and sim.shots[0].kind==FROST,"Use the piece in range")
	state.map.units[1][2]=ROW+16
	sim.start(state)
	sim.step()
	check(sim.shots.is_empty() and sim.units[0].weapon_cool[FROST]==0,"No cooldown if nothing is in range")
	state.map.units=[[0,0,ROW+9],[1,1,ROW+10],[1,3,ROW+11]]
	for aim in 2:
		blue.aim=aim
		sim.start(state)
		var runner:Dictionary=sim.units[2]
		runner.index=2
		runner.pos=sim.pos(runner.path[2])
		sim.step()
		check(sim.shots.size()==1 and sim.shots[0].target==aim+1,"Nearest and leading priorities can select different opponents")
	state=_fixture([BUBBLE])
	state.map.units=[[0,0,ROW+9],[0,1,ROW+10],[1,2,ROW+11],[1,1,ROW+12],[1,3,ROW+13],[1,3,ROW+8]]
	sim.start(state)
	sim.units[3].wait=3
	sim.units[4].active=false
	sim.units[5].hold=true
	sim.step()
	check(sim.shots.is_empty(),"Never target allies, towers, waiting, absent or entrenched units")
	state=_fixture([FROST],[],3)
	sim.start(state)
	sim.step()
	check(sim.units[0].weapons.is_empty() and sim.shots.is_empty(),"Bridge deliveries remain peaceful")
	state=_fixture([FROST])
	state.teams[0].parts.back().y+=10
	sim.start(state)
	sim.step()
	check(sim.shots.is_empty(),"An unpowered floating cannon cannot fire")

func _pulse():
	var sim:=Sim.new()
	var state:=_fixture([PULSE])
	state.map.units=[[0,0,ROW+9],[1,0,ROW+12],[1,1,ROW+13],[1,3,ROW+14],[1,0,ROW+15],[0,1,ROW+11]]
	sim.start(state)
	sim.step()
	check(sim.units[0].shots==1 and sim.shots.size()==3,"One star ring affects three movers")
	for i in [1,2,3]:
		check(sim.units[i].slow==.4 and sim.shots[i-1].target==i,"Ring covers the target and two neighbours up to two tiles away")
	check(sim.units[4].slow==0 and sim.units[5].slow==0,"The ring excludes distant and friendly units")
	state.map.units.append([1,1,ROW+12+32])
	sim.start(state)
	sim.step()
	check(sim.shots.size()==3 and sim.units[3].slow==0,"Only the closest two neighbours receive splash")

func _shield():
	var sim:=Sim.new()
	var state:=_fixture([BUBBLE],[SHIELD])
	sim.start(state)
	sim.step()
	var guarded:Dictionary=sim.units[1]
	check(sim.shots[0].blocked and guarded.slow==0 and guarded.blocks==1,"Charged shield protects a truck")
	for i in 12:sim.step()
	check(not sim.shots[0].blocked and guarded.slow==.3 and guarded.blocks==1,"It cannot intercept while recharging")
	state=_fixture([SHIELD])
	state.map.units[1][1]=2
	state.teams[0].stats.speed=0
	sim.start(state)
	guarded=sim.units[0]
	sim.step()
	check(sim.shots==[{"source":1,"target":0,"kind":"tower","blocked":true}] and guarded.wait==0,"Shield blocks a standard tower")
	check(sim.units[1].hit_index==-1 and sim.units[1].delivered==0,"A blocked tower shot has no duplicate hit")
	for i in 33:sim.step()
	check(guarded.wait==12 and sim.shots.is_empty(),"An unblocked regular bubble uses the original tower effect")
	for i in 33:sim.step()
	check(guarded.blocks==2 and sim.shots[0].blocked,"Shield automatically recharges")

func _defence():
	var state:=_fixture([PULSE,SHIELD],[],2)
	state.map.units.append([0,2,ROW+6])
	var sim:=Sim.new()
	sim.start(state)
	check(sim.units.size()==1 and sim.units[0].weapons==[PULSE],"Only blue towers deploy, without shields")
	sim.next_wave=100
	for cell in [ROW+10,ROW+11,ROW+12,ROW+10-32]:sim.add_unit(1,4,cell,0)
	sim.units.back().wait=2
	sim.step()
	check(sim.score==[3,0] and sim.units[0].delivered==3,"Each cloud caught by the pulse scores exactly once")
	check(sim.shots.size()==3 and sim.units[4].active,"Invisible clouds are protected until spawning")
	sim.step()
	check(sim.shots.is_empty() and sim.score==[3,0],"A collected cloud cannot be collected twice")
	sim.units[4].pos=sim.pos(ROW+8)
	sim.step()
	check(sim.score[0]==4 and sim.units[0].hit_index==4,"Base tower remains operational while a weapon charges")
	state.map.units.append([0,2,ROW+7])
	sim.start(state)
	sim.next_wave=100
	sim.add_unit(1,4,ROW+10,0)
	sim.step()
	check(sim.score==[1,0] and sim.shots.size()==1,"Two armed towers sharing a target never collect it twice")
	check(sim.units[1].weapon_cool[PULSE]==0,"The second tower keeps its own unused charge")

func _replay():
	var state:=_fixture([FROST,BUBBLE,SHIELD],[PULSE,SHIELD])
	state.teams[1].rules.aim=1
	var copy:=state.duplicate(true)
	var a:=Sim.new()
	var b:=Sim.new()
	a.start(state)
	b.start(JSON.parse_string(JSON.stringify(state)))
	var identical:=true
	for i in 600:
		a.step()
		b.step()
		identical=identical and a.shots==b.shots and a.units[0].pos==b.units[0].pos and a.units[1].pos==b.units[1].pos
	check(identical and a.events==b.events and a.score==b.score,"Replay preserves shots, positions and scoring")
	check(state==copy and a.units[0].shots>1 and a.units[1].shots>1,"Firing never edits the archived blueprint")
	check(a.events.size()<30,"Per-tick impacts never flood the match history")
	state.teams[0].erase("parts")
	state.teams[1].erase("parts")
	a.start(state)
	a.step()
	check(a.shots.is_empty() and a.units[0].weapons.is_empty() and a.units[1].shots==0,"A legacy snapshot starts with no leftover weapons")

func _initialize():
	_fire()
	_selection()
	_pulse()
	_shield()
	_defence()
	_replay()
	print("World weapons: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

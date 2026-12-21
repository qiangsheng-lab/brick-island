extends "res://tests/world_weapons_test.gd"
## Exercise the same parts, power paths and timers used by the interactive map.
const Integrity=preload("res://core/simulation/integrity.gd")

func _bring_to(sim:Sim,u:Dictionary,percent:int):
	var desired:=floori(u.max_hp*percent*.01)
	sim.integrity.impact(sim,sim.units[1],u,u.hp-desired+u.armor,"测试冲击")
	check(u.hp==desired,"Damage applies armor before checking thresholds")

func _parts():
	var snap:=_fixture([FROST])
	snap.map.units.append([0,0,ROW+3])
	var pristine:Dictionary=snap.duplicate(true)
	var sim:=Sim.new()
	sim.start(snap)
	var u:Dictionary=sim.units[0]
	var source:Dictionary=sim.units[1]
	var parts:Array=snap.teams[0].parts
	check(u.hp==u.max_hp and u.armor>0 and not sim.service(0),"A pristine vehicle needs no repairs")
	sim.integrity.impact(sim,source,u,0)
	check(u.last_hit.is_empty() and u.hp==u.max_hp,"No phantom damage")
	_bring_to(sim,u,80)
	check(u.broken.size()==1 and u.armor==u.base_armor-1,"Exposed shell loses armor")
	check(u.mass<u.base_mass,"Detached pieces no longer contribute collision mass")
	check(u.last_hit.absorbed==u.base_armor and u.last_hit.damage==u.max_hp-u.hp,"Report uses pre-hit armor")
	_bring_to(sim,u,55)
	check(parts[u.broken[1]].kind=="track" and u.move_factor==.5,"Loss of one actual tread halves drive connectivity")
	_bring_to(sim,u,36)
	check(parts[u.broken[2]].kind==FROST and FROST in u.disabled_weapons,"A detached cannon is disconnected")
	sim.step()
	check(u.shots==0 and u.weapon_cool[FROST]==0,"Broken weapon cannot fire even when ready")
	var stopped:Vector3=u.pos
	u.wait=9
	_bring_to(sim,u,20)
	check(u.hp>0 and u.offline and u.repair==Integrity.RECOVERY and u.wait==0,"Power failure immediately starts recovery")
	check(not sim.can_service(0) and not sim.service(0),"Automatic repairs cannot be shortened")
	var hp:int=u.hp
	sim.integrity.impact(sim,source,u,999)
	check(u.hp==hp and u.broken.size()==4,"No extra hits during recovery")
	for i in Integrity.RECOVERY-1:sim.step()
	check(u.offline and u.pos==stopped and u.repair==1,"No movement during the whole recovery period")
	sim.step()
	check(u.hp==u.max_hp and u.armor==u.base_armor and u.pos!=stopped and u.move_factor==1.0 and u.mass==u.base_mass,"Back to full capability")
	check(u.broken.is_empty() and u.disabled_weapons.is_empty() and not u.offline and u.drops==4 and u.restores==1,"Reassembly preserves statistics")
	check(sim.units[2].drops==0 and sim.units[2].restores==0 and snap==pristine,"Copies of the same build are independent and the original is unchanged")
	sim.integrity.impact(sim,source,u,999)
	check(u.hp==u.max_hp,"Short protection after repair")
	for i in Integrity.IMMUNITY:sim.step()
	sim.integrity.impact(sim,source,u,999)
	check(u.hp==0 and u.broken.size()==5 and u.repair>0 and u.last_damage==u.max_hp,"Heavy hits cross multiple thresholds without negative durability")
	sim.start(snap)
	check(sim.units[0].hp==u.max_hp and sim.units[0].drops==0,"A new round resets damage")

func _direction_and_backup():
	var sim:=Sim.new()
	var state:=_fixture([FROST,FROST])
	var parts:Array=state.teams[0].parts
	var sides:=[]
	for direction in [Vector3.LEFT,Vector3.RIGHT]:
		sim.start(state)
		var u:Dictionary=sim.units[0]
		sim.units[1].pos=u.pos+direction
		_bring_to(sim,u,40)
		sides.append(u.broken[1])
		check(parts[u.broken[2]].kind==FROST and u.disabled_weapons.is_empty(),"A powered spare cannon keeps the weapon online")
		sim.step()
		check(u.shots==1,"The remaining powered gun can still fire")
	check(sides[0]!=sides[1],"Opposite hit directions select opposite treads")

func _crew():
	var sim:=Sim.new()
	var snap:=_fixture([])
	snap.map.units=[[0,1,ROW+9],[1,3,ROW+12]]
	snap.teams[0].actor={"gear":"能量盾","role":"守卫"}
	sim.start(snap)
	var person:Dictionary=sim.units[0]
	var bot:Dictionary=sim.units[1]
	sim.integrity.impact(sim,bot,person,19)
	check(person.hp==68 and person.armor==7,"Personal protection stacks with guard training")
	for i in 29:sim.step()
	check(person.hp==68,"Rest takes three quiet seconds")
	sim.step()
	check(person.hp==73 and person.regen_tick==sim.ticks,"First five stamina points")
	for i in 10:sim.step()
	check(person.hp==78,"Regeneration continues every second")
	for i in 9:sim.step()
	check(sim.service(0) and not sim.service(0),"A rest is queued only once even just before full stamina")
	sim.step()
	check(person.repair==Integrity.SERVICE and person.hp==78,"Explicit rest wins over same-tick regeneration")
	for i in Integrity.SERVICE+Integrity.IMMUNITY:sim.step()
	check(person.hp==80 and person.restores==1,"Active rest refills stamina")
	for u in sim.units:
		u.hold=true
		u.load=true
		sim.integrity.impact(sim,bot,u,999)
		check(not u.load and not u.hold and u.repair==40 and u.hp==0,"Exhaustion releases the objective and cargo")
	var score:=sim.score.duplicate()
	sim.step()
	for u in sim.units:
		check(u.pos==sim.pos(snap.map.marks[u.team]) and u.index==0 and not u.path.is_empty(),"Each unit returns to its own camp")
	for i in 39:sim.step()
	check(person.hp==person.max_hp and bot.hp==bot.max_hp and sim.score==score,"Return to base is never a delivery")

func _bump(speed:float,mode:=0)->Dictionary:
	var sim:=Sim.new()
	sim.start(_fixture([],[],mode))
	var a:Dictionary=sim.units[0]
	var b:Dictionary=sim.units[1]
	a.old_pos=Vector3.ZERO
	a.pos=Vector3.RIGHT*speed*Sim.STEP
	b.old_pos=Vector3.RIGHT
	b.pos=b.old_pos
	sim.integrity.collisions(sim)
	check(a.hp==b.hp and a.last_hit==b.last_hit,"Mutual impacts use the same relative energy")
	var hp:int=a.hp
	sim.integrity.collisions(sim)
	check(hp==a.hp,"One contact is not billed twice")
	return a.last_hit

func _impact_energy():
	check(_bump(0).is_empty() and _bump(-3).is_empty(),"Stationary and separating pairs have no collision")
	var first:=_bump(2.0)
	var second:=_bump(4.0,4)
	check(first.cause=="车辆碰撞" and is_equal_approx(second.energy,first.energy*4),"Twice the closing speed means four times the energy")
	check(second.power>first.power and _bump(18).power<=30,"Higher energy gives a stronger but bounded hit")

func _weapons_and_replays():
	var sim:=Sim.new()
	sim.start(_fixture([BUBBLE],[SHIELD]))
	sim.step()
	var red:Dictionary=sim.units[1]
	check(red.blocks==1 and red.last_hit.is_empty() and red.hp==red.max_hp,"A blocked projectile cannot cause damage")
	sim.start(_fixture([BUBBLE],[FROST]))
	sim.step()
	var blue:Dictionary=sim.units[0]
	red=sim.units[1]
	check(blue.last_hit.power==26 and red.last_hit.power==22 and blue.shots==red.shots,"Same-tick volleys reach both vehicles")
	check(sim.service(0) and sim.service(1) and not sim.service(-1),"Both teams are controllable in sandbox mode")
	check(sim.snap.services==[[2,0],[2,1]],"Only tick and unit ID belong to the snapshot")
	var replay:=Sim.new()
	replay.start(JSON.parse_string(JSON.stringify(sim.snap)))
	replay.step()
	for i in 42:
		sim.step()
		replay.step()
		for u in sim.units:
			var copy:Dictionary=replay.units[u.id]
			check(u.hp==copy.hp and u.repair==copy.repair and u.broken==copy.broken and u.pos==copy.pos,"Sandbox repairs replay deterministically")
	var legacy:=_fixture([BUBBLE])
	legacy.integrity=0
	sim.start(legacy)
	sim.step()
	check(sim.units[1].slow>0 and sim.units[1].max_hp==0 and not sim.service(1),"Legacy recordings retain slowdown alone")
	sim.start(_fixture([BUBBLE],[],3))
	check(not sim.integrity.enabled and sim.units[0].max_hp==0,"Bridge engineering stays peaceful")

func _fort():
	var state:=_fixture([],[],2)
	state.map.units=[[0,2,ROW+25]]
	var sim:=Sim.new()
	sim.start(state)
	sim.next_wave=1000
	sim.add_unit(1,4,ROW+28,0,true)
	var tower:Dictionary=sim.units[0]
	var storm:Dictionary=sim.units[1]
	sim.step()
	check(tower.hp==60 and not storm.charged and storm.hp==12 and sim.score==[0,0],"Charged cloud returns fire and survives the first bubble")
	check(sim.service(0) and not sim.service(1),"Only a tower can be repaired in defense")
	var timer:int=tower.cool
	for i in Integrity.SERVICE:sim.step()
	check(tower.cool==timer and tower.hp==60 and tower.repair==1 and storm.hp==12,"Inactive tower stops and the cloud cannot return fire twice")
	sim.step()
	check(tower.hp==90 and tower.repair==0,"Tower is ready to work again")
	sim.integrity.impact(sim,tower,storm,Integrity.TOWER_HIT)
	sim.integrity.impact(sim,tower,storm,Integrity.TOWER_HIT)
	check(sim.score==[1,0] and not storm.active and tower.delivered==1,"Cloud collection scores exactly once")

func _initialize():
	_parts()
	_direction_and_backup()
	_crew()
	_impact_energy()
	_weapons_and_replays()
	_fort()
	print("Integrity: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

extends SceneTree
## Independently feed deterministic damage snapshots into the live stage.
## A fast replay, a paused frame and a single step must agree on the pose.
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Build=preload("res://shared/rendering/assembly.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const People=preload("res://features/characters/people.gd")
const KEY="frost_cannon"
var stage:=Stage.new()
var fx:=stage.damage_fx
var sim:=Sim.new()
var checks:=0
var failed:=0

func _initialize():_run.call_deferred()

func vehicle(parts:Array)->Node3D:
	return Build.make(parts)

func person(actor:Dictionary)->Node3D:
	return People.make(actor)

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)

func _start(defence:bool,backup:=false):
	var parts:=Build.Bricks.starter()
	var extras:=Weapons.Mount.suggest(parts,KEY,"3598fa")
	parts.append_array(extras.parts)
	if backup:
		parts.append({"kind":"battery","c":"27518c","r":0,"x":10,"z":0,"y":0})
		parts.append({"kind":KEY,"c":"3598fa","r":0,"x":10,"z":0,"y":5})
	var snap:={"map":Sim.create_map(32,true),"parts":parts,"actor":{},"stats":{"speed":1,"grip":1},
		"rules":{"time":100,"goal":8,"wave":10,"pace":1,"route":0,"left":1,"right":1}}
	var lane:=16*32
	snap.map.mode=2 if defence else 4
	snap.map.units=[[0,2,lane+10]] if defence else [[0,0,lane+10],[1,1,lane+13]]
	sim.start(snap)
	if defence:sim.add_unit(1,4,lane+13,0)
	for u in sim.units:
		u.broken=[]
		u.disabled_weapons=[]
		u.hp=40
		u.max_hp=40
		u.offline=false
		u.damage_tick=-1
		u.last_damage=0
		u.repair=0
	stage.remove_pawns()
	stage.load_world(snap.map)
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)

func _vehicle():
	_start(false)
	var a:Dictionary=stage.pawns[0]
	var u:Dictionary=sim.units[0]
	var old:=sim.snap.duplicate(true)
	var part:Node3D=a.model.get_child(0)
	var start:=part.global_transform
	check(a.drive.lanes.size()==2 and a.reach.visible,"Both treads and firing range are initially present")
	sim.ticks=1
	u.broken.append(0)
	u.damage_tick=1
	u.last_damage=10
	u.disabled_weapons.append(KEY)
	u.hp=30
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	check(not a.reach.visible and not part.visible and a.drive.lanes.size()==1,"Disabled gun and missing tread lose range and ground contact")
	check(fx._loose.size()==1 and fx._marks.multimesh.visible_instance_count==6,"One ballistic piece and one burst")
	if fx._loose.is_empty():return
	var d:Dictionary=fx._loose[0]
	check(d.node.name==part.name and d.mount.is_equal_approx(start),"Use actual part geometry at its attachment point")
	stage.between(sim,.5)
	var pose:Transform3D=d.node.transform
	stage.between(sim,.5)
	check(pose==d.node.transform and pose.origin.y>start.origin.y,"Paused interpolation does not advance the rising part")
	if DisplayServer.get_name()!="headless":
		check(a.drive._marks.get_instance_transform(0).basis.x.is_zero_approx(),"Tread motion stripes hidden")
	fx.draw_at(d.born+d.land,stage.cam)
	check(is_equal_approx(d.node.position.y,d.ground),"Gravity reaches the landing tile")
	fx.draw_at(d.born+d.land+.06,stage.cam)
	check(d.node.position.y>d.ground,"Damped rebound")
	sim.ticks=2
	u.repair=20
	stage.apply_sim(sim,false)
	stage.between(sim,.8)
	check(fx._working.size()==1 and fx._marks.multimesh.visible_instance_count>=4,"Repair marker appears while playing")
	sim.ticks=22
	u.hp=40
	u.repair=0
	u.broken.clear()
	u.disabled_weapons.clear()
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	check(a.reach.visible and part.visible and a.drive.lanes.size()==2,"Repair restores the same node, range and drive")
	check(fx._loose.is_empty() and fx._working.is_empty() and fx._bursts.back().healed,"Recycled fragments leave a recovery sparkle")
	check(sim.snap==old,"No edits to the archived design")
	sim.ticks+=1
	for i in fx.CAP+4:u.broken.append(i)
	stage.apply_sim(sim)
	check(fx._loose.size()==fx.CAP and fx.get_child_count()==fx.CAP+1,"Detached geometry has a fixed upper bound")
	stage.remove_pawns()
	check(fx._loose.is_empty() and fx.get_child_count()==1 and fx._marks.multimesh.visible_instance_count==0,"Leaving playback clears visual state")

func _camp():
	_start(false)
	var person_:Dictionary=sim.units[1]
	var a:Dictionary=stage.pawns[1]
	sim.ticks=1
	sim.shots=[{"source":0,"target":1,"kind":KEY,"blocked":false}]
	stage.apply_sim(sim)
	sim.ticks+=1
	sim.shots=[]
	person_.repair=39
	person_.pos=sim.pos(sim.board.marks[1])
	stage.apply_sim(sim)
	stage.between(sim,.5)
	check(a.from==a.target and a.root.position==person_.pos and a.motion.delta==0,"Instant return has no runaway pose or travel trail")
	check(stage.weapon_fx._shots[0].follow==null,"Projectile stays near its actual impact")
	person_.repair=0
	sim.ticks+=1
	stage.apply_sim(sim)
	sim.ticks+=30
	person_.regen_tick=sim.ticks
	stage.apply_sim(sim)
	check(fx._bursts.size()==1 and fx._bursts[0].healed,"A stamina increment has its own green sparkle")

func _backup():
	_start(false,true)
	var a:Dictionary=stage.pawns[0]
	var u:Dictionary=sim.units[0]
	var first:Vector3=a.mounts[KEY]
	sim.ticks=1
	u.broken.append(sim.snap.parts.size()-3)
	stage.apply_sim(sim)
	check(a.mounts[KEY]!=first,"Backup launcher takes over when the first falls off")
	sim.ticks+=1
	u.broken.clear()
	stage.apply_sim(sim)
	check(a.mounts[KEY]==first,"Repair restores the original launch point")

func _tower():
	_start(true)
	var a:Dictionary=stage.pawns[0]
	var tower:Dictionary=sim.units[0]
	var cloud:Dictionary=sim.units[1]
	check(stage.pawns[1].model.get_child_count()>=3,"Strong cloud has its own crown")
	sim.ticks=1
	sim.shots=[{"source":0,"target":1,"kind":KEY,"blocked":false}]
	cloud.hp=16
	stage.apply_sim(sim)
	check(not stage.weapon_fx._shots[0].caught,"A surviving cloud is not visually collected")
	sim.ticks+=1
	sim.shots=[]
	tower.repair=40
	tower.offline=true
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	check(not a.turrets[KEY].visible and not a.reach.visible and a.model.scale.y<1,"Tower retracts while offline")
	sim.ticks+=40
	tower.repair=0
	tower.offline=false
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	check(a.turrets[KEY].visible and a.reach.visible and is_equal_approx(a.model.scale.y,1),"Tower restores after service")

func _run():
	root.add_child(stage)
	stage.init(self)
	_vehicle()
	_backup()
	_camp()
	_tower()
	stage.free()
	print("Damage visuals: %d checks, %d failures"%[checks,failed])
	quit(1 if failed else 0)

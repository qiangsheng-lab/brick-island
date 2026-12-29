extends SceneTree
## The armor arena uses actual workshop parts. The custom cupola belongs
## exclusively to the arena renderer, and its motion follows the replay clock.
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Build=preload("res://shared/rendering/assembly.gd")
const Sim=preload("res://core/simulation/armor_sim.gd")
const Lab=preload("res://features/test_drive/lab.gd")
const Tank=preload("res://shared/rendering/armor_tank.gd")
const Arms=preload("res://core/weapons/weapons.gd")
var stage:=Stage.new()
var sim:=Sim.new()
var failed:=0
var checks:=0

func _initialize():_run.call_deferred()

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)

func vehicle(parts:Array)->Node3D:return Build.make(parts)

func _parts():
	for team in 2:
		var pieces:=Tank.parts(team)
		var stats:=Lab.analyze(pieces)
		check(stats.code=="ok" and stats.connected==2 and stats.motors==2 and stats.track,"Both motors actually turn a grounded track")
		var solid:=true
		var cells:=[]
		for i in pieces.size():
			if not Build.problem([pieces[i]],pieces.slice(0,i)).is_empty():solid=false
			if pieces[i].kind=="battery":cells.append(i)
		check(solid,"No hull parts intersect")
		check(Arms.equipped(pieces)==[Tank.WEAPON] and cells.size()==1,"Single powered turret")
		pieces.remove_at(cells.front())
		check(Arms.equipped(pieces).is_empty() and Lab.analyze(pieces).connected==0,"Losing power stops both tracks and gun")

func _stage():
	var snap:=Sim.scenario(0,2,0)
	stage.load_world(snap.map)
	stage.deploy(snap)
	check(stage.pawns.size()==24 and stage.armor_marks!=null and stage._depot==null,"Large deployment uses armor beacons")
	for i in [0,12]:
		var a:Dictionary=stage.pawns[i]
		var dir:=1 if i==0 else -1
		check(is_equal_approx(a.tank.pivot.global_basis.z.normalized().x,float(dir)),"Preview guns face the opposing column")
		check(a.tank._deck.visible and a.tank._deck.mesh==stage.pawns[i+1].tank._deck.mesh,"Share one intact deck per team")
		var tris:=0
		var separate:=true
		for panel in a.tank._panels:
			tris+=panel.mesh.get_faces().size()
			separate=separate and not panel.visible and panel.get_parent().visible
		check(tris>0 and a.tank._deck.mesh.get_faces().size()==tris and separate,"Complete geometry, no double drawing")
		check(a.model.get_child(0).get_node("Shoes").is_visible_in_tree() and a.tank.gun.is_visible_in_tree(),"Running gear and cannon stay independent")
		check(a.tank.gun.mesh==stage.pawns[i+1].tank.gun.mesh,"Each team shares one barrel mesh")
	stage.remove_pawns()
	sim.start(snap)
	stage.apply_sim(sim)
	var a:Dictionary=stage.pawns[0]
	var u:Dictionary=sim.units[0]
	stage.show_guidance(sim,0)
	check(a.reach.visible and is_equal_approx(a.reach_radius*a.reach.scale.x,Sim.REACH),"Only the armor gun has the extended range")
	var old:float=u.aim_yaw
	u.aim_yaw-=.3
	sim.ticks+=1
	stage.apply_sim(sim,false)
	stage.between(sim,.5)
	check(is_equal_approx(atan2(a.tank.pivot.global_basis.z.x,a.tank.pivot.global_basis.z.z),old-.15),"Turret interpolates independently of track heading")
	u.aim_yaw=old

func _fire():
	for j in 90:
		sim.step()
		stage.apply_sim(sim,false)
		if not sim.shots.is_empty():break
	check(not sim.shots.is_empty(),"Live formation fires")
	if sim.shots.is_empty():return
	var first:Dictionary=sim.shots[0]
	var a:Dictionary=stage.pawns[first.source]
	var fx:=stage.weapon_fx
	stage.between(sim,.5)
	var recoil:float=a.tank.gun.position.z
	var pos:Vector3=fx._shots[0].from
	check(pos.is_equal_approx(a.tank.muzzle(a)) and pos.distance_to(a.from)>1.4,"Tracer starts at the long barrel, not the center")
	check(recoil<-.9 and fx._chips.multimesh.visible_instance_count>0 and fx._shots[0].has("tracer"),"A live shot creates flash, trail and recoil")
	stage.between(sim,.5)
	check(is_equal_approx(recoil,a.tank.gun.position.z),"Pause never accumulates recoil")
	for i in 3:
		sim.step()
		stage.apply_sim(sim)
	check(is_zero_approx(a.tank.gun.position.z) and fx._rings.multimesh.visible_instance_count>0,"Barrel returns and impact ring arrives")

func _rebuild():
	var u:Dictionary=sim.units[0]
	var a:Dictionary=stage.pawns[0]
	var before:Vector3=u.pos
	var saved:Array=sim.snap.teams[0].parts.duplicate(true)
	sim.ticks+=1
	sim.shots=[]
	u.repair=40
	u.respawn=true
	u.offline=true
	u.broken.append(a.tank.pivot.get_index())
	u.broken.append(2)
	u.disabled_weapons.append(Tank.WEAPON)
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	check(not a.tank._deck.visible and not a.model.get_child(2).visible and a.model.get_child(3).get_child(0).visible,"Damaged hull shows the surviving panels")
	check(stage.damage_fx._loose.back().node.get_child(0).visible,"The loose deck panel has visible geometry")
	check(a.root.visible and not a.tank.pivot.visible and not a.reach.visible,"Wreck remains briefly with disabled gun")
	check(stage.damage_fx._loose.any(func(piece):return piece.node.has_node("Barrel")),"Detached turret keeps its barrel geometry")
	sim.ticks+=7
	stage.apply_sim(sim)
	stage.between(sim,.5)
	check(not a.root.visible and a not in stage.damage_fx._working,"Rebuilding wreck clears the lane")
	sim.ticks+=33
	u.respawn=false
	u.repair=0
	u.offline=false
	u.broken.clear()
	u.disabled_weapons.clear()
	u.pos=Vector3(3,0,u.pos.z)
	stage.apply_sim(sim,false)
	stage.between(sim,.5)
	check(before.distance_to(u.pos)>1 and a.root.visible and a.from==a.target and a.root.position==u.pos and a.motion.delta==0,"Reinforcements return without crossing the battlefield")
	check(a.tank._deck.visible and a.model.get_child(2).visible and not a.model.get_child(2).get_child(0).visible,"Repair recombines only intact panels")
	check(a.tank.pivot.visible and sim.snap.teams[0].parts==saved,"Repair restores the exact model without editing the blueprint")
	stage.remove_pawns()
	stage.load_world(Sim.create_map(32,true))
	check(stage.armor_marks==null and stage._depot!=null and stage.weapon_fx._shots.is_empty(),"Leaving the arena restores the standard crystal scene")

func _run():
	root.add_child(stage)
	stage.init(self)
	_parts()
	_stage()
	_fire()
	_rebuild()
	stage.free()
	print("Armor tank: %d checks, %d failures"%[checks,failed])
	quit(1 if failed else 0)

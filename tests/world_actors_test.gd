extends SceneTree
## Exercise the animation layer with actual workshop people and no user save.
const Actors=preload("res://shared/rendering/world/world_actors.gd")
const People=preload("res://features/characters/people.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
var checks:=0
var errors:=0

func _initialize():call_deferred("_run")

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(msg)

func _pawn(kind:int,gear:="星光杖")->Dictionary:
	var pivot:=Node3D.new()
	root.add_child(pivot)
	var model:=People.make({"gear":gear}) if kind==1 else Node3D.new()
	var cargo:=Node3D.new()
	pivot.add_child(model)
	pivot.add_child(cargo)
	model.position.y=.147
	var a:={"root":pivot,"model":model,"cargo":cargo,"action":"idle","from":Vector3.ZERO,"target":Vector3.ZERO}
	Actors.setup(a,kind,0)
	return a

func _unit(kind:int)->Dictionary:
	return {"kind":kind,"load":false,"wait":0,"hold":false,"action":"挥手"}

func _move(a:Dictionary,u:Dictionary,terrain:int,length:float,tick:int):
	a.from=a.target
	a.target+=Vector3.BACK*length
	Actors.step(a,u,terrain,tick)
	Actors.sample(a,u,tick*Sim.STEP,1.0)

func _person():
	var a:=_pawn(1)
	var u:=_unit(1)
	var model=a.model
	_move(a,u,3,0,0)
	check(a.action=="idle" and not model.is_processing(),"Stay idle until movement, with no wall clock")
	_move(a,u,3,.22,1)
	check(a.action=="run" and absf(model._legs[0].rotation.x)<.001,"First half stride")
	var gear:Transform3D=model._gear.transform
	_move(a,u,3,.22,2)
	check(model._legs[0].rotation.x<0 and model._legs[1].rotation.x>0,"Left boot forward at first contact")
	check(not gear.is_equal_approx(model._gear.transform),"Handheld gear pivots with gait")
	var boot:Transform3D=model._legs[0].transform
	Actors.step(a,u,3,2)
	Actors.sample(a,u,.15,.5)
	check(not boot.is_equal_approx(model._legs[0].transform),"Intermediate pose between ticks")
	Actors.sample(a,u,.2,1.0)
	check(boot.is_equal_approx(model._legs[0].transform),"Resampling the same frame cannot drift")
	_move(a,u,3,.44,3)
	check(model._legs[0].rotation.x>0 and model._legs[1].rotation.x<0,"Right boot forward at next contact")
	_move(a,u,3,0,4)
	check(a.action=="idle" and is_zero_approx(model._legs[0].rotation.x),"Blocked unit stops running")
	u.load=true
	_move(a,u,3,.22,5)
	var load:Transform3D=a.cargo.transform
	check(a.action=="carry","A moving courier holds both arms forward")
	_move(a,u,3,.22,6)
	check(not load.is_equal_approx(a.cargo.transform),"Cargo swings on the simulation clock")
	u.hold=true
	for action in Actors.ACTIONS:
		u.action=action
		_move(a,u,3,0,7+checks)
		check(a.action==Actors.ACTIONS[action] and model._body.transform.is_finite(),"Program action "+action)
	a.root.free()

func _terrain():
	var u:=_unit(1)
	for k in [2,4,5,Sim.SHALLOW]:
		var a:=_pawn(1,"无")
		_move(a,u,k,.22,1)
		check(a.model._legs[0].position.y>a.model._legs[1].position.y,"Swing leg clears terrain "+str(k))
		if k!=2:check(a.action=="walk","Heavy or wet surface shortens the swing")
		a.root.free()
	var b:=_pawn(1)
	var c:=_pawn(1)
	_move(b,u,3,.2,1)
	_move(b,u,3,.2,2)
	_move(c,u,3,.4,1)
	check(b.model._legs[0].transform.is_equal_approx(c.model._legs[0].transform),"Equal distances give equal leg poses")
	b.root.free()
	c.root.free()

func _others():
	var a:=_pawn(3)
	var u:=_unit(3)
	_move(a,u,1,.22,1)
	var mm:MultiMesh=a.motion.robot
	check(mm.instance_count==11 and a.model.position.y>.147,"Robot lifts body on stepping")
	if DisplayServer.get_name()!="headless":
		check(mm.get_instance_transform(0).origin.y>mm.get_instance_transform(4).origin.y,"Robot lifts one boot at a time")
		var shoe:=mm.get_instance_transform(0)
		Actors.sample(a,u,.1,1.0)
		check(shoe.is_equal_approx(mm.get_instance_transform(0)),"Robot foot resamples exactly")
		Actors.sample(a,u,3.0,.3)
		check(mm.get_instance_transform(8).origin.z>.4,"Robot blinks")
	_move(a,u,1,0,2)
	check(is_equal_approx(a.model.position.y,.147),"Robot settles at a stop")
	a.root.free()
	a=_pawn(4)
	u=_unit(4)
	_move(a,u,3,.22,1)
	var cloud:Transform3D=a.model.transform
	Actors.sample(a,u,.38,.25)
	check(not cloud.is_equal_approx(a.model.transform),"Cloud drifts and puffs")
	Actors.sample(a,u,.1,1)
	check(cloud.is_equal_approx(a.model.transform),"Cloud returns to the same pose")
	a.root.free()
	for kind in [0,2]:
		a=_pawn(kind)
		u=_unit(kind)
		u.load=kind==0
		var before:Transform3D=a.model.transform
		_move(a,u,3,.3,1)
		check(before.is_equal_approx(a.model.transform),"Preserve chassis and tower transform")
		a.root.free()

func _run():
	_person()
	_terrain()
	_others()
	print("World actors: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

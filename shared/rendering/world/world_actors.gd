extends RefCounted
## All clocks belong to the simulation. Step records motion once per tick;
## rendering the same point twice must leave the same pose on screen.
const Person=preload("res://shared/rendering/people_model.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const STEP_LENGTH:=.44
const ACTIONS={"挥手":"wave","跳舞":"dance","搬运":"carry","自定义":"custom",
	"工作":"work","操作":"work","站立":"idle","走路":"walk","奔跑":"run",
	"跳跃":"jump","攀爬":"climb","驾驶":"drive","协作":"build"}
static var _box:BoxMesh

static func setup(a:Dictionary,kind:int,team:int):
	if kind==2:return
	# Use sibling order instead of random numbers, including for same-cell waves.
	var seed_id:int=a.root.get_index() if a.root.get_parent() else team
	a.motion={"phase":0.0,"delta":0.0,"bias":fposmod(seed_id*2.39996,TAU),
		"surface":0.0,"last_surface":0.0,"tick":-1}
	if kind==3:
		a.motion.robot=_robot_parts(a.model,team)
		_robot(a,0.0,0.0,0.0)
	elif kind==1 and a.model.has_method("sample"):
		a.model.sample(0.0)

static func step(a:Dictionary,u:Dictionary,terrain:int,tick:int):
	if u.kind==2:return
	var m:Dictionary=a.motion
	if m.tick==tick:return
	m.tick=tick
	var distance:float=a.from.distance_to(a.target)
	m.phase=fposmod(m.phase+m.delta,TAU)
	m.delta=distance*PI/STEP_LENGTH
	m.last_surface=m.surface
	match terrain%20:
		Sim.SHALLOW:m.surface=1.0
		5:m.surface=.86
		4:m.surface=.68
		2:m.surface=.42
		_:m.surface=0.0
	if u.kind!=1 or not a.model.has_method("act"):return
	var action:="idle"
	if u.get("repair",0)>0:
		action="idle"
	elif u.wait or u.hold:
		action=ACTIONS.get(u.action,"wave")
	elif u.load:
		action="carry"
	elif distance>.0001:
		action="walk" if m.surface>.5 or distance<Sim.STEP*1.65 else "run"
	if action!=a.action:
		a.action=action
		a.model.act(action)

static func sample(a:Dictionary,u:Dictionary,t:float,alpha:float):
	if u.kind==2:return
	var m:Dictionary=a.motion
	var phase:float=m.phase+m.delta*alpha
	var rough:=lerpf(m.last_surface,m.surface,alpha)
	var moving:bool=m.delta>.0001
	var step_lift:=absf(sin(phase)) if moving else 0.0
	if u.load:
		# Clear the tallest workshop hats and the robot's antenna.
		var clearance:=.4 if u.kind==3 else .12
		a.cargo.position.y=clearance+.074*sin(t*3.8+m.bias)+step_lift*(.036+.038*rough)
		a.cargo.rotation=Vector3(.045*sin(t*3.3),t*1.4+m.bias,.056*sin(t*2.9+m.bias))
	match u.kind:
		1:_person(a,t,phase,rough,moving)
		3:_robot(a,t,phase,rough)
		4:
			var wave:float=3.6*t+m.bias
			a.model.position.y=.55+.15*sin(wave)
			a.model.rotation.z=.095*sin(wave*.7)
			a.model.rotation.x=.045*cos(wave)
			var puff:=.043*cos(wave)
			a.model.scale=Vector3(1.0+puff,1.0-2.0*puff,1.0+puff)

static func _person(a:Dictionary,t:float,phase:float,rough:float,moving:bool):
	if not a.model.has_method("sample"):return
	var walking:bool=moving and a.action in ["carry","walk","run"]
	# The workshop's run and walk clips use 11 and 6 radians/second.
	# Align the left boot with the first footprint, then alternate sides.
	var clock:=t
	if walking:clock=fposmod(phase-PI*.5,TAU)/(11.0 if a.action=="run" else 6.0)
	elif a.action=="carry":clock=0.0
	a.model.sample(clock)
	if not a.model is Person:return
	var p:Person=a.model
	var swing:=sin(phase) if walking else 0.0
	if walking:
		# Higher recovery on loose ground. The support foot stays planted.
		for i in 2:
			var lift:=maxf(0.0,swing if i==0 else -swing)
			p._legs[i].position.y+=rough*.19*lift
	if is_instance_valid(p._gear):
		# Counter-rotate the wrist when carrying, so the tool stays upright.
		var wrist:float=-(p._arms[1].rotation.x+p._elbows[1].rotation.x) if a.action=="carry" else 0.0
		p._gear.rotation.x=wrist*.83+.13*swing+.04*sin(t*3+a.motion.bias)
		p._gear.rotation.z=-.32+.07*cos(t*2.3+a.motion.bias)

# A single multi-mesh carries the robot's boots, arms, visor and beacon.
static func _robot_parts(model:Node3D,team:int)->MultiMesh:
	if not _box:
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		_box=BoxMesh.new()
		_box.material=mat
	var pieces:=MultiMesh.new()
	pieces.transform_format=MultiMesh.TRANSFORM_3D
	pieces.mesh=_box
	pieces.use_colors=true
	var colors:=["273650","fff5da",Sim.HUES[team],"e7f5ff","273650","fff5da",Sim.HUES[team],"e7f5ff","223051","273650","ffcc3b"]
	pieces.instance_count=colors.size()
	for i in colors.size():pieces.set_instance_color(i,Color(colors[i]))
	var node:=MultiMeshInstance3D.new()
	node.name="RobotMotion"
	node.multimesh=pieces
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(node)
	return pieces

static func _robot(a:Dictionary,t:float,phase:float,rough:float):
	var m:Dictionary=a.motion
	var parts:MultiMesh=m.robot
	var moving:bool=m.delta>.0001
	var swing:=cos(phase) if moving else 0.0
	var lift:=sin(phase) if moving else 0.0
	a.model.position.y=.147+.035*absf(lift)
	a.model.rotation.z=.045*swing
	for i in 2:
		var side:=float(i*2-1)
		var y:=.149+maxf(0.0,-side*lift)*(.11+.08*rough)
		var z:=side*STEP_LENGTH*.5*swing
		var foot:=Vector3(side*.397,y,z)
		var elbow:=Vector3(side*.601,.81,-.83*z)
		var k:=4*i
		parts.set_instance_transform(k,Transform3D(Basis.from_scale(Vector3(.284,.252,.5)),foot))
		parts.set_instance_transform(k+1,Transform3D(Basis.from_scale(Vector3(.27,.088,.13)),foot+Vector3(0,.047,.21)))
		parts.set_instance_transform(k+2,Transform3D(Basis.from_scale(Vector3(.219,.439,.35)),elbow))
		parts.set_instance_transform(k+3,Transform3D(Basis.from_scale(Vector3(.23,.211,.316)),elbow+Vector3(0,-.249,-.29*z)))
	# The eyelid retracts inside the existing visor. All timing is replayable.
	var blink:=fposmod(t+m.bias+.92,3.9)<.12
	parts.set_instance_transform(8,Transform3D(Basis.from_scale(Vector3(.635,.205,.044)),Vector3(0,1.48,.421 if blink else .31)))
	parts.set_instance_transform(9,Transform3D(Basis.from_scale(Vector3(.057,.23,.057)),Vector3(.24,1.91,0)))
	var beacon:=.156+.038*sin(4*t+m.bias)
	parts.set_instance_transform(10,Transform3D(Basis.from_scale(Vector3.ONE*beacon),Vector3(.24,2.06,0)))

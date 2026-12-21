extends Node3D
## A tabletop test bench. One cell in this diorama is one map tile.
const A=preload("res://shared/rendering/assembly.gd")
const B=preload("res://shared/rendering/bricks.gd")
const FX=preload("res://shared/rendering/weapon_fx.gd")
const ORIGIN=Vector3(-2.44,.042,.48)
const DISTANCES=[3.5,4.5,5.8]
const RINGS=["ff7040","eb435e","3178ed"]
const INK=Color("2f4264")
const MILK=Color("fffff5")
var camera:=Camera3D.new()
var fx:=FX.new()
var targets:Array[Node3D]=[]
var marker:=Node3D.new()
var rig:Node3D
var barrel:Node3D
var direction:=0
var focus:=1
var strikes:=[]
var age:=2.0

func setup():
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	env.environment=e
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("d7f0fc")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("eef5ff")
	e.ambient_light_energy=.73
	add_child(env)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-51,-32,0)
	light.light_energy=.91
	light.shadow_enabled=true
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance=30
	light.shadow_normal_bias=.6
	light.shadow_bias=.026
	add_child(light)
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=6.0
	camera.position=Vector3(7,11,16)
	camera.look_at(Vector3(.12,.59,.42))
	add_child(fx)
	_landscape()
	for i in 3:_target(i)
	var ring:=B.new()
	ring._drum(Vector3.ZERO,.71,.04,Color("ffe900"),Vector3.UP,44,-1,.59)
	ring._drum(Vector3.DOWN*.014,.75,.036,MILK,Vector3.UP,44,-1,.56)
	_add_mesh(marker,ring)
	add_child(marker)

func _add_mesh(parent:Node3D,builder):
	var m:=MeshInstance3D.new()
	m.mesh=builder._finish()
	parent.add_child(m)

func _landscape():
	# Batch the plastic trim and sockets into one static mesh.
	var b:=B.new()
	var grass:=Color("80ca75")
	b._box(Vector3(0,-.27,0),Vector3(27,.43,22),grass)
	b._slab(Vector3.ZERO,Vector3(11,.08,5.85),Color("91cbdc"),.33)
	for i in 12:
		b._box(Vector3(-5.18+i*.92,.047,-.05),Vector3(.53,.01,.066),MILK)
	for s in [-1,1]:
		b._box(Vector3(0,.044,s*2.36),Vector3(11,.012,.08),MILK)
		for j in 17:
			var p:=Vector3((j-8)*.645,.138,s*2.77)
			var c:=Color("fc6136") if j%2 else MILK
			b._slab(p,Vector3(.64,.20,.29),c,.033)
			for dx in [-.15,.15]:
				b._socket(p+Vector3(dx,.097,0),c,.093,.065)
		for j in 4:
			var p:=Vector3(-3.75+2.55*j,0,2.02*s)
			b._slab(p+Vector3.UP*.083,Vector3(.36,.091,.36),INK,.02)
			b._drum(p+Vector3.UP*.294,.15,.36,Color("ff7c20"),Vector3.UP,14,.037)
			b._drum(p+Vector3.UP*.328,.101,.068,MILK,Vector3.UP,14,.077)
	for x in range(-17,18):
		for z in range(-11,12):
			if absf(x*.48)<5.7 and absf(z*.48)<3.07:continue
			b._socket(Vector3(x*.48,-.06,z*.48),grass,.144,.072)
	for i in 7:
		var p:=Vector3(-5.4+i*1.94,0,-3.8-(i%2)*.4)
		_plant(p,.26+.048*(i%3))
		if i%2==0:_plant(p+Vector3(.64,0,.23),.17)
	_plant(Vector3(-5.82,0,1.29),.21)
	_plant(Vector3(5.1,0,3.71),.34)
	for i in 4:
		var p:=Vector3(-4.85+i*3.17,.39,3.64)
		b._drum(p,.41,.79,Color("49b67e"),Vector3.UP,12,.26)
		b._drum(p+Vector3(.37,-.17,-.1),.29,.52,grass,Vector3.UP,12,.22)
		b._socket(p+Vector3.UP*.39,Color("fff164"),.144,.085)
	b._drum(ORIGIN-Vector3.UP*.008,1.98,.026,Color("528da6"),Vector3.UP,56)
	b._drum(ORIGIN+Vector3.UP*.009,1.81,.015,Color("b1dfeb"),Vector3.UP,56)
	b._drum(ORIGIN+Vector3.UP*.019,1.96,.015,MILK,Vector3.UP,56,-1,1.89)
	_add_mesh(self,b)

func _plant(at:Vector3,s:float):
	var plant:=B.make("tree",Color("259962") if s<.29 else Color("0e9271"))
	plant.position=at
	plant.scale=Vector3.ONE*s
	add_child(plant)

func _target(i:int):
	var foot:=Node3D.new()
	var z:float=(1-i)*1.37
	foot.position=ORIGIN+Vector3(sqrt(DISTANCES[i]*DISTANCES[i]-z*z),0,z)
	foot.rotation.y=-.22
	add_child(foot)
	targets.append(foot)
	var c:=Color(RINGS[i])
	var b:=B.new()
	b._drum(Vector3.UP*.09,.52,.18,INK,Vector3.UP,28)
	b._drum(Vector3.UP*.202,.43,.069,c,Vector3.UP,28)
	_add_mesh(foot,b)
	var face:=Node3D.new()
	face.position=Vector3.UP*.208
	foot.add_child(face)
	b=B.new()
	b._slab(Vector3.UP*.32,Vector3(.18,.64,.15),INK,.03)
	for j in 5:
		b._drum(Vector3(0,.82,.041*j),[.577,.543,.442,.323,.184][j],.12,[INK,c,MILK,c,MILK][j],Vector3.BACK,36)
	b._drum(Vector3(0,.82,.233),.088,.054,Color("ffbd19"),Vector3.BACK,16)
	_add_mesh(face,b)

func model(parts:Array,id:int):
	if is_instance_valid(rig):
		remove_child(rig)
		rig.queue_free()
	rig=A.make(parts)
	add_child(rig)
	barrel=rig.get_child(id)
	var span:=A.bounds(parts).size
	rig.scale=Vector3.ONE*(3.15/maxf(maxf(span.x,span.z),span.y*B.UNIT*1.25))
	rig.position=ORIGIN+Vector3.UP*.027
	direction=int(parts[id].r)
	pick(focus)

func pick(i:int):
	focus=i
	var to:Vector3=targets[i].position-ORIGIN
	rig.rotation.y=atan2(to.x,to.z)-direction*PI*.5
	marker.position=targets[i].position+Vector3.UP*.065

func hit_test(at:Vector2)->int:
	var nearest:=-1
	var d:=INF
	for i in 3:
		var p:=camera.unproject_position(_bull(i))
		var distance:=p.distance_to(at)
		if distance<d and distance<get_viewport().size.y*.128:
			nearest=i
			d=distance
	return nearest

func _bull(i:int)->Vector3:
	return targets[i].position+Vector3.UP*1.03

func shoot(kind:String)->int:
	age=0
	strikes=[]
	var goal:=_bull(focus)
	if kind=="shield_emitter":
		fx.fire("bubble_cannon",goal,ORIGIN+Vector3.UP*.88,true)
	else:
		var muzzle:Vector3=barrel.global_transform*Vector3(0,1.36,1.50)
		fx.fire(kind,muzzle,goal)
		for i in 3:
			if i==focus or (kind=="pulse_cannon" and _bull(i).distance_to(goal)<=2):
				strikes.append(i)
	advance(0.0)
	return strikes.size()

func advance(seconds:float):
	age+=seconds
	fx.advance(seconds)
	var t:=maxf(age-FX.FLIGHT,0)
	for i in 3:
		var face:Node3D=targets[i].get_child(1)
		face.rotation.x=-1.28*exp(-t*4)*sin(t*12) if i in strikes else 0.0

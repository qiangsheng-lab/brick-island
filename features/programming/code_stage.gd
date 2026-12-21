extends SubViewportContainer
## Low-poly miniature of the bounded 16x16 rehearsal floor.
const Bricks = preload("res://shared/rendering/bricks.gd")
var vp:SubViewport
var actor:Node3D
var rover:Node3D
var needle:Node3D
var anim:Tween
var cam:Camera3D
var last_action := ""
var path:Array = []
var floor_mesh:MultiMeshInstance3D
var view := 0
var motors := []
var wheel_angle := 0.0
var yaw := 0.0

func setup(host):
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0,228)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(370,270)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(9,26,29)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	resized.connect(_resize)
	_resize()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("D5EEFA")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.54
	env.ambient_light_color = Color("E7F5FF")
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54,-28,0)
	sun.light_energy = 0.48
	sun.shadow_enabled = true
	vp.add_child(sun)
	_cube(Vector3(0,-0.44,0),Vector3(17.6,0.65,17.6),"6387B0")
	_cube(Vector3(0,-0.19,0),Vector3(17.4,0.22,17.4),"FEFEFF")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.947,0.2,0.947)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.material = mat
	mm.mesh = mesh
	mm.instance_count = 17*17
	for i in 289:
		var x := i%17-8
		var z := floori(i/17.0)-8
		var color := Color("C6DAE9") if abs(x)<3 else (Color("73B6F8") if x<0 else Color("FFD374"))
		if (x+z)%2 == 0: color = color.lightened(0.13)
		mm.set_instance_color(i,color)
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,-0.1,z)))
	floor_mesh = MultiMeshInstance3D.new()
	floor_mesh.multimesh = mm
	vp.add_child(floor_mesh)
	for x in [-8,8]:
		for z in [-8,8]:
			_cube(Vector3(x,0.24,z),Vector3(0.85,0.48,0.85),"386FB4")
			_cube(Vector3(x,0.56,z),Vector3(0.56,0.18,0.56),"FEFEFF")
	rover = host.vehicle()
	vp.add_child(rover)
	for part in rover.get_children():
		for piece in part.get_children():
			if piece.name == &"Shoes" or String(piece.name).begins_with("Rotor"):
				motors.append(part)
				break
	var bounds := _bounds(rover,Transform3D.IDENTITY)
	var extent:float = maxf(maxf(bounds.size.x,bounds.size.z),bounds.size.y)
	rover.scale *= 5.4/maxf(extent,2.0)
	actor = host.person()
	vp.add_child(actor)
	actor.scale *= 1.15
	needle = Node3D.new()
	vp.add_child(needle)
	_cube(Vector3(0,0,0.65),Vector3(0.22,0.13,1.35),"FF472A",needle)
	_cube(Vector3.ZERO,Vector3(0.38,0.16,0.38),"173255",needle)
	reset()

func _resize():
	cam.size = maxf(18.8,23*size.y/maxf(size.x,1.0))
	if view==1: cam.size=9.8
	if view==2: cam.size=7.6

func cycle_view()->String:
	view = (view+1)%3
	_resize()
	return ["全景","小车","人物"][view]

func _process(_dt):
	var anchor := Vector3.ZERO
	if view==1: anchor=rover.position+Vector3.UP
	if view==2: anchor=actor.position+Vector3.UP*1.25
	cam.position = anchor+Vector3(9,26,29)

func _spin(wheels:Vector2):
	wheel_angle = wheels.x
	yaw = wheels.y
	for part in motors:
		Bricks.drive(part,wheel_angle+yaw*part.position.x*rover.scale.x)

func _bounds(node:Node3D,t:Transform3D)->AABB:
	var aabb := AABB()
	if node is VisualInstance3D:
		aabb = t*node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			aabb = aabb.merge(_bounds(child,t*child.transform))
	return aabb

func _cube(pos:Vector3, dimensions:Vector3, color:String, parent:Node=null):
	var proxy := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	cube.material = mat
	proxy.mesh = cube
	proxy.position = pos
	(parent if parent else vp).add_child(proxy)

func reset():
	if anim: anim.kill()
	actor.set_process(true)
	rover.position = Vector3.ZERO
	actor.position = Vector3(-4,0,-4)
	rover.rotation.y = 0
	actor.rotation.y = 0
	needle.rotation.y = 0
	needle.position = Vector3(0,0.25,2.9)
	_spin(Vector2.ZERO)
	_action("站立")
	for mark in path:
		floor_mesh.multimesh.set_instance_color(mark[0],mark[1])
	path.clear()

func pause(freeze:bool):
	actor.set_process(not freeze)
	if anim and anim.is_valid():
		if freeze: anim.pause()
		else: anim.play()

func _action(name_str:String):
	if name_str != last_action and actor.has_method("act"):
		actor.act(name_str)
	last_action = name_str

func show_frame(frame:Dictionary, duration:float):
	if anim: anim.kill()
	actor.set_process(true)
	var xy:Vector2 = frame.xy
	var zone:int = (roundi(xy.y)+8)*17+roundi(xy.x)+8
	if frame.op in ["move","move_arg"]:
		var mm := floor_mesh.multimesh
		var color := mm.get_instance_color(zone)
		if color.g > 0.55:
			path.append([zone,color])
			mm.set_instance_color(zone,Color("357CEE"))
	anim = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var pos := Vector3(xy.x,0,xy.y)
	var turn := deg_to_rad(frame.angle)
	var person_pos := Vector3(frame.person_xy.x,0,frame.person_xy.y)
	var spin := Vector2(wheel_angle+rover.position.distance_to(pos)*signf(frame.n)*0.42,turn/TAU)
	anim.tween_method(_spin,Vector2(wheel_angle,yaw),spin,duration)
	anim.tween_property(rover,"position",pos,duration)
	anim.tween_property(rover,"rotation:y",turn,duration)
	anim.tween_property(needle,"position",pos+Vector3(0,0.25,2.9).rotated(Vector3.UP,turn),duration)
	anim.tween_property(needle,"rotation:y",turn+deg_to_rad(frame.servo),duration)
	anim.tween_property(actor,"position",person_pos,duration)
	anim.tween_property(actor,"rotation:y",deg_to_rad(frame.person_angle),duration)
	_action(frame.action)

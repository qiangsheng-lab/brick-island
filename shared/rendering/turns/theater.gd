extends SubViewportContainer
## One camera, one viewport and ten reusable pieces. Keep the fixed-height
## projection in sync with touch targets on wide tablets and 4:3 screens.
const Toy=preload("res://shared/rendering/turns/miniatures.gd")
const Scene=preload("res://shared/rendering/turns/landscape.gd")
var vp:=SubViewport.new()
var stage:=Node3D.new()
var terrain:=MeshInstance3D.new()
var lamps:=DirectionalLight3D.new()
var vehicles:=[]
var halos:=[]
var seats:=[]
var starts:=[]
var change:=1.0
var animation:=-1.0
var phase:Dictionary
var surface:={}
var scale_x:=1.0

func _ready():
	stretch=true
	mouse_filter=MOUSE_FILTER_IGNORE
	vp.own_world_3d=true
	vp.handle_input_locally=false
	vp.gui_disable_input=true
	vp.msaa_3d=Viewport.MSAA_2X
	add_child(vp)
	vp.add_child(stage)
	stage.add_child(terrain)
	var sky:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("80d8e8")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e0eaff")
	env.ambient_light_energy=.61
	sky.environment=env
	stage.add_child(sky)
	stage.add_child(lamps)
	lamps.shadow_enabled=true
	lamps.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	lamps.directional_shadow_max_distance=92
	lamps.shadow_opacity=.39
	lamps.rotation_degrees=Vector3(-49,31,0)
	lamps.light_energy=.77
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=Scene.HEIGHT
	camera.near=.2
	camera.far=100
	stage.add_child(camera)
	camera.position=Vector3(0,sin(Scene.PITCH),cos(Scene.PITCH))*44
	camera.look_at(Vector3.ZERO)
	camera.current=true
	var ring:=Toy.B.new()
	ring._drum(Vector3.ZERO,1.62,.055,Color("fff28b"),Vector3.UP,32,1.62,1.41)
	ring._drum(Vector3.DOWN*.02,1.73,.034,Color("ff941a"),Vector3.UP,32,1.73,1.57)
	var mesh:=ring._finish()
	for team in 2:
		for id in 5:
			var vehicle:=Toy.new(team,id)
			stage.add_child(vehicle.body)
			vehicles.append(vehicle)
			halos.append(Toy.mesh(stage,mesh))
	resized.connect(_resize)
	_resize()

func build(field:Dictionary):
	if surface==field:return
	surface=field
	terrain.mesh=Scene.build(field)
	seats.clear()

func _resize():
	if size.y<1 or not is_inside_tree():return
	scale_x=size.x/size.y*Scene.HEIGHT/Scene.WIDTH
	terrain.scale.x=scale_x
	for i in vehicles.size():
		var length:=minf(1.02,scale_x*.91)
		vehicles[i].body.scale=Vector3.ONE*length
		halos[i].scale=Vector3(length,1,length)
	_pose()

static func lane_y(lane:int)->float:
	return .5+(lane-1)*Scene.STEP*sin(Scene.PITCH)/Scene.HEIGHT

static func row(plans:Array)->Array:
	var places:=[]
	for team in 2:
		var filled:=[0,0,0]
		for lane in plans[team].lanes:
			var count:int=plans[team].lanes.count(lane)
			var depth:float=(filled[lane]-(count-1)*.5)*.54
			var x:float=7.9+depth*6.92
			places.append(Vector3(x*(-1 if team==0 else 1),0,Scene.STEP*(lane-1)+depth))
			filled[lane]+=1
	return places

func focus_point(i:int)->Vector2:
	var at:Vector3=seats[i]
	return Vector2(.5+at.x/Scene.WIDTH,.5+at.z*sin(Scene.PITCH)/Scene.HEIGHT)*size

func display(turn:Dictionary,selected:int,instant:=false):
	phase=turn
	var target:=row(turn.plans)
	if target!=seats or instant:
		starts=target if seats.is_empty() or instant else seats
		seats=target
		change=1.0 if starts==seats else 0.0
	lamps.light_color=[Color("fff6de"),Color("ffe3ad"),Color("adc6ff"),Color("d8e9fd"),Color("fbffff"),Color("e6edf9")][turn.weather]
	for i in 10:halos[i].visible=selected==i
	_pose()

func animate(progress:float):
	animation=progress
	if animation>=0:change=1.0
	_pose()

func _pose():
	if seats.is_empty():return
	var k:=smoothstep(0.0,1.0,change)
	for i in vehicles.size():
		var at:Vector3=starts[i].lerp(seats[i],k)
		var team:=i/5
		var id:=i%5
		var resting:bool=phase.before[team][id]==0 or phase.plans[team].orders[id]==2
		var drive:=0.
		var shake:=0.
		if animation>=0:
			if not resting:
				var attack:bool=phase.plans[team].orders[id]==0
				drive=sin(PI*clampf((animation-.04)/.7,0,1))*(.79 if attack else .31)
			if phase.hp[team][id]<phase.before[team][id] and animation>.38 and animation<.77:
				shake=.13*sin((animation-.38)*46)
		at.x=at.x*scale_x+(1 if team==0 else -1)*(drive+shake)
		at.y=.021
		if starts[i]!=seats[i]:at.y+=sin(k*PI)*1.2
		var car:Toy=vehicles[i]
		car.roll((at.x-car.body.position.x)*(1 if team==0 else -1))
		car.body.position=at
		car.body.rotation.y=(1 if team==0 else -1)*(.82 if resting else 1.17)
		car.body.rotation.z=shake
		halos[i].position=at+Vector3.UP*.025
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func _process(dt:float):
	if change<1.0:
		change=minf(1.0,change+dt*3.3)
		_pose()

extends RefCounted
## The road mesh and suspension use the same height profile. Boxes, round
## objects and hex fittings have one MultiMesh each for the entire course.
const Bricks := preload("res://shared/rendering/bricks.gd")
enum Shape { BOX, CYLINDER, SOCKET }
const END := 144
const SCENES := ["经典坡道","海岸直道","沙丘起伏","雪峰公路","林场木桥","矿谷越野"]
const LANES := ["铺装路面","松软沙地","泥泞路面","碎石路面","雪地路面","木板路面"]
const SURFACES := ["657f98","e6ae5c","985b44","89969c","adc8e6","714533"]
const CHIPS := ["738da1","d4954a","804432","6d828f","8aabcd","8d5839"]
const KERBS := [
	["fafaff","fd5f51"],["ffffff","09a8be"],["fff3bf","bf512f"],
	["ff8347","2e76b9"],["ffe0a1","904829"],["ffbf17","2f3544"]]
const SHOULDERS := [
	["77cd76","82d77d"],["f4be6c","f5c775"],["ea9649","efa855"],
	["91b5da","9dc1dc"],["77c56b","71be66"],["9d8390","8b7a88"]]

# Ramp with eased ends and unit peak slope. Sum ramps on separate intervals,
# keeping the maximum slope bounded by the grade set in the lab.
static func _ramp(z:float, length:float, ease:float) -> float:
	if z<=0: return 0.0
	if z<ease: return z*z/(2.0*ease)
	if z<=length-ease: return z-ease*0.5
	if z<length: return length-ease-(length-z)*(length-z)/(2.0*ease)
	return length-ease

static func _profile(z:float, scene:int) -> float:
	var edge := minf(z,END-z)
	match scene:
		1: # One long incline when the flat sprint is tilted.
			return _ramp(edge-22,50,12)
		2: # Three dunes, highest in the middle.
			return _ramp(edge-12,18,6)-_ramp(edge-30,18,6)+_ramp(edge-48,24,8)
		3: # A landing separates the two ascents to the pass.
			return _ramp(edge-12,22,6)+_ramp(edge-42,22,6)
		4: # The span across the river stays level.
			return _ramp(edge-8,20,6)
		5: # Unequal climbs with an intermediate dip and a long descent.
			return _ramp(z-12,28,8)-_ramp(z-40,18,6)+_ramp(z-58,24,6)-_ramp(z-88,34,8)
		_: # Original course peaks at z = 71.
			return _ramp(71.0-absf(z-71.0)-18.0,42,8)

static func height_at(z:float,grade:int,scene:int=0) -> float:
	return tan(deg_to_rad(grade))*_profile(z,scene)

static func grade_at(z:float,grade:int,scene:int=0) -> float:
	return (height_at(z+4,grade,scene)-height_at(z-4,grade,scene))/8.0

static func create(lane:int, grade:int, scene:int=0) -> Node3D:
	var root := Node3D.new()
	var data := [[],[],[]]
	# Road texture changes must not move the scenery in a comparison run.
	var scenery := RandomNumberGenerator.new()
	var surface := RandomNumberGenerator.new()
	scenery.seed = 357
	surface.seed = 913
	for z in range(-56,200,2):
		var a := height_at(z,grade,scene)
		var b := height_at(z+2,grade,scene)
		var angle := -atan2(b-a,2)
		var center := Vector3(0,(a+b)*0.5,z+1)
		var m := Transform3D(Basis(Vector3.RIGHT,angle),center)
		var depth := sqrt(4.0+(b-a)*(b-a))
		_road(data,m,z,depth,lane,scene,surface)
		for side in [-1,1]:
			if scene==4 and z>=28 and z<116:
				if z in [28,114]:
					# The banks extend down to the water, even on the tallest climb.
					_add(data,m,side*25,-(a+7)*0.5,-2 if z==28 else 2,50,a+6,2,"765140")
				_bridge(data,m,side,z)
			else:
				_shoulder(data,m,side,z,a,depth,scene,scenery)
	for z in [-8,20,70,104,146]:
		for side in [-1,1]:
			var x := 15.0 if scene==4 and z in [70,104] else 18.0
			var m := Transform3D(Basis.IDENTITY,Vector3(x*side,height_at(z,grade,scene),z))
			_add(data,m,0,0.5,0,2.4,1,2.4,"235379")
			_add(data,m,0,4.4,0,0.35,8,0.35,"feffff",Shape.CYLINDER)
			_add(data,m,0,8.7,0,0.66,0.62,0.66,"ffaa26",Shape.CYLINDER)
			if z in [-8,146]:
				for i in 4:
					for j in 3:
						_add(data,m,0,7.8-j,-0.55-i,0.24,1.0,1.0,"fafbff" if (i+j)%2 else "223455")
			else:
				_add(data,m,0,6.9,-1.9,0.24,2.7,3.8,"227bff")
				_add(data,m,0,6.9,-2.5,0.26,1.2,1.2,"faffff")
	_finish(root,data)
	return root

static func _road(data:Array,m:Transform3D,z:int,depth:float,lane:int,scene:int,rnd:RandomNumberGenerator) -> void:
	_add(data,m,0,-1.7,0,32,3.38,depth+0.018,SURFACES[lane])
	var checker := z in [-10,-8,144,146]
	if lane==5:
		# Staggered butt joints and small fasteners in the wooden boards.
		var joint := 5 if z%4==0 else -5
		for i in 2:
			var x := (joint+(-14 if i==0 else 14))*0.5
			var w := 14+(joint if i==0 else -joint)
			_add(data,m,x,0,0,w-0.10,0.036,depth-0.11,["c58045","ae6536","ce9056"][posmod(z+i,3)])
		if not checker:
			for side in [-1,1]:
				_add(data,m,12.5*side,0.02,0,0.31,0.03,0.31,"765544",Shape.CYLINDER)
	for side in [-1,1]:
		_add(data,m,15*side,0.01,0,2,0.35,depth-0.03,KERBS[scene][0 if z%4==0 else 1])
		_add(data,m,13.1*side,0.02,0,0.24,0.04,depth+0.01,"f9f6dc")
		if (z+4)%8==0:
			_add(data,m,11.8*side,0.03,0,0.3,0.035,depth,"ffd13d")
	if checker:
		for x in range(-12,12,2):
			_add(data,m,x+1,0.03,0,2,0.05,depth,"253b50" if (x+z)%4==0 else "fbffff")
	elif z%10==0:
		_add(data,m,0,0.03,0,0.46,0.028,depth,"faac2e" if lane==4 else "fdf4c9")
	elif lane!=5:
		for i in (3 if lane==0 else 9):
			var s := rnd.randf_range(0.18,0.75)
			_add(data,m,rnd.randf_range(-11,11),0.006,rnd.randf_range(-0.7,0.7),s,0.03,s*0.64,CHIPS[lane])

static func _shoulder(data:Array,m:Transform3D,side:int,z:int,a:float,depth:float,scene:int,rnd:RandomNumberGenerator) -> void:
	var ground:String = SHOULDERS[scene][0 if posmod(z+30,12)<6 else 1]
	var shore := scene==1
	var width := 11 if shore else 34
	_add(data,m,(16+width*0.5)*side,-1.85,0,width,3.5,depth+0.02,ground)
	for x in range(18,16+width,3):
		if rnd.randf()<0.58:
			_add(data,m,x*side,-0.07,0,0.81,0.21,0.81,ground,Shape.SOCKET)
	if z%16==0 and z!=144:
		_add(data,m,17.6*side,0.20,0,1.7,0.42,1.7,"ec5b30")
		_add(data,m,17.6*side,0.82,0,1.2,0.90,1.2,"ff722d",Shape.CYLINDER)
		_add(data,m,17.6*side,1.42,0,1.04,0.35,1.04,"ffffff",Shape.CYLINDER)
		_add(data,m,17.6*side,2.02,0,0.87,0.85,0.87,"ff7726",Shape.CYLINDER)
	if shore:
		# Water stays level even if the user raises the coastal road.
		var sea := Transform3D(Basis.IDENTITY,Vector3(side*27,-0.8,z+1))
		_add(data,sea,14*side,-1,0,28,2,2.02,"2fbfe0")
		_add(data,sea,side*1.5,0,0,3,0.13,2.02,"65e1e2")
		_add(data,sea,side*rnd.randf_range(3,22),0,0,rnd.randf_range(1,4),0.22,0.7,"cffbff")
		_add(data,sea,-side,(a-1)/2.0,0,2,a+2,2.02,"dba865")
		if z%16==0: _palm(data,Vector3(side*23,a-0.3,z),side)
		elif posmod(z,32)==24: _sailboat(data,sea,side)
		return
	if z%8==0:
		var at := Vector3(rnd.randf_range(23,29)*side,a-0.5,z)
		var scale := rnd.randf_range(0.65,1.04)
		match scene:
			2:
				if z%16!=0: _cactus(data,at,scale)
			3: _tree(data,at,scale,true)
			4:
				if z%16!=0: _logs(data,at)
				else: _tree(data,at,scale)
			5:
				if z%16!=0: _cart(data,Transform3D(m.basis,at))
				else: _ore(data,at,scale)
			_: _tree(data,at,scale)
		if scene in [2,3,5]:
			_bluff(data,Vector3(side*40,a,z),scene,rnd.randf_range(0.43,0.95))
		if scene==4: _tree(data,Vector3(side*37,a,z),scale+0.22)
	elif z%6==0 and scene in [0,4]:
		var x:float = rnd.randf_range(21,33)*side
		for i in 3:
			var h := rnd.randf_range(0.4,1.3)
			_add(data,m,x+i,h*0.5,0,1,h,1,"368f5e")
			_add(data,m,x+i,h+0.16,0,0.86,0.42,0.86,["fff78c","ffffff","ff8360"][i],Shape.SOCKET)

static func _tree(data:Array,at:Vector3,scale:float,snow:=false) -> void:
	var t := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),at)
	_add(data,t,0,1.5,0,1.5,4.0,1.5,"a16747")
	_add(data,t,0,3.7,0,5.8,2.4,5.8,"188060")
	_add(data,t,0,5.9,0,4.3,2.0,4.3,"22a470")
	_add(data,t,0,7.7,0,2.85,1.6,2.85,"36b776")
	_add(data,t,0,9,0,1.6,1,1.6,"f5fcff" if snow else "6dd666",Shape.SOCKET)
	if snow:
		for i in 3:
			var w := 6.0-i*1.48
			_add(data,t,0,4.75+2*i,0,w,0.72,w,"f6fdff")

static func _palm(data:Array,at:Vector3,side:int) -> void:
	var t := Transform3D(Basis.IDENTITY,at)
	for i in 5:
		_add(data,t,i*side*0.22,0.8+i*1.55,0,1.55,1.58,1.55,"b56532" if i%2==0 else "945435",Shape.CYLINDER)
	for i in 6:
		var branch := t*Transform3D(Basis(Vector3.UP,i*PI/3.0),Vector3(side,7.85,0))
		_add(data,branch,0,0,1.8,2,0.65,4,"0ba86b" if i%2==0 else "57cd49")
		_add(data,branch,0,-0.6,4,1.25,1,1.4,"6cce4c")
	_add(data,t,side,8.5,0,2.6,1,2.6,"a3db39",Shape.SOCKET)

static func _sailboat(data:Array,sea:Transform3D,side:int) -> void:
	var t := sea.translated_local(Vector3(side*9,0,0))
	_add(data,t,0,0.4,0,3.2,1.6,8,"ef4344")
	_add(data,t,0,1.3,0,3.4,0.4,8.4,"fafaff")
	_add(data,t,0,6,0,0.44,10,0.44,"825241",Shape.CYLINDER)
	for i in 4:
		var w := 4.5-i
		_add(data,t,0,2.7+i*2,w*0.5,0.3,2,w,"ffffff" if i%2 else "ffb637")
	_add(data,t,0,10.4,-1.2,0.35,1.4,2.4,"ff3434")

static func _bluff(data:Array,at:Vector3,scene:int,scale:float) -> void:
	var colors := ["dc8846","f6a650","ffc060","ed9146","eab14e"]
	if scene==3: colors = ["63839f","7d9db8","6e96b1","9bb9d9","b8d1e4"]
	if scene==5: colors = ["60576a","746677","95818c","746372","655567"]
	var t := Transform3D(Basis.IDENTITY,at)
	for i in 5:
		var width := 18.0-i*3.2
		var h := 4.5*scale
		_add(data,t,0,(i-0.5)*h,0,width,h,12.0-i*1.65,colors[i])
	_add(data,t,0,4.0*4.5*scale+0.3,0,2.7,0.6,2.7,colors.back(),Shape.SOCKET)

static func _cactus(data:Array,at:Vector3,scale:float) -> void:
	var t := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),at)
	_add(data,t,0,4,0,2.2,8,2.2,"319866")
	_add(data,t,0,8,0,1.4,1,1.4,"ff5d77",Shape.SOCKET)
	for side in [-1,1]:
		_add(data,t,0,4+side,side*1.8,1.6,1.5,2.8,"35964c")
		_add(data,t,0,6+side,side*2.5,1.6,2.5,1.5,"54bb58")
		_add(data,t,0,7.4+side,side*2.5,1,0.5,1,"77d75d",Shape.SOCKET)

static func _logs(data:Array,at:Vector3) -> void:
	var t := Transform3D(Basis(Vector3.RIGHT,PI*0.5),at)
	for row in 3:
		for j in 3-row:
			var x := (j-1)*2.2+row*1.1
			var z := -1.15-row*1.9
			_add(data,t,x,0,z,2.2,7,2.2,"864725",Shape.CYLINDER)
			for side in [-1,1]:
				_add(data,t,x,side*3.51,z,1.63,0.1,1.63,"ffca7b",Shape.CYLINDER)

static func _bridge(data:Array,m:Transform3D,side:int,z:int) -> void:
	# Flat water, vertical timber bents and a continuous low railing.
	var sea := Transform3D(Basis.IDENTITY,Vector3(0,-6,z+1))
	_add(data,sea,side*26,-1,0,52,2,2.02,"32c0e4")
	_add(data,sea,side*(19+posmod(z*7,23)),0,0,3.5,0.16,0.8,"9cf4ff")
	_add(data,m,side*15.2,1.9,0,1,0.7,2.02,"d1924f")
	if z%4==0: _add(data,m,side*15.2,0.9,0,0.8,1.8,0.8,"a65830")
	if z%12==0:
		var length := m.origin.y+6
		_add(data,m,side*14,-length*0.5,0,3.4,length,3.4,"784633")
		_add(data,m,side*14,-3.6,0,4.3,1.2,4.3,"995f36")
		_add(data,m,side*14,-length+0.4,0,4.9,1.6,4.9,"596884")

static func _ore(data:Array,at:Vector3,scale:float) -> void:
	for i in 3:
		var t := Transform3D(Basis(Vector3.RIGHT,(i-1)*0.32),at+Vector3(0,0,(i-1)*2))
		var h := (7.5 if i==1 else 5.0)*scale
		_add(data,t,0,h*0.5,0,2,h,2,"34c5c6" if i==1 else "16a5b5")
		_add(data,t,0,h+0.5,0,1.3,1.1,1.3,"96fff4")

static func _cart(data:Array,t:Transform3D) -> void:
	_add(data,t,0,3.1,0,4.3,3.6,6.7,"3b4c68")
	_add(data,t,0,4.7,0,4.7,0.5,7,"8395a5")
	for side in [-1,1]:
		var axle := Transform3D(Basis(Vector3.BACK,PI/2),Vector3(0,1.3,side*2))
		_add(data,t*axle,0,0,0,2.5,4.4,2.5,"233752",Shape.CYLINDER)
		_add(data,t,0,5.5,side*1.4,3.1,1.5,2.5,"feb31b")
		_add(data,t,0,6.5,side*1.4,1.8,1.1,1.6,"ffda37")

static func freight(kg:int) -> Node3D:
	var root := Node3D.new()
	if kg<=0: return root
	var data := [[],[],[]]
	_add(data,Transform3D.IDENTITY,0,0.02,0,5.0,0.28,5.0,"253a56")
	for i in int(kg/5.0):
		var x := -1.22 if i%2==0 else 1.22
		var z := -1.22 if i%4<=1 else 1.22
		var m := Transform3D(Basis.IDENTITY, Vector3(x,0.98+floorf(i/4.0)*2.15,z))
		_add(data,m,0,0,0,2.35,2.0,2.35,"e97527")
		_add(data,m,0,0.85,0,2.39,0.30,2.39,"ffad36")
		_add(data,m,0,0,0,2.41,2.08,0.4,"e0e8f1")
		_add(data,m,0,0,0,0.4,2.09,2.41,"e0e8f1")
	_finish(root,data)
	return root

static func _add(data:Array, m:Transform3D, x:float,y:float,z:float, w:float,h:float,d:float, tint:String, shape:Shape=Shape.BOX) -> void:
	data[shape].append([m*Transform3D(Basis.IDENTITY.scaled(Vector3(w,h,d)),Vector3(x,y,z)),Color(tint)])

static func _finish(root:Node3D,data:Array) -> void:
	var plastic := StandardMaterial3D.new()
	plastic.vertex_color_use_as_albedo = true
	plastic.vertex_color_is_srgb = true
	plastic.roughness = 0.8
	for n in data.size():
		var pieces:Array = data[n]
		if pieces.is_empty(): continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		if n==Shape.BOX: batch.mesh = BoxMesh.new()
		elif n==Shape.SOCKET: batch.mesh = Bricks.socket_mesh()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.50
			cylinder.bottom_radius = 0.50
			cylinder.height = 1.0
			cylinder.radial_segments = 10
			cylinder.rings = 0
			batch.mesh = cylinder
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i,pieces[i][0])
			batch.set_instance_color(i,pieces[i][1])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = batch
		inst.material_override = plastic
		root.add_child(inst)

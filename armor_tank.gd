extends RefCounted
## A pair of independent traction motors flanks the central battery. Indices
## remain the same for both teams so repair and replay use the original parts.
const B=preload("res://bricks.gd")
const FRAME:="253443"
const STEEL:="53697a"
const IVORY:="ecfff9"
const GOLD:="ffc02b"
const PAINT:=["147de2","ec4934"]
const SHADOW:=["1c4b93","a32936"]
const WEAPON:="pulse_cannon"

static func parts(team:int)->Array:
	var p:=[]
	var ink:String=PAINT[team]
	var dark:String=SHADOW[team]
	for x in [-6,4]:B._add(p,"track",x,-7,0,STEEL)
	B._add(p,"plate_8x12",-4,-6,2,FRAME)
	for x in [-4,2]:B._add(p,"motor",x,-4,3,dark)
	B._add(p,"battery",-2,-4,3,ink)
	B._add(p,"controller",-2,-6,3,FRAME,2)
	B._add(p,"brick_6x8",-4,0,3,dark,1)
	B._add(p,"plate_8x12",-4,-6,8,FRAME)
	B._add(p,"plate_8x12",-4,-6,9,dark)
	B._add(p,"plate_12x12",-6,-6,10,dark)
	# Sloped glacis, twin headlamps and a pair of rear cooling louvres.
	B._add(p,"plate_1x8",-4,6,5,FRAME,1)
	for x in [-4,3]:B._add(p,"light",x,6,6,"fcffb5")
	B._add(p,"rail_1x6",-3,6,6,STEEL,1)
	for x in [-6,2]:B._add(p,"slope_3x4",x,3,11,ink,1 if x>0 else 3)
	for x in [-2,0]:B._add(p,"stripe",x,3,11,ink)
	for x in [-6,4]:
		B._add(p,"rail_2x6",x,-3,11,FRAME)
		B._add(p,"slope_2x3",x,-6,11,dark,2)
	for x in [-4,0]:B._add(p,"rail_3x4",x,-6,11,STEEL,1)
	B._add(p,"dish_6",-3,-3,11,STEEL)
	B._add(p,WEAPON,-1,-2,12,ink)
	return p

const REACH:=8.5
const TIP:=Vector3(0,1.73,10.65)
const DESTRUCTION_TIME:=.60
# Meshes and materials are shared by every tank of the same paint. Only
# the turret pivot and the recoiling barrel need independent transforms.
static var _shells:={}
static var _guns:={}
static var _hull:={}
var pivot:Node3D
var gun:MeshInstance3D
var team:int
var previous:=0.0
var aim:=0.0
var fired:=-10.0
var lost:=-10.0
var dead:=false
var shots:=0
var _tick:=-1

static func _cupola(side:int)->ArrayMesh:
	var b:=B.new()
	var color:=Color(PAINT[side])
	var dark:=Color(SHADOW[side])
	var frame:=Color(FRAME)
	# Cut corners at the shoulders and sweep the cheeks back toward the roof.
	b._drum(Vector3.UP*.29,2.86,.56,frame,Vector3.UP,16)
	var skirt:=b._ring(Vector3.UP*.46,7.9,6.3,1.23)
	var waist:=b._ring(Vector3.UP*.86,8.42,6.7,1.29)
	var band:=b._ring(Vector3.UP*1.17,8.42,6.7,1.29)
	var roof:=b._ring(Vector3(0,2.52,-.35),6.53,5.22,.88)
	var rim:=b._ring(Vector3(0,2.63,-.35),6.31,5.05,.82)
	b._lid(skirt,dark,false)
	b._sides(skirt,waist,dark)
	b._sides(waist,band,Color(IVORY))
	b._sides(band,roof,color)
	b._sides(roof,rim,color.lightened(.28))
	b._lid(rim,color)
	# Mantlet, two sight ports, recessed hatch, command stripe and grille.
	b._slab(Vector3(0,1.63,2.83),Vector3(2.85,1.86,1.48),frame,.32)
	b._drum(Vector3(0,TIP.y,3.54),.97,.54,dark,Vector3.BACK,10,.79)
	for x in [-1,1]:
		b._slab(Vector3(2.16*x,1.63,2.79),Vector3(.93,.59,.67),frame,.1)
		b._box(Vector3(2.16*x,1.7,3.15),Vector3(.64,.24,.07),Color("8bffff"))
		for i in 3:b._socket(Vector3(2.58*x,2.63,-1.7+i*.92),color)
	b._drum(Vector3(-1.04,2.71,-.89),1.23,.2,frame,Vector3.UP,12)
	b._drum(Vector3(-1.04,2.88,-.89),1.11,.21,dark,Vector3.UP,12)
	b._socket(Vector3(-1.04,2.98,-.89),Color(IVORY),.53,.18)
	for i in 4:
		b._box(Vector3(1.34,2.71,-2.06+i*.45),Vector3(1.35,.17,.25),frame)
	for sign_ in [-1,1]:
		b._box(Vector3(.7*sign_,2.7,1.01),Vector3(1.74,.17,.46),Color(IVORY),Basis(Vector3.UP,sign_*.45))
	b._slab(Vector3(0,2.67,-2.59),Vector3(2.3,.49,.53),dark)
	b._box(Vector3(0,2.7,-2.88),Vector3(1.8,.24,.16),Color(GOLD))
	return b._finish()

static func _barrel(side:int)->ArrayMesh:
	var b:=B.new()
	var color:=Color(PAINT[side])
	var axis:=Vector3.BACK
	for band in [[4.5,.69,2.1,STEEL],[5.43,.73,.39,PAINT[side]],[7.45,.5,3.8,FRAME],
			[6.02,.54,.26,IVORY],[8.6,.56,.31,GOLD],[9.8,.77,1.45,STEEL]]:
		b._drum(Vector3(0,TIP.y,band[0]),band[1],band[2],Color(band[3]),axis,10)
	b._drum(TIP-axis*.14,.79,.28,color,axis,10,.76,.44)
	b._drum(TIP-axis*.115,.42,.04,Color(FRAME),axis,10)
	b._drum(TIP-axis*.08,.27,.05,Color(GOLD),axis,10)
	return b._finish()

# A full arena has 1,920 moving links and 240 rollers. Keep the tread pitch,
# rolling radii and moving marks, with simpler hinge and hub silhouettes.
static func _drive_meshes():
	var shoe:=B.new()
	shoe._box(Vector3.ZERO,Vector3(1.91,.26,.675),B.RUBBER)
	shoe._box(Vector3.UP*.168,Vector3(1.96,.11,.23),B.IRON)
	_hull.shoe=shoe._finish()
	for role in ["idler","roller"]:
		var r:=1.40 if role=="idler" else 1.126
		var drum:=B.new()
		drum._drum(Vector3.ZERO,r,1.64,B.INK,Vector3.RIGHT,12)
		drum._drum(Vector3.ZERO,r*.72,1.77,Color(STEEL),Vector3.RIGHT,12)
		drum._drum(Vector3.ZERO,r*.31,1.84,B.INK,Vector3.RIGHT,8)
		drum._drum(Vector3.ZERO,r*.16,1.9,B.ALLOY,Vector3.RIGHT,6)
		for i in 6:
			var spoke:=Basis(Vector3.RIGHT,(i+.5)*TAU/6)
			for sign_ in [-1,1]:
				var outward:Vector3=Vector3.RIGHT*sign_
				var mid:=outward*.89+spoke.y*r*.51
				var y:=spoke.y*r*.105
				var z:=spoke.z*r*.14
				drum._face(mid-y-z,mid+y-z,mid+y+z,mid-y+z,B.INK,outward)
		_hull[role]=drum._finish()

static func _simplify(node:Node3D,part:Dictionary):
	if part.kind=="track":
		if not _hull.has("shoe"):_drive_meshes()
		node.get_node("Shoes").multimesh.mesh=_hull.shoe
		for roller in node.get_children():
			if String(roller.name).begins_with("Rotor"):
				roller.mesh=_hull.idler if is_equal_approx(roller.position.y,1.8) else _hull.roller
	elif part.kind in ["plate_8x12","plate_12x12","brick_6x8","dish_6","motor","battery","controller"]:
		# Omit the hundreds of sockets concealed between the deck layers.
		var key:String=part.kind+part.c
		if not _hull.has(key):
			var b:=B.new()
			var def:Dictionary=B.catalog()[part.kind]
			var h:float=def.h*B.UNIT
			if part.kind=="dish_6":
				b._drum(Vector3.UP*h*.5,2.97,h,Color(part.c),Vector3.UP,16)
			else:
				b._slab(Vector3.UP*h*.5,Vector3(def.w-.04,h-.015,def.d-.04),Color(part.c))
			_hull[key]=b._finish()
		node.get_child(0).mesh=_hull[key]

func _init(model:Node3D,blueprint:Array,side:int):
	team=side
	for i in blueprint.size():
		var part:Dictionary=blueprint[i]
		var node:Node3D=model.get_child(i)
		if part.kind==WEAPON:pivot=node
		else:_simplify(node,part)
	if not pivot:return
	if not _shells.has(side):
		_shells[side]=_cupola(side)
		_guns[side]=_barrel(side)
	pivot.get_child(0).mesh=_shells[side]
	gun=MeshInstance3D.new()
	gun.name="Barrel"
	gun.mesh=_guns[side]
	pivot.add_child(gun)

func step(u:Dictionary,tick:int,dt:float):
	if _tick==tick:return
	var rebuilding:bool=u.get("respawn",false)
	if rebuilding and not dead:lost=(tick-1)*dt
	var fresh:bool=_tick<0 or (dead and not rebuilding)
	var heading:float=u.get("aim_yaw",u.yaw)
	previous=heading if fresh else aim
	aim=heading
	if not fresh and u.shots>shots:fired=(tick-1)*dt
	shots=u.shots
	_tick=tick
	dead=rebuilding

func sample(a:Dictionary,alpha:float,clock:float):
	if not pivot:return
	a.root.visible=not dead or clock-lost<DESTRUCTION_TIME
	pivot.rotation.y=lerp_angle(previous,aim,alpha)-a.model.rotation.y
	var t:=clock-fired
	# Rapid recoil against the breech, slower damped return to battery.
	gun.position.z=-1.21*smoothstep(0,.052,t)*(1-smoothstep(.052,.37,t))

func muzzle(a:Dictionary)->Vector3:
	# Muzzle at firing time, independent of the render frame and playback rate.
	var axis:=Basis(Vector3.UP,a.angle)
	return a.from+a.model.position+(axis*pivot.position+Basis(Vector3.UP,aim)*TIP)*a.model.scale.x

extends RefCounted
## Procedural grid-scale pieces. All dimensions are grid cells, height in plates.
## Mesh vertices are local to the bottom centre. Every size/color is shared by
## all copies, with a bounded LRU cache to make editor redraws inexpensive.

const Parts = preload("res://core/building/part_catalog.gd")
const Models = preload("res://core/building/model_presets.gd")
const UNIT := Parts.UNIT
const INK := Color("202b3a")
const RUBBER := Color("273342")
const IRON := Color("455567")
const ALLOY := Color("94b0c5")
const WHITE := Color("f4faff")
const BLUE := Color("1573e4")
const SUN := Color("ffc127")
const CORAL := Color("ff5038")
const GLASS := Color("18ccef")
static var _meshes: Dictionary = {}
static var _cached_vertices := 0
const MAX_CACHED_VERTICES := 350000
static var _plastic: StandardMaterial3D

# Preserve the workshop API while simulations use the data modules directly.
static func catalog() -> Dictionary:
	return Parts.catalog()

static func _add(parts: Array,kind: String,x: int,z: int,y: int,c: String,r := 0) -> void:
	Models.add(parts,kind,x,z,y,c,r)

static func starter() -> Array:
	return Models.starter()

static func presets() -> Dictionary:
	return Models.presets()

# Compact single-surface geometry builder. No textures, per-socket nodes or
# collision bodies. Explicit vertex normals keep the small plastic edges crisp.
var _pos := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _idx := PackedInt32Array()

func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3, tone: Color, out: Vector3) -> void:
	var k := _pos.size()
	var n := (b-a).cross(c-a).normalized()
	_pos.append_array(PackedVector3Array([a,b,c,d]))
	if n.dot(out) < 0.0:
		n = -n
		_idx.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))
	else:
		_idx.append_array(PackedInt32Array([k,k+2,k+1,k,k+3,k+2]))
	for i in 4:
		_normals.append(n)
		_colors.append(tone)

func _box(p: Vector3,dim: Vector3,tone: Color,basis := Basis.IDENTITY) -> void:
	for i in 3:
		var u := basis[(i+1)%3] * dim[(i+1)%3]*.5
		var v := basis[(i+2)%3] * dim[(i+2)%3]*.5
		for sign_ in [-1.0,1.0]:
			var n: Vector3 = basis[i]*sign_
			var q := p+n*dim[i]*.5
			_face(q-u-v,q+u-v,q+u+v,q-u+v,tone,n)

func _ring(p: Vector3,x: float,z: float,r: float) -> PackedVector3Array:
	x *= .5
	z *= .5
	var a := PackedVector3Array()
	for pair in [[-x+r,-z],[x-r,-z],[x,-z+r],[x,z-r],[x-r,z],[-x+r,z],[-x,z-r],[-x,-z+r]]:
		a.append(p+Vector3(pair[0],0,pair[1]))
	return a

func _sides(a: PackedVector3Array, b: PackedVector3Array, tone: Color) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		var edge := a[j]-a[i]
		_face(a[i],a[j],b[j],b[i],tone,Vector3.UP.cross(edge))

func _lid(a: PackedVector3Array,tone: Color,upwards := true) -> void:
	var n := Vector3.UP if upwards else Vector3.DOWN
	for i in range(1,a.size()-1,2):
		_face(a[0],a[i],a[i+1],a[mini(a.size()-1,i+2)],tone,n)

func _slab(p: Vector3,dim: Vector3,tone: Color,r := .065) -> void:
	var edge := minf(.035,r*.48)
	var half := Vector3.UP * dim.y*.5
	var base := _ring(p-half,dim.x-edge*2,dim.z-edge*2,r)
	var low := _ring(p-half+Vector3.UP*edge,dim.x,dim.z,r)
	var high := _ring(p+half-Vector3.UP*edge,dim.x,dim.z,r)
	var top := _ring(p+half,dim.x-edge*2,dim.z-edge*2,r)
	_lid(base,tone,false)
	_sides(base,low,tone)
	_sides(low,high,tone)
	_sides(high,top,tone)
	_lid(top,tone)

func _drum(p: Vector3,r: float,h: float,tone: Color,axis := Vector3.UP,sides := 16,top_r := -1.0,hole := 0.0) -> void:
	var u := Vector3.BACK if absf(axis.z) < .5 else Vector3.RIGHT
	var v := axis.cross(u)
	var q := p-axis*h*.5
	var s := p+axis*h*.5
	if top_r < 0.0:
		top_r = r
	var a := u
	for i in range(1,sides+1):
		var t := TAU*i/sides
		var b := u*cos(t)+v*sin(t)
		_face(q+a*r,q+b*r,s+b*top_r,s+a*top_r,tone,a+b)
		_face(s+a*hole,s+a*top_r,s+b*top_r,s+b*hole,tone,axis)
		_face(q+a*hole,q+a*r,q+b*r,q+b*hole,tone,-axis)
		if hole:
			_face(q+a*hole,q+b*hole,s+b*hole,s+a*hole,tone.darkened(.2),-(a+b))
		a = b

# The six flat sides frame a recessed well. Each corner uses eight vertices:
# split the upright faces at the corners and the rim at its inner edge. This
# stays within the 48 vertices of the previous round post, in the same mesh.
const HEX := [Vector3(1,0,0),Vector3(.5,0,.8660254),Vector3(-.5,0,.8660254),
	Vector3(-1,0,0),Vector3(-.5,0,-.8660254),Vector3(.5,0,-.8660254)]
const SOCKET_RADIUS := .352

func _socket(p:Vector3,tone:Color,r:float=SOCKET_RADIUS,rise:=.212) -> void:
	var k := _pos.size()
	var shoulder := p+UP*rise*.74
	var lip := p+UP*rise
	var floor_ := p+UP*rise*.35
	var shade := tone.darkened(.22)
	var rim := tone.lightened(.22)
	var well := tone.darkened(.55)
	var inner_rim := tone.lightened(.09)
	for i in 6:
		var a:Vector3 = HEX[i]
		var b:Vector3 = HEX[(i+1)%6]
		var n := (a+b).normalized()
		var inner := lip+a*r*.52
		_pos.append_array(PackedVector3Array([p+a*r,p+b*r,shoulder+a*r,shoulder+b*r,
			lip+a*r*.87,inner,inner,floor_+a*r*.44]))
		_normals.append_array(PackedVector3Array([n,n,n,n,UP,UP,-a,UP]))
		_colors.append_array(PackedColorArray([shade,shade,tone,tone,rim,inner_rim,shade,well]))
		var j := k+i*8
		var t := k+((i+1)%6)*8
		_idx.append_array(PackedInt32Array([j,j+1,j+3,j,j+3,j+2,
			j+2,j+3,t+4,j+2,t+4,j+4, j+4,t+4,t+5,j+4,t+5,j+5,
			j+6,t+6,t+7,j+6,t+7,j+7]))
		if i>0 and i<5:
			_idx.append_array(PackedInt32Array([k+7,j+7,t+7]))

# Centered unit fitting for scenery batches. Color is supplied per instance.
static func socket_mesh() -> ArrayMesh:
	var builder = new()
	builder._socket(Vector3.DOWN*.5,Color.WHITE,.5,1.0)
	return builder._finish()

# A narrow foot and a recessed seam make the outline legible from the side,
# even when two bricks of the same paint are stacked on top of one another.
func _shell(p:Vector3,span:Vector3,tone:Color) -> void:
	var base := p-UP*span.y*.5
	var top := p+UP*span.y*.5
	var waist := base+UP*minf(.19,span.y*.30)
	var cut := .155
	var a := _ring(base,span.x-.145,span.z-.145,cut-.04)
	var b := _ring(waist,span.x-.145,span.z-.145,cut-.04)
	var c := _ring(waist+UP*.048,span.x,span.z,cut)
	var d := _ring(top-UP*.058,span.x,span.z,cut)
	var e := _ring(top,span.x-.11,span.z-.11,cut-.03)
	_lid(a,tone.darkened(.18),false)
	_sides(a,b,tone.darkened(.28))
	_sides(b,c,tone.darkened(.12))
	_sides(c,d,tone)
	_sides(d,e,tone.lightened(.16))
	_lid(e,tone)

static func round_socket(diameter:float,offset:Vector2) -> bool:
	return Parts.round_socket(diameter,offset)

func _sockets(w: int,d: int,height: float,tone: Color,x := 0.0,z := 0.0,circular := false) -> void:
	for i in w:
		for j in d:
			var offset := Vector3(i-w*.5+.5,0,j-d*.5+.5)
			if circular and not round_socket(w,Vector2(offset.x,offset.z)):
				continue
			var at := Vector3(x,height,z)+offset
			_socket(at-UP*.012,tone)

func _finish() -> ArrayMesh:
	if not _plastic:
		_plastic = StandardMaterial3D.new()
		_plastic.vertex_color_use_as_albedo = true
		_plastic.albedo_color = Color(.70,.70,.70)
		_plastic.vertex_color_is_srgb = true
		_plastic.roughness = .42
		_plastic.metallic_specular = .36
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _pos
	a[Mesh.ARRAY_NORMAL] = _normals
	a[Mesh.ARRAY_COLOR] = _colors
	a[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,_plastic)
	return mesh

const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const FRONT := Vector3.BACK
const TREAD_RADIUS := 1.54
const TREAD_SPAN := 10.4
const TREAD_LENGTH := TREAD_SPAN * 2 + TAU * TREAD_RADIUS
const LINKS := 40

func _link(tone: Color) -> void:
	_box(Vector3.ZERO,Vector3(1.90,.26,.675),tone)
	_box(UP*.168,Vector3(1.94,.10,.232),tone.lightened(.085))
	_box(UP*.06,Vector3(.46,.22,.75),tone)
	for sign_ in [-1,1]:
		_box(Vector3(sign_*.84,-.014,0),Vector3(.21,.25,.58),tone.lightened(.06))
		_drum(Vector3(sign_*.965,-.028,0),.070,.045,ALLOY,RIGHT,6)

func _tyre(ri: float,w: float,tone: Color,offroad: bool) -> void:
	var rubber := RUBBER if offroad else INK
	_drum(Vector3.ZERO,ri*(.9 if offroad else 1.0),w*.84,rubber,RIGHT,24)
	if offroad:
		for i in 24:
			var b := Basis(RIGHT,TAU*i/24.0)
			_box(b.y*.932*ri,Vector3(w*.86,.12*ri,.19*ri),rubber,b)
	_drum(Vector3.ZERO,ri*.80,w*.90,IRON,RIGHT,20)
	_drum(Vector3.ZERO,ri*.69,w*.92,tone,RIGHT,20)
	for sign_ in [-1,1]:
		var outer: Vector3 = RIGHT*w*sign_
		var p := outer*.465
		for i in 6:
			var b := Basis(RIGHT,TAU*i/6.0)
			_drum(p+b.y*ri*.487,ri*.111,w*.02,INK,RIGHT,8)
		_drum(outer*.47,ri*.30,w*.04,INK,RIGHT,12)
		_drum(outer*.49,ri*.205,w*.02,ALLOY,RIGHT,6)

func _hollow_beam(d: int,tone: Color) -> void:
	var edge := .477
	for index in d:
		var p := FRONT*(index-(d-1)*.5)+UP*.54
		var a := UP
		var u := a*edge
		for i in range(1,17):
			var t := TAU*i/16.0
			var b := UP*cos(t)+FRONT*sin(t)
			var v := b*(edge/maxf(absf(b.y),absf(b.z)))
			if index > 0 and v.z < -.47:
				v.z = -.5
			if index < d-1 and v.z > .47:
				v.z = .5
			var r := RIGHT*.48
			_face(p-r+u,p+r+u,p+r+v,p-r+v,tone,u+v)
			_face(p-r+a*.27,p+r+a*.27,p+r+b*.27,p-r+b*.27,tone.darkened(.18),-a-b)
			for sign_ in [-1,1]:
				var s: Vector3 = p+r*sign_
				_face(s+a*.27,s+u,s+v,s+b*.27,tone,r*sign_)
			a = b
			u = v

func _gear(teeth: int,tone: Color) -> void:
	var outer := teeth*.125-.048
	var inner := outer-.22
	_drum(Vector3.ZERO,inner,.61,tone,RIGHT,teeth*2,-1,.22)
	for i in teeth:
		var b := Basis(RIGHT,TAU*i/teeth)
		_box(b.y*(outer-.15),Vector3(.59,.28,.32),tone,b)
	_drum(Vector3.ZERO,.37,.912,tone.lightened(.12),RIGHT,16,-1,.22)
	if teeth > 8:
		_drum(Vector3.ZERO,inner*.81,.648,tone.darkened(.18),RIGHT,teeth,-1,.358)
		for i in 6:
			var b := Basis(RIGHT,TAU*i/6.0)
			_box(b.y*inner*.57,Vector3(.69,inner*.66,.13),tone,b)

# Rover display and visor. Contrasting angled panes and molded overhang.
func _canopy(tone: Color) -> void:
	var h := 7*UNIT
	_slab(UP*.165,Vector3(5.97,.33,5.97),INK,.22)
	var low := _ring(UP*.315,5.84,5.76,.6)
	var top := _ring(UP*(h-.16)-FRONT*.925,5.64,3.91,.53)
	_sides(low,top,tone.darkened(.13))
	for i in top.size():
		var a := low[i]
		var b := low[(i+1)%8]
		var c := top[(i+1)%8]
		var d := top[i]
		var n := UP.cross(b-a).normalized()
		var highlight := tone.lerp(WHITE,.68)
		if i%2:
			_face(a+n*.02,b+n*.02,c+n*.02,d+n*.02,INK,n)
		else:
			var q := a+n*.02
			var v := b+n*.02
			var r := c+n*.02
			var s := d+n*.02
			_face(q,v,r,s,tone,n)
			_face(q+n*.02,v+n*.02,v.lerp(r,.39)+n*.02,q.lerp(s,.39)+n*.02,tone.darkened(.18),n)
			_face(q.lerp(v,.12)+n*.05,q.lerp(v,.23)+n*.05,s.lerp(r,.43)+n*.05,s.lerp(r,.32)+n*.05,highlight,n)
			_face(q.lerp(v,.26)+n*.05,q.lerp(v,.29)+n*.05,s.lerp(r,.49)+n*.05,s.lerp(r,.46)+n*.05,highlight,n)
			if i != 4:
				_face(q.lerp(v,.62)+n*.06,q.lerp(v,.697)+n*.06,s.lerp(r,.697)+n*.06,s.lerp(r,.62)+n*.06,INK,n)
	_slab(UP*(h-.11)-FRONT,Vector3(5.94,.20,3.96),INK,.24)
	_sockets(6,4,h,INK,0,-1)

func _power(kind: String,span: Vector3,tone: Color) -> void:
	var h := span.y
	_slab(UP*.228,Vector3(span.x,.45,span.z),INK)
	_slab(UP*(h*.5+.06),Vector3(span.x-.092,h-.55,span.z-.092),tone,.12)
	_slab(UP*(h-.114),Vector3(span.x,.218,span.z),IRON)
	if kind == "motor" or kind == "servo":
		_drum(UP*(h*.5),.66,span.x+.018,IRON,RIGHT)
		_drum(UP*(h*.5),.46,span.x+.024,ALLOY,RIGHT,16,-1,.22)
		_drum(UP*(h*.5),.22,span.x+.014,INK,RIGHT)
		if kind == "motor":
			for z in [-1.4,-.98,.98,1.4]:
				_box(Vector3(0,h*.53,z),Vector3(span.x,.78,.18),INK)
	elif kind == "battery":
		for i in 4:
			var dir := Basis(UP,i*PI/2)
			for j in 3:
				_box(UP*.947+dir.z*(span.z*.5-.027)+dir.x*(j-1)*.87,Vector3(.7,.58,.08),Color("65e269") if j<2 else INK,dir)
	elif kind == "controller":
		for j in 4:
			_box(UP*.947+FRONT*(span.z*.5-.027)+RIGHT*(j-1.5)*.87,Vector3(.60,.61,.08),[GLASS,WHITE,SUN,CORAL][j])

func _light(tone: Color,p: Vector3,sensor := false) -> void:
	_drum(p,.336,.14,IRON,FRONT,12)
	_drum(p+FRONT*.052,.259,.1,tone,FRONT,12)
	_drum(p+FRONT*.094,.166,.036,INK if sensor else WHITE,FRONT,12)
	_drum(p+FRONT*.114+UP*.062+RIGHT*.053,.073,.021,WHITE,FRONT,8)

func _equipment(shape: String,d: float,w: float,h: float,tone: Color) -> void:
	match shape:
		"cargo":
			_slab(UP*h*.5,Vector3(w-.11,h,d-.16),tone,.1)
			for x in [-.56,.56]:
				_slab(Vector3(x,h*.5,0),Vector3(.3,h,d-.03),IRON)
			for z in [-1,1]:
				_box(Vector3(0,h*.57,z*1.40),Vector3(.47,.36,.18),WHITE)
			_sockets(2,3,h,tone)
		"badge":
			_slab(UP*h*.5,Vector3(w-.042,h,d-.042),tone)
			_drum(UP*h,.8,.02,WHITE,UP,32)
			for i in 5:
				var b := Basis(UP,TAU*i/5.)
				_face(UP*(h+.02),b.z*.245+b.x*.2+UP*(h+.02),b.z*.7+UP*(h+.02),b.z*.245-b.x*.2+UP*(h+.02),tone,UP)
		"antenna":
			_drum(UP*.27,.41,.54,IRON)
			_drum(UP*.87,.25,.68,INK)
			_drum(UP*h*.5,.105,h-.31,IRON)
			_drum(UP*(h-.32),.23,.64,tone,UP,16,.218)
		"beacon":
			_drum(UP*.18,.486,.36,INK)
			_drum(UP*.69,.42,.69,tone,UP,16,.38)
			_drum(UP*1.04,.38,.08,tone.lightened(.20),UP,16,.28)
		"vent":
			_slab(UP*h*.5,Vector3(w-.042,h,.88),INK)
			for i in 5:
				_box(Vector3(.336*(i-2),h*.5,.455),Vector3(.133,.51,.071),tone)
			_sockets(2,1,h,INK)
		"port":
			_slab(UP*h*.5,Vector3(.94,h,d-.04),tone)
			_box(UP*h*.5,Vector3(.954,h*.68,d-.46),INK)
			for i in 5:
				_box(UP*h*.5+FRONT*((i-2)*.46),Vector3(.977,h*.56,.238),IRON)
			_sockets(1,3,h,tone)
		"light","sensor","scanner":
			_slab(UP*h*.5-FRONT*.065,Vector3(w-.054,h,.78),INK)
			for x in int(w):
				_light(tone,Vector3(x-w*.5+.5,h*.5,.36),shape == "sensor")
			_sockets(int(w),1,h,INK)
		"door","window":
			var pane := Color("50c6e3") if shape == "window" else tone.darkened(.22)
			_box(UP*h*.5,Vector3(w-.28,h-.3,.347),pane)
			for sign_ in [-1,1]:
				_box(UP*h*.5+RIGHT*(w-.29)*.5*sign_,Vector3(.23,h,.84),tone)
				_box(UP*(.133 if sign_<0 else h-.133),Vector3(w-.048,.266,.92),tone)
			if shape == "window":
				_box(UP*h*.5,Vector3(w-.23,.14,.42),tone)
				_box(UP*h*.5,Vector3(.15,h-.49,.42),tone)
			else:
				_drum(Vector3(w*.5-.55,h*.482,.304),.15,.24,SUN,FRONT)
			_sockets(int(w),1,h,tone)
		"fence":
			for i in int(w):
				_box(UP*h*.5+RIGHT*(i-w*.5+.5),Vector3(.39,h,.39),tone)
			for y in [.35,1.2]:
				_box(UP*y,Vector3(w-.04,.31,.54),tone)
		"flag":
			_drum(Vector3(-1,h*.5,0),.15,h,ALLOY)
			_drum(Vector3(-1,.22,0),.44,.44,INK)
			_box(Vector3(.25,h-.83,0),Vector3(2.46,1.45,.19),tone)
			_drum(Vector3(.21,h-.83,0),.425,.246,WHITE,FRONT)
		"tree":
			_drum(UP*1.25,.65,2.5,Color("ab6b40"),UP,10)
			for i in 3:
				_drum(UP*(2.76+i*1.57),1.97-i*.34,2.53,tone.lightened(i*.072),UP,10,.2)

# All four modules sit on the same studded swivel. Their accents identify
# the effect even after the child repaints the housing a different color.
func _weapon(kind:String,tone:Color) -> void:
	var shield := kind=="shield_emitter"
	var depth := 1.95 if shield else 2.95
	_slab(UP*.17,Vector3(1.95,.34,depth),INK,.15)
	_slab(UP*.385,Vector3(1.85,.11,depth-.1),tone,.14)
	_drum(UP*.53,.86,.22,IRON)
	_drum(UP*.66,.78,.10,WHITE)
	if shield:
		# A green faceted dome inside four painted shield plates.
		_drum(UP*.81,.76,.25,Color("068875"),UP,12)
		_drum(UP*1.04,.77,.34,Color("14edba"),UP,12,.64)
		_drum(UP*1.32,.64,.24,Color("7dfcdd"),UP,12,.38)
		_socket(UP*1.425,WHITE)
		for i in 4:
			var b := Basis(UP,PI*.5*i)
			_box(b.z*.81+UP*.84,Vector3(.83,.68,.25),tone,b)
			_box(b.z*.945+UP*.934,Vector3(.51,.33,.045),WHITE,b)
			_face(b*Vector3(-.255,.77,.9675),b*Vector3(.255,.77,.9675),b*Vector3(0,.58,.9675),b*Vector3(0,.58,.9675),WHITE,b.z)
			_box(b.z*.972+UP*.92,Vector3(.21,.21,.026),Color("00c791"),b*Basis(FRONT,PI*.25))
		return
	var accent:Color = {"bubble_cannon":Color("21e1ee"),"frost_cannon":Color("a7faff"),"pulse_cannon":SUN}[kind]
	_slab(Vector3(0,1.32,-.52),Vector3(1.77,1.36,1.77),tone,.22)
	_slab(Vector3(0,2.03,-.83),Vector3(1.87,.24,1.24),tone.lightened(.09),.15)
	_sockets(2,1,2.15,tone,0,-1)
	# Driver-side indicator and matching stripe visible from above.
	_slab(Vector3(0,1.31,-1.41),Vector3(1.26,.58,.087),INK,.04)
	for i in 3:
		_box(Vector3(.375*(i-1),1.31,-1.455),Vector3(.286,.319,.036),accent)
	_box(Vector3(0,2.005,.06),Vector3(1.19,.056,.185),accent)
	for side in [-1,1]:
		var pivot := Vector3(.890*side,1.36,-.53)
		_drum(pivot,.415,.09,INK,RIGHT,12)
		_drum(pivot+RIGHT*(side*.055),.302,.065,accent,RIGHT,12)
		_drum(pivot+RIGHT*(side*.085),.135,.026,WHITE,RIGHT,8)
		_box(Vector3(.897*side,1.15,-1.09),Vector3(.07,.56,.138),WHITE)
	var center := UP*1.36
	match kind:
		"bubble_cannon":
			for x in [-.48,.48]:
				var p:Vector3 = center+RIGHT*x
				_drum(p+FRONT*.73,.37,.92,IRON,FRONT,12)
				_drum(p+FRONT*.77,.386,.43,accent,FRONT,12)
				_drum(p+FRONT*1.22,.467,.35,tone,FRONT)
				_drum(p+FRONT*1.402,.449,.15,WHITE,FRONT,16,-1,.316)
				_drum(p+FRONT*1.396,.314,.05,Color("00629a"),FRONT)
				_drum(p+FRONT*1.44,.241,.052,accent,FRONT,12,.175)
				_drum(p+FRONT*1.47+Vector3(.081,.105,0),.067,.03,WHITE,FRONT,8)
		"frost_cannon":
			_drum(center+FRONT*.68,.63,.73,BLUE,FRONT,6,.469)
			_drum(center+FRONT*1.036,.433,.38,GLASS,FRONT,6,.356)
			_drum(center+FRONT*1.345,.356,.24,accent,FRONT,6,.082)
			for i in 6:
				var b := Basis(FRONT,i*TAU/6)
				var p := center+b.y*.536
				_box(p+FRONT*.709,Vector3(.25,.375,.75),WHITE,b)
				_box(p+FRONT*1.145,Vector3(.19,.305,.27),accent,b)
				_box(p+FRONT*.692,Vector3(.27,.39,.198),tone,b)
		"pulse_cannon":
			_drum(center+FRONT*.633,.518,.748,INK,FRONT)
			_drum(center+FRONT*.654,.565,.24,Color("ae60ff"),FRONT)
			_drum(center+FRONT*1.066,.766,.29,tone,FRONT,20)
			_drum(center+FRONT*1.25,.665,.11,INK,FRONT,20)
			_drum(center+FRONT*1.335,.743,.195,SUN,FRONT,20,-1,.599)
			# Five raised points around a bright core.
			for i in 5:
				var b := Basis(FRONT,i*TAU/5)
				var p := center+FRONT*1.345
				_face(p-b.x*.21+b.y*.12,p+b.y*.547,p+b.x*.21+b.y*.12,p,SUN,FRONT)
			_drum(center+FRONT*1.393,.173,.138,WHITE,FRONT,10,.12)

func _build(key: String,def: Dictionary,tone: Color) -> ArrayMesh:
	var w := int(def.w)
	var d := int(def.d)
	var h := float(def.h)*UNIT
	var span := Vector3(w-.038,h-.012,d-.038)
	var p := UP*h*.5
	match def.profile:
		"brick","plate","tile","rail","ridge","slope","wedge","stripe","round","cone":
			match def.profile:
				"brick","plate","tile":
					_shell(p,span,tone)
					if def.profile != "tile":
						_sockets(w,d,h,tone)
				"rail":
					_slab(p*.45,Vector3(span.x,.16,span.z),tone.darkened(.25))
					for i in 2*d:
						_box(Vector3(0,h*.7,(i-d+.5)*.485),Vector3(w-.126,h*.6,.265),tone)
				"round","cone":
					var foot := minf(h*.3,.19)
					var rim := span.x*.5
					_drum(UP*foot*.5,rim-.06,foot,tone.darkened(.28),UP,24)
					_drum(p+UP*foot*.5,rim,h-foot,tone,UP,24,rim if def.profile=="round" else .39)
					var n := w if def.profile=="round" else 1
					_sockets(n,n,h,tone,0,0,true)
				_:
					var low := _ring(UP*.01,span.x,span.z,.132)
					var bevel := _ring(UP*.31,span.x,span.z,.132)
					var top_d := .28 if d == 1 or def.profile=="ridge" else .95
					var top_w := span.x if def.profile!="wedge" else .9
					var top_z := 0. if def.profile=="ridge" else -(span.z-top_d)*.5
					var high := _ring(Vector3((top_w-span.x)*.5,h,top_z),top_w,top_d,.116)
					_lid(low,tone,false)
					_sides(low,bevel,tone.darkened(.17))
					_sides(bevel,high,tone)
					_lid(high,tone)
					if top_d>.9:
						var n := w if def.profile!="wedge" else 1
						_sockets(n,1,h,tone,(top_w-span.x)*.5,top_z)
					if def.profile=="stripe":
						for sign_ in [-1,1]:
							var a := Vector3(0,.344,span.z*.5)
							var b := Vector3(0,h+.032,top_z+top_d*.5)
							var x: Vector3 = RIGHT*sign_*.54
							_face(a+x-RIGHT*.13,b+x-RIGHT*.13,b+x+RIGHT*.13,a+x+RIGHT*.13,WHITE,UP)
		"pin":
			_drum(Vector3.ZERO,.252,1.89,tone,RIGHT,16,-1,.124)
			_drum(Vector3.ZERO,.347,.21,tone,RIGHT,16,-1,.124)
		"axle":
			_box(Vector3.ZERO,Vector3(span.x,.52,.221),tone)
			_box(Vector3.ZERO,Vector3(span.x,.221,.52),tone)
		"beam":
			_hollow_beam(d,tone)
		"gear":
			_gear(int(def.teeth),tone)
		"wheel":
			_tyre(minf(span.y,span.z)*.5,span.x,tone,true)
		"link":
			_link(tone)
		"roller":
			_tyre(1.40 if key=="end" else 1.126,1.878,tone,false)
		"track":
			_box(UP*1.94,Vector3(1.205,1.828,10.4),INK)
			_box(UP*2.75,Vector3(1.51,.85,9.65),IRON)
		"motor","battery","controller","servo":
			_power(key,span,tone)
			_sockets(w,d,h,IRON)
		"canopy":
			_canopy(tone)
		"bubble_cannon","frost_cannon","pulse_cannon","shield_emitter":
			_weapon(key,tone)
		_:
			_equipment(def.profile,d,w,h,tone)
	return _finish()

static func _get_mesh(key: String,def: Dictionary,tone: Color) -> ArrayMesh:
	var cache_key := key+tone.to_html()
	var mesh: ArrayMesh = _meshes.get(cache_key)
	if mesh:
		_meshes.erase(cache_key)
	else:
		mesh = new()._build(key,def,tone)
		_cached_vertices += mesh.surface_get_array_len(0)
		while _cached_vertices > MAX_CACHED_VERTICES and not _meshes.is_empty():
			var oldest: String = _meshes.keys()[0]
			_cached_vertices -= _meshes[oldest].surface_get_array_len(0)
			_meshes.erase(oldest)
	_meshes[cache_key] = mesh
	return mesh

static func _add_mesh(root: Node3D,key: String,def: Dictionary,tone: Color,at: Vector3,rotating: bool) -> void:
	var obj := MeshInstance3D.new()
	obj.name = "Shell" if not rotating else "Rotor%d"%root.get_child_count()
	obj.mesh = _get_mesh(key,def,tone)
	obj.position = at
	root.add_child(obj)

static func make(kind: String, color: Color) -> Node3D:
	var root := Node3D.new()
	var definitions := Parts.catalog()
	if not definitions.has(kind):
		kind = "brick_2x4"
	root.name = kind
	var def: Dictionary = definitions[kind]
	var spin: bool = def.role in ["wheel","gear","axle","pin"]
	var offset: Vector3 = UP*def.h*UNIT*.5 if spin else Vector3.ZERO
	if def.role == "link":
		offset = UP*.141
	_add_mesh(root,kind,def,color,offset,spin)
	if def.role == "track":
		# One multi-mesh draws the full loop, moving shoes on the two arcs.
		var chain := MultiMeshInstance3D.new()
		chain.name = "Shoes"
		var mult := MultiMesh.new()
		mult.transform_format = MultiMesh.TRANSFORM_3D
		mult.mesh = _get_mesh("link",definitions.link,RUBBER)
		mult.instance_count = LINKS
		chain.multimesh = mult
		root.add_child(chain)
		var roller := {"w":2,"h":8,"d":3,"profile":"roller"}
		for end in [-1,1]:
			_add_mesh(root,"end",roller,color,Vector3(0,1.8,end*5.2),true)
		for mid in [-1,0,1]:
			_add_mesh(root,"mid",roller,color,Vector3(0,1.53,mid*2.52),true)
		drive(root,0)
	return root

static func tread_transform(i: int,turns: float) -> Transform3D:
	var arc := PI*TREAD_RADIUS
	var pos := fposmod(i*TREAD_LENGTH/LINKS+turns*arc*2,TREAD_LENGTH)
	var a := 0.0
	var z := 0.0
	if pos < TREAD_SPAN:
		z = pos-TREAD_SPAN*.5
	elif pos < TREAD_SPAN+arc:
		z = TREAD_SPAN*.5
		a = (pos-TREAD_SPAN)/TREAD_RADIUS
	elif pos < 2*TREAD_SPAN+arc:
		z = 1.5*TREAD_SPAN+arc-pos
		a = PI
	else:
		z = -TREAD_SPAN*.5
		a = PI+(pos-2*TREAD_SPAN-arc)/TREAD_RADIUS
	var basis := Basis(RIGHT,a)
	return Transform3D(basis,Vector3(0,1.8,z)+basis.y*TREAD_RADIUS)

static func drive(part: Node3D,turns: float) -> void:
	for obj in part.get_children():
		if obj.name == &"Shoes":
			var mult: MultiMesh = obj.multimesh
			for i in LINKS:
				mult.set_instance_transform(i,tread_transform(i,turns))
		elif String(obj.name).begins_with("Rotor"):
			obj.rotation.x = turns*TAU*(1.24 if is_equal_approx(obj.position.y,1.53) else 1.)

# Shared atlas generated with tools/thumbs.gd. Load lazily so an unpacked
# project can generate or re-import the artwork without a preload dependency.
const ATLAS_FILE := "res://assets/bricks.png"
const THUMB_SIZE := Vector2i(128,96)
const THUMB_COLS := 20
static var _tiles: Dictionary = {}

static func thumb(kind: String) -> Texture2D:
	if _tiles.is_empty() and ResourceLoader.exists(ATLAS_FILE):
		var atlas: Texture2D = load(ATLAS_FILE)
		var index := 0
		for key in catalog():
			var tile := AtlasTexture.new()
			tile.atlas = atlas
			var cell := Vector2i(index%THUMB_COLS,floori(float(index)/THUMB_COLS))
			tile.region = Rect2(cell*THUMB_SIZE,THUMB_SIZE)
			tile.filter_clip = true
			_tiles[key] = tile
			index += 1
	return _tiles.get(kind)

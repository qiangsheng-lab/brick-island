extends Node3D

## All poses use degrees. Positive arm elevation extends towards the camera (+Z).
## Saved poses are deliberately plain arrays so they survive JSON export.
const JOINTS = ["头部转向", "右臂抬起", "左臂抬起", "右腿前后", "左腿前后", "身体倾斜", "右肘弯曲", "左肘弯曲"]
const REST = [0, 0, 0, 0, 0, 0, 8, 8]
const ACTIONS = ["站立", "走路", "奔跑", "跳跃", "攀爬", "搬运", "驾驶", "挥手", "跳舞", "操作", "协作", "自定义"]
const EN = ["idle","walk","run","jump","climb","carry","drive","wave","dance","work","build","custom"]
const WHITE = "fffdf2"
const INK = "1e3246"
const STEEL = "405973"
const GOLD = "ffb928"
const ICE = "8efbfe"

# Build a single vertex-coloured mesh per moving part. Each bevel has two
# intermediate edge loops so the silhouette reads clearly at tablet resolution.
class Part:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func box(pos: Vector3, size: Vector3, tint: String, radius := 0.03, rot := 0.0):
		var h := size * 0.5
		var r := minf(minf(h.x, minf(h.y, h.z)) * 0.99, radius)
		var top := h - Vector3.ONE * r
		var mat := Basis(Vector3.BACK, deg_to_rad(rot))
		var color := Color(tint)
		for face in range(6):
			var c := int(face / 2)
			var u := (c + 1) % 3
			var v := (c + 2) % 3
			var side := 1.0 if face % 2 == 0 else -1.0
			var grid_x := [-h[u], -top[u], top[u], h[u]]
			var grid_y := [-h[v], -top[v], top[v], h[v]]
			for y in 4:
				for x in 4:
					var pt := Vector3.ZERO
					pt[c] = h[c] * side
					pt[u] = grid_x[x] * side
					pt[v] = grid_y[y]
					var anchor := pt.clamp(-top, top)
					var n := (pt - anchor).normalized()
					vertices.push_back(pos + mat * (anchor + n * r))
					normals.push_back(mat * n)
					colors.push_back(color)
					if x > 0 and y > 0:
						var i := vertices.size() - 1
						indices.append_array([i-5,i-1,i,i-5,i,i-4])

	func ring(center: Vector3, radius: float, width: float, tint: String, segments := 12):
		for i in segments:
			var a := TAU * i / segments
			var p := center + Vector3(cos(a), sin(a), 0) * radius
			box(p, Vector3(width, radius * TAU / segments * 1.1, width), tint, width * 0.2, rad_to_deg(a))

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

static var _cache: Dictionary = {}
static var _surface: StandardMaterial3D
var _parts := {}
var _parts_key := ""
var _body: Node3D
var _head: Node3D
var _arms := []
var _elbows := []
var _legs := []
var _gear: Node3D
var _spark: Node3D
var _frames: Array = []
var _time := 0.0
var action := "站立"

func _attach(parent: Node3D, p: Part, at: Vector3, id: String) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = id
	if not _parts.has(id):
		_parts[id] = p.finish()
	n.mesh = _parts[id]
	n.material_override = _surface
	n.position = at
	parent.add_child(n)
	return n

func create(a: Dictionary):
	if not _surface:
		_surface = StandardMaterial3D.new()
		_surface.vertex_color_use_as_albedo = true
		_surface.vertex_color_is_srgb = true
		_surface.roughness = 0.39
	var role: String = a.get("role", "工程师")
	var suit: String = a.get("suit", "168bf2")
	var trim: String = a.get("trim", "ffbb22")
	var skin: String = a.get("skin", "ffca94")
	var face: String = a.get("face", "微笑")
	var hat: String = a.get("hat", "飞行帽")
	var hair: String = a.get("hair", "513024")
	var gear: String = a.get("gear", "泡泡环")
	var energy: String = a.get("energy", "20ebdd")
	var pack: String = a.get("pack","工具箱")
	var tip:String=a.get("tip","基础")
	var robot := role == "机器人"
	_frames = a.get("frames", [])
	_parts_key = str([suit, trim, skin, face, hat, hair, gear, energy, pack, role, tip])
	if _cache.size() > 12:
		_cache.clear()
	_parts = _cache.get_or_add(_parts_key, {})
	var p := Part.new()
	if _parts.is_empty():
		p.box(Vector3(0,.46,0), Vector3(.97,.85,.64), suit,.12)
		p.box(Vector3(0,.12,0), Vector3(1,.20,.66), INK,.045)
		p.box(Vector3(0,.12,.355), Vector3(.27,.16,.08), GOLD,.03)
		p.box(Vector3(0,.87,0), Vector3(.80,.18,.58), WHITE,.07)
		p.box(Vector3(0,.52,.324), Vector3(.51,.45,.07), WHITE,.04)
		p.box(Vector3(0,.53,.37), Vector3(.35,.31,.05), INK,.03)
		p.box(Vector3(0,.53,.398), Vector3(.17,.17,.03), trim,.012,45)
		for s in [-1,1]:
			p.box(Vector3(.36*s,.60,.314), Vector3(.115,.52,.056), trim,.036)
		if pack != "无":
			p.box(Vector3(0,.47,-.437), Vector3(.80,.78,.38), STEEL,.081)
			p.box(Vector3(0,.52,-.63), Vector3(.66,.46,.072), trim,.04)
			for j in 3:
				p.box(Vector3(0,.40+.103*j,-.68), Vector3(.40,.046,.05), INK,.015)
			if pack == "喷气包":
				for s in [-1,1]:
					p.box(Vector3(s*.40,.43,-.54),Vector3(.27,.79,.27),WHITE,.09)
					p.box(Vector3(s*.40,.05,-.54),Vector3(.23,.20,.23),energy,.045)
			elif pack == "收讯器":
				p.box(Vector3(.32,1.04,-.60),Vector3(.065,.77,.065), INK)
				p.box(Vector3(.32,1.43,-.60),Vector3(.15,.15,.15),energy,.065)
		if role in ["守卫","指挥官"]:
			p.box(Vector3(0,.73,-.31),Vector3(1.17,.14,.16),GOLD)
			for s in [-1,1]:
				p.box(Vector3(s*.62,.9,0),Vector3(.42,.13,.59),GOLD,.04)
		if role == "探险家":
			p.box(Vector3(.32,.26,.376),Vector3(.29,.22,.13),hair,.042)
		elif role == "驾驶员":
			for i in [-1,1]:
				p.box(Vector3(i*.19,.55,.426),Vector3(.092,.72,.048),WHITE,.024,29*i)
				p.box(Vector3(i*.19,.55,.453),Vector3(.042,.72,.028),INK,.013,29*i)
		elif role == "建筑师":
			for i in [-1,1]:
				p.box(Vector3(i*.35,.53,.355),Vector3(.124,.49,.04),GOLD,.019)
				p.box(Vector3(i*.327,.242,.36),Vector3(.32,.173,.17),hair,.03)
			p.box(Vector3(0,.41,.418),Vector3(.98,.095,.035),WHITE,.015)
		elif role == "指挥官":
			for j in 3:
				p.box(Vector3(-.405+.074*j,.68,.381),Vector3(.054,.158,.04),GOLD,.018)
			p.box(Vector3(0,.32,-.806),Vector3(1.29,1.255,.08),"ed5350",.037)
			p.box(Vector3(0,-.205,-.847),Vector3(1.28,.086,.046),GOLD,.019)
	_body = _attach(self,p,Vector3(0,.812,0),"Body")
	p = Part.new()
	if not _parts.has("Head"):
		var complexion: String = INK if robot else skin
		var eyes: String = energy if robot else INK
		p.box(Vector3(0,.47,0),Vector3(1.21,.99,1.03),complexion,.255)
		for s in [-1,1]:
			var wink: bool = face == "开心" or (face == "眨眼" and s == -1)
			if wink:
				p.box(Vector3(.246*s,.413,.519),Vector3(.16,.046,.04),eyes,.021, -12*s)
			else:
				p.box(Vector3(.246*s,.43,.523),Vector3(.119,.168,.056),eyes,.052)
				p.box(Vector3(.246*s+.019,.464,.553),Vector3(.036,.043,.019),WHITE,.017)
			if face == "专注":
				p.box(Vector3(.234*s,.56,.525),Vector3(.17,.046,.04),eyes,.018, 14*s)
			p.box(Vector3(.356*s,.307,.487),Vector3(.144,.062,.049),energy if robot else "ef7966",.027)
			if face == "惊讶":
				p.box(Vector3(0,.24,.521),Vector3(.104,.118,.04),eyes,.046)
			else:
				p.box(Vector3(s*.045,.249,.516),Vector3(.126,.039,.043),eyes,.015, s*16)
		if hat != "光头":
			p.box(Vector3(0,.805,-.055),Vector3(1.30,.43,1.08),hair,.13)
			p.box(Vector3(0,.57,-.409),Vector3(1.24,.69,.35),hair,.16)
			for s in [-1,1]:
				p.box(Vector3(s*.566,.60,.19),Vector3(.144,.31,.40),hair,.063)
			p.box(Vector3(-.26,.721,.46),Vector3(.56,.23,.175),hair,.058, 13)
			p.box(Vector3(.27,.732,.454),Vector3(.54,.224,.176),hair,.058, -8)
		if hat in ["飞行帽","工程帽","棒球帽","猫耳帽"]:
			var shell: String = trim if hat == "工程帽" else suit
			p.box(Vector3(0,.94,0),Vector3(1.40,.483,1.21),shell,.21)
			p.box(Vector3(0,.811,.47),Vector3(1.38,.144,.47 if hat=="棒球帽" else .334),shell,.067)
			p.box(Vector3(0,1.191,0),Vector3(.36,.083,.36),shell,.04)
			if hat == "工程帽":
				p.box(Vector3(0,1.105,0),Vector3(.21,.22,1.16),trim,.068)
			elif hat == "飞行帽":
				for s in [-1,1]:
					p.box(Vector3(s*.671,.551,-.02),Vector3(.235,.508,.496),INK,.095)
					p.box(Vector3(s*.794,.55,-.02),Vector3(.10,.33,.34),trim,.05)
					p.box(Vector3(s*.70,.76,-.04),Vector3(.127,.43,.20),WHITE,.06)
					p.box(Vector3(s*.306,.939,.585),Vector3(.586,.305,.19), INK,.088)
					p.box(Vector3(s*.306,.95,.675),Vector3(.447,.191,.056),"36cadc",.036)
					p.box(Vector3(s*.293-.086,.997,.709),Vector3(.146,.037,.022),WHITE,.01,0)
			elif hat == "猫耳帽":
				for s in [-1,1]:
					p.box(Vector3(s*.495,1.173,.018),Vector3(.343,.353,.31),suit,.045,45)
					p.box(Vector3(s*.495,1.175,.18),Vector3(.192,.19,.035),"ff9791",.017,45)
			else:
				p.box(Vector3(0,.95,.598),Vector3(.224,.188,.054),WHITE,.036,45)
		elif hat == "王冠":
			p.box(Vector3(0,.969,0),Vector3(1.11,.18,1.09),GOLD,.04)
			for i in [-1,0,1]:
				p.box(Vector3(i*.4,1.08,.46),Vector3(.22,.22,.17),GOLD,.027,45)
			p.box(Vector3(0,1.006,.553),Vector3(.14,.14,.05),energy,.014,45)
		elif hat == "卷发":
			for i in 4:
				p.box(Vector3(-.468+.31*i,.954,.353),Vector3(.396,.48,.52), hair,.163, i*13.0)
	_head = _attach(_body,p,Vector3(0,.95,0),"Head")
	for i in 2:
		var sign_x := -1.0 if i==0 else 1.0
		p = Part.new()
		if not _parts.has("Sleeve"):
			p.box(Vector3(0,-.086,0), Vector3(.347,.521,.48),suit,.1)
			p.box(Vector3(0,-.232,0), Vector3(.362,.112,.489),trim,.05)
		_arms.append(_attach(_body,p,Vector3(sign_x*.648,.69,0),"Sleeve"))
		p = Part.new()
		if not _parts.has("Glove"):
			p.box(Vector3(0,-.144,0),Vector3(.31,.35,.4),WHITE,.08)
			p.box(Vector3(0,-.25,0),Vector3(.34,.132,.427), INK,.04)
			p.box(Vector3(0,-.417,.06),Vector3(.313,.301,.38),trim,.088)
		_elbows.append(_attach(_arms[i],p,Vector3(0,-.315,0),"Glove"))
		p = Part.new()
		if not _parts.has("Boot"):
			p.box(Vector3(0,-.274,0),Vector3(.425,.614,.53),STEEL,.066)
			p.box(Vector3(0,-.628,.055),Vector3(.448,.355,.694),INK,.069)
			p.box(Vector3(0,-.529,.105),Vector3(.445,.158,.591), suit,.052)
			p.box(Vector3(0,-.699,.405),Vector3(.324,.073,.036), WHITE,.018)
		_legs.append(_attach(self,p,Vector3(sign_x*.244,.812,0),"Boot"))
	if gear!="无":
		_add_gear(gear,energy,trim,tip)
		_gear.scale=Vector3.ONE*{"迷你":.73,"标准":1.0,"加大":1.27}.get(a.get("length","标准"),1.0)
	pose(REST)
	return self

func _add_gear(gear: String, energy: String, trim: String, tip: String):
	var p := Part.new()
	var fx := Part.new()
	if not _parts.has("Gear"):
		p.box(Vector3(0,0,0),Vector3(.126,.55,.133),INK,.04)
		p.box(Vector3(0,.17,0),Vector3(.18,.12,.178),trim,.034)
		if gear == "能量盾":
			p.box(Vector3(0,.14,.12),Vector3(.695,.79,.15),INK,.062)
			p.box(Vector3(0,.14,.202),Vector3(.583,.682,.093),energy,.04)
			p.box(Vector3(0,.14,.25),Vector3(.42,.526,.09),STEEL,.03)
			p.box(Vector3(0,.14,.31),Vector3(.22,.22,.052),WHITE,.015,45)
			fx.box(Vector3.ZERO,Vector3(.102,.102,.06),energy,.018,45)
		elif gear == "星光杖":
			p.box(Vector3(0,.41,0),Vector3(.127,.498,.129),trim,.022)
			fx.box(Vector3.ZERO,Vector3(.462,.462,.14),energy,.053,45)
			fx.box(Vector3.ZERO,Vector3(.457,.457,.165),energy,.05)
			fx.box(Vector3(0,0,.075),Vector3(.295,.295,.074),WHITE,.031,45)
		else:
			p.ring(Vector3(0,.53,0),.276,.099,energy)
			if gear=="重力环":
				fx.box(Vector3.ZERO,Vector3(.171,.171,.171),trim,.04,45)
				fx.ring(Vector3.ZERO,.384,.06, trim,8)
			else:
				fx.box(Vector3(.14,.385,0),Vector3(.163,.163,.163),ICE,.08)
				fx.box(Vector3(-.139,.49,0),Vector3(.274,.274,.274),energy,.13)
				fx.box(Vector3(-.07,.526,.127),Vector3(.072,.072,.073),WHITE,.026)
		match tip:
			"星翼":
				for s in [-1,1]:
					p.box(Vector3(.17*s,.19,0),Vector3(.28,.08,.1),WHITE,.026, s*24.)
					p.box(Vector3(.12*s,.09,0),Vector3(.18,.08,.1),trim,.021, s*20.)
			"挂坠":
				p.box(Vector3(0,-.295,0),Vector3(.065,.25,.06),WHITE)
				p.box(Vector3(0,-.46,0),Vector3(.16,.16,.148),energy,.023,45)
			"流光":
				for j in 3:
					fx.box(Vector3(.395,.22+j*.16,0),Vector3(.08,.08,.081),WHITE,.025,45)
	_gear = _attach(_elbows[1],p,Vector3(.199,-.413,.243),"Gear")
	var anchor := Vector3(0,.53,0)
	if gear == "能量盾":
		anchor = Vector3(0,.14,.34)
	elif gear == "星光杖":
		anchor = Vector3(0,.72,0)
	_spark = _attach(_gear,fx,anchor,"Spark")
	_gear.rotation.z = -.32

func pose(q: Array, lift := 0.0):
	if q.size() < REST.size():
		return
	_body.position.y = .812 + lift
	_body.rotation.z = deg_to_rad(q[5])
	_head.rotation.y = deg_to_rad(q[0])
	for i in 2:
		_arms[i].rotation.x = -deg_to_rad(q[1+i])
		_elbows[i].rotation.x = -deg_to_rad(q[6+i])
		_legs[i].rotation.x = -deg_to_rad(q[3+i])
		_legs[i].position.y = .812 + lift

func act(a: String):
	var key := EN.find(a)
	var requested: String = ACTIONS[key] if key>=0 else a
	if action != requested:
		action = requested
		_time = 0.0

# The world clock explicitly samples animation for pause, seek and replay.
func sample(seconds: float):
	set_process(false)
	_time = seconds
	_process(0.0)

func _process(dt:float):
	_time += dt
	var t := _time
	var f := sin(t*6)
	if _spark:
		_spark.rotation.z = sin(t*2)*.16
		_spark.scale = Vector3.ONE*(1 + .08*f)
	match action:
		"pose":
			pass
		"走路", "搬运", "奔跑":
			var run := action=="奔跑"
			var k := sin(t*(11 if run else 6)) * (52 if run else 29)
			var lift := absf(k) * .003
			if action=="搬运":
				pose([0,64,64,k,-k,0,25,25],lift)
			else:
				var e := 57 if run else 10
				pose([0,-k,k,k,-k,k*.06,e,e],lift)
		"攀爬":
			pose([0,130-f*36,130+f*36,40+f*34,40-f*34,0,16,16],absf(f)*.08)
		"驾驶":
			pose([8*f,62,62,85,85,0,21,21],absf(f)*.022)
		"跳舞":
			pose([26*f,78+f*76,78-f*76,f*32,-f*32,f*10,20,20],absf(f)*.18)
		"跳跃":
			var t0 := fmod(t*1.17,1.0)
			var j := 4*t0*(1-t0)
			pose([0,j*140,j*140,22*j,22*j,0,18,18],j*.83)
		"挥手":
			pose([18,-4,127 + f*23,0,0,4,10,19+16*f])
		"操作", "工作":
			pose([0,51+f*24,51-f*24,0,0,3*f,31,32])
		"协作":
			var z := sin(t*3.8)
			pose([z*27,68+z*47,68+z*47,0,0,z*4,26,26])
		"自定义":
			if _frames.is_empty():
				pose(REST)
			else:
				var cycle := 0.0
				for frame in _frames:
					cycle += frame.sec
				var local := fmod(t,maxf(.01,cycle))
				for i in _frames.size():
					var frame: Dictionary = _frames[i]
					if local < frame.sec:
						var u := smoothstep(0.0,frame.sec,local)
						var q := []
						for k in REST.size():
							q.append(lerpf(frame.pose[k], _frames[(i+1)%_frames.size()].pose[k], u))
						pose(q)
						break
					local -= frame.sec
		_:
			pose([sin(t*.8)*6,2+f*.5,2-f*.5,0,0,0,8,8],.011+.011*sin(t*2.2))

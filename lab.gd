extends Control

# The transmission is a graph whose mechanical edges are a subset of face
# connections. x is the shaft axis. Only touching pairs of gears transfer
# rotation across y/z. Plates carry an automatic low-voltage power bus.
const Bricks = preload("res://bricks.gd")
const UI = preload("res://ui.gd")
const Track = preload("res://lab_track.gd")
const AXIAL = ["motor", "gear", "axle", "wheel", "track"]
const ROLLING = ["wheel", "track"]
const Catalog = preload("res://catalog.gd")
const LANE_SOUNDS = ["road","sand","mud","gravel","snow","wood"]
const GRIP = [1.0,0.75,0.50,0.87,0.56,0.91]
const DRAG = [0.08,0.17,0.22,0.15,0.14,0.11]
# Each landscape has a suggested surface and maximum incline. Keep load
# independent, so children can try a second landscape with the same cargo.
const DEFAULT_LANES = [0,0,1,4,5,3]
const DEFAULT_GRADES = [12,0,10,8,10,12]
const QUESTIONS = [
	"先空车上坡，再加货，哪次更快？","在平地上试试你的车能跑多快。",
	"连续翻过三座沙丘，哪座最费力？","换上履带再爬雪坡，看看还会不会打滑。",
	"听车轮滚过木板，再把桥面换成铺装路面。","遇到第二段上坡时，车速有什么变化？"
]

static func _trace(prev: Dictionary, i: int) -> Array:
	var chain := []
	while i >= 0:
		chain.push_front(i)
		i = prev[i]
	return chain

# Loose link bricks can also form a track. Require a single closed contour
# around the wheel in its rolling plane; a stack of loose links adds no grip.
static func _link_loops(defs:Array, edges:Array, lows:Array[Vector3i], highs:Array[Vector3i], parts:Array, shafts:Array) -> Dictionary:
	var loops := {}
	var seen := {}
	for i in defs.size():
		if defs[i].role!="link" or seen.has(i): continue
		var axis := 0 if int(parts[i].r)%2==0 else 2
		var forward := 2-axis
		var low:Vector3i = lows[i]
		var high:Vector3i = highs[i]
		var open := [i]
		var links := []
		var wheels := {}
		var closed := true
		seen[i] = true
		while not open.is_empty():
			var j:int = open.pop_back()
			links.append(j)
			low = low.min(lows[j])
			high = high.max(highs[j])
			var neighbors := 0
			for k in edges[j]:
				if defs[k].role=="wheel" and int(parts[i].r)%2==int(parts[k].r)%2:
					wheels[k] = true
				if defs[k].role!="link" or lows[k][axis]!=low[axis] or highs[k][axis]!=high[axis]: continue
				neighbors += 1
				if not seen.has(k):
					open.append(k)
					seen[k] = true
			if neighbors!=2: closed = false
		if not closed or links.size()<6: continue
		var last := -1
		for w in wheels:
			if lows[w][forward] <= low[forward] or highs[w][forward] >= high[forward]: continue
			if lows[w].y <= low.y or highs[w].y >= high.y: continue
			loops[w] = links
			if last>=0:
				var gain:float = float(defs[last].d)/float(defs[w].d)
				shafts[last].append([w,gain])
				shafts[w].append([last,1.0/gain])
			last = w
	return loops

static func analyze(parts: Array) -> Dictionary:
	var catalog := Bricks.catalog()
	var result := {"speed":0.0, "grip":0.0, "power":0.0, "mass":0.0, "ratio":1.0, "motors":0, "drives":0, "cells":0, "connected":0, "track":false, "paths":[], "spins":{}, "links":{}, "reason":"", "code":"ok"}
	var defs := []
	var lows : Array[Vector3i] = []
	var highs : Array[Vector3i] = []
	var faces := [{},{},{}]
	var edges := []
	var shafts := []
	var batteries := []
	var motors := []
	var bottom := 999999
	for i in parts.size():
		var part:Dictionary = parts[i]
		var d: Dictionary = catalog.get(part.kind, {"role":"brick", "mass":0.0, "w":1,"d":1,"h":1})
		defs.append(d)
		result.mass += float(d.mass)
		if d.role == "motor": motors.append(i)
		if d.role == "battery": batteries.append(i)
		var rot := (int(part.r) % 2) != 0
		var lo := Vector3i(int(part.x),int(part.y),int(part.z))
		var hi := lo + Vector3i(int(d.d if rot else d.w),int(d.h),int(d.w if rot else d.d))
		bottom = mini(bottom,lo.y)
		lows.append(lo)
		highs.append(hi)
		edges.append([])
		shafts.append([])
		for a in 3:
			if not faces[a].has(lo[a]): faces[a][lo[a]] = []
			faces[a][lo[a]].append(i)
	result.cells = batteries.size()
	result.motors = motors.size()
	for i in parts.size():
		var role: String = defs[i].role
		for a in 3:
			var b := (a+1)%3
			var c := (a+2)%3
			for j in faces[a].get(highs[i][a],[]):
				if lows[j][b] >= highs[i][b] or highs[j][b] <= lows[i][b]: continue
				if lows[j][c] >= highs[i][c] or highs[j][c] <= lows[i][c]: continue
				edges[i].append(j)
				edges[j].append(i)
				if role not in AXIAL or defs[j].role not in AXIAL: continue
				var axis := 0 if int(parts[i].r)%2 == 0 else 2
				var other := 0 if int(parts[j].r)%2 == 0 else 2
				if axis != other: continue
				if a == axis:
					# The drive wheel on a track can slide along its axle slot.
					# Other couplings need a coaxial contact within one stud.
					if "track" not in [role,defs[j].role]:
						var center_delta:Vector3i = (lows[i]+highs[i]-lows[j]-highs[j]).abs()
						if center_delta.y>3 or center_delta[2-axis]>2: continue
					shafts[i].append([j,1.0])
					shafts[j].append([i,1.0])
				elif role == "gear" and defs[j].role == "gear":
					var gain := -float(defs[i].get("teeth",8))/float(defs[j].get("teeth",8))
					shafts[i].append([j,gain])
					shafts[j].append([i,1.0/gain])
	var loops := _link_loops(defs,edges,lows,highs,parts,shafts)
	var bus := {}
	var queue := batteries.duplicate()
	for i in batteries: bus[i] = -1
	while not queue.is_empty():
		var i:int = queue.pop_front()
		for j in edges[i]:
			if not bus.has(j):
				bus[j] = i
				queue.append(j)
	var prev := {}
	var rev := {}
	for i in motors:
		if bus.has(i):
			prev[i] = -1
			rev[i] = 1.0
			queue.append(i)
	var rolling := []
	var grounded := []
	for i in defs.size():
		if defs[i].role in ROLLING:
			rolling.append(i)
			if lows[i].y <= bottom+1: grounded.append(i)
	while not queue.is_empty():
		var i:int = queue.pop_front()
		for edge in shafts[i]:
			var j:int = edge[0]
			if prev.has(j): continue
			prev[j] = i
			rev[j] = rev[i] * edge[1]
			queue.append(j)
	result.drives = rolling.size()
	result.spins = rev
	var sources := {}
	var active_cells := {}
	var ratios := 0.0
	var tread_count := 0
	for i in grounded:
		if prev.has(i):
			var shaft := _trace(prev, i)
			var supply := _trace(bus, shaft[0])
			sources[shaft[0]] = true
			active_cells[supply[0]] = true
			supply.pop_back()
			result.paths.append(supply + shaft)
			result.connected += 1
			ratios += clampf(1.0/absf(rev[i]),0.25,5.0)
			if defs[i].role == "track" or loops.has(i): tread_count += 1
			if loops.has(i): result.links[i] = loops[i]
	var issue := []
	if parts.is_empty(): issue = ["empty","先在工坊拼一辆车，再来试车。"]
	elif batteries.is_empty(): issue = ["battery","缺少电池。把电池接到车身上供电。"]
	elif motors.is_empty(): issue = ["motor","缺少电机。请在动力区添加电机。"]
	elif prev.is_empty(): issue = ["wire","电池与电机分离。用积木把它们连成一体。"]
	elif rolling.is_empty(): issue = ["drive","安装履带或车轮，将它们与电机相连。"]
	elif grounded.is_empty(): issue = ["clearance","车底触地。请把车轮或履带装低一些。"]
	elif sources.is_empty(): issue = ["shaft","传动中断。让电机的轴端贴合车轮、履带或传动轴。"]
	if not issue.is_empty():
		result.code = issue[0]
		result.reason = issue[1]
		return result
	result.track = tread_count > 0
	result.ratio = ratios/result.connected
	result.power = minf(sources.size()*0.5, active_cells.size()*1.1)
	var load := maxf(0.32, result.mass/18.0)
	var supply_ratio: float = result.power/load
	result.speed = clampf(1.18*sqrt(supply_ratio)/pow(result.ratio,0.65),0.12,2.1)
	result.grip = clampf(0.46+tread_count*0.28+(result.connected-tread_count)*0.085,0.46,1.5)
	result.reason = "动力通畅，%d 个驱动件已接入。" % result.connected
	if result.connected < result.drives:
		result.reason = "%d 个主动轮，%d 个从动轮。试试增加动力连接。" % [result.connected, result.drives-result.connected]
	if not result.links.is_empty():
		result.reason = "履带闭合，%d 个轮组获得额外抓地力。" % result.links.size()
	return result

var host
var sounds := preload("res://vehicle_audio.gd").new()
var trial_car := ""
var parts:Array
var stats: Dictionary
var rules: Dictionary
var stage: Node3D
var track: Node3D
var viewport: SubViewport
var camera: Camera3D
var car: Node3D
var cargo: Node3D
var chassis: Node3D
var ghost := false
var driven: Dictionary
var gear_nodes := {}
var gear_turns := {}
var car_height := 2.0
var roof := 0.0
var inspector := Node3D.new()
var inspection_paths := []
var inspection_time := 0.0
var inspected_index := -1
var press_origin := Vector2.ZERO
var revolutions := {}
var half_base := 2.0
var frame_size := 36.0
var home_size := 36.0
var yaw := -0.99
var elevation := 0.52
var drag := false
var fingers := {}
var pinch := 0.0
var scene := 0
var scene_button:Button
var slider:HSlider
var lane := 0
var grade := 12
var payload := 0
var mirrored := false
var records := {}
var best := {}
var running := false
var driver := "auto"
var ended := false
var elapsed := 0.0
var pos := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var climb := 0.0
var demand := 0.0
var command_index := 0
var remaining := -1.0
var blocked := 0.0
var steering := 0
var hint_label: Label
var speed_label: Label
var slope_label: Label
var mass_label: Label
var ratio_label: Label
var load_label: Label
var grade_label: Label
var distance_label: Label
var timer_label: Label
var mode_label: Label
var diagnostic: Button
var start: Button
var program_btn: Button
var terrain_buttons := []
var guide: ProgressBar
var side: PanelContainer
var footer: PanelContainer
var top: PanelContainer
var tips: PanelContainer
var buttons: VBoxContainer
var banner: PanelContainer
var banner_text: Label

func setup(owner_node,model:="") -> void:
	host = owner_node
	add_child(sounds)
	mirrored = host.get("left_handed") == true
	var options:Dictionary = host.data.get("lab",{})
	scene = clampi(int(options.get("scene",0)),0,Track.SCENES.size()-1)
	lane = clampi(int(options.get("lane",0)),0,Track.LANES.size()-1)
	payload = clampi(int(options.get("payload",0)),0,40)
	grade = clampi(int(options.get("grade",12)),0,32)
	records = options.get("records",{})
	best = options.get("best",{})
	trial_car = model
	parts = host.data.parts if trial_car.is_empty() else Bricks.presets()[trial_car]
	stats = analyze(parts)
	rules = host.rules()
	_create_stage()
	_controls()
	_reset()
	resized.connect(_layout)
	_layout()

func round_active() -> bool:
	return running

func cancel_tool() -> bool:
	if ghost:
		_toggle_diagnostic()
		return true
	if not running: return false
	_play(driver)
	var box:VBoxContainer=host.popup("结束这次试车？",550)
	box.add_child(UI.label("本次行驶进度会清零，作品、路面设置和已有纪录会保留。",18))
	var row:=UI.hbox(12)
	box.add_child(row)
	_button(row,"继续试车",func(): host.close_dialog(); _play(driver),"primary",54,19)
	_button(row,"结束并返回",host.return_page,"soft",54,19)
	return true

# The route carries trial_car. Save only the data needed to reconstruct the
# view and resume a paused drive, never a live simulation or camera node.
func nav_state() -> Dictionary:
	return {"car":trial_car,"parts":hash(parts),"program":hash(host.data.program),
		"scene":scene,"lane":lane,"grade":grade,"payload":payload,
		"yaw":yaw,"elevation":elevation,"frame_size":frame_size,
		"ghost":ghost,"inspected_index":inspected_index,
		"driver":driver,"started":running or elapsed>0.0,"ended":ended,
		"pos":pos,"heading":heading,"speed":speed,"elapsed":elapsed,
		"command_index":command_index,"remaining":remaining,"blocked":blocked,
		"turns":gear_turns.duplicate(),"banner":banner_text.text,"hint":hint_label.text}

func restore_nav(state:Dictionary) -> void:
	if state.car!=trial_car: return
	# The profile usually already has these settings. A second trial reached
	# through a different path can change them, but its records are retained.
	if scene!=state.scene or lane!=state.lane or grade!=state.grade or payload!=state.payload:
		scene=state.scene
		lane=state.lane
		grade=state.grade
		payload=state.payload
		slider.set_value_no_signal(grade)
		grade_label.text="%d°" % grade
		_add_cargo()
		_rebuild_course()
	if state.parts!=hash(parts): return
	yaw=state.yaw
	elevation=state.elevation
	frame_size=state.frame_size
	_camera_update()
	if state.ghost:
		_toggle_diagnostic()
		inspected_index=state.inspected_index
		_hint()
	if not state.started: return
	if state.driver=="code" and state.program!=hash(host.data.program): return
	driver=state.driver
	pos=state.pos
	heading=state.heading
	speed=state.speed
	elapsed=state.elapsed
	command_index=state.command_index
	remaining=state.remaining
	blocked=state.blocked
	gear_turns=state.turns
	for index in gear_nodes:
		Bricks.drive(gear_nodes[index],gear_turns[index])
	_update_position()
	if state.ended:
		_finish(state.banner,state.hint)
	else:
		_drive_controls()

func _layout() -> void:
	if not is_instance_valid(side): return
	UI.place(side,size.x-340 if mirrored else 20,20,320,size.y-40)
	var w := size.x-376.0
	var x := 20 if mirrored else 356
	UI.place(top,x,20,w,84)
	UI.place(footer,x,size.y-108,w,88)
	UI.place(buttons,20 if mirrored else size.x-80,126,60,262)
	UI.place(tips,x,size.y-183,w,57)
	UI.place(banner,x+w/2-195,122,390,62)
	_camera_update()

func _create_stage() -> void:
	var wrap := SubViewportContainer.new()
	add_child(wrap)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.stretch = true
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.gui_input.connect(_camera_event)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	wrap.add_child(viewport)
	stage = Node3D.new()
	viewport.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("c9eafb")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("eef7ff")
	env.environment.ambient_light_energy = 0.54
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-38,0)
	sun.light_energy = 0.47
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 128
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.06
	stage.add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.far = 240.0
	stage.add_child(camera)
	chassis = Node3D.new()
	stage.add_child(chassis)
	car = host.vehicle() if trial_car.is_empty() else host.vehicle(parts)
	chassis.add_child(car)
	var defs := Bricks.catalog()
	var span := 0.0
	if not stats.paths.is_empty():
		# A rotated assembly still rolls along the original tread axis.
		var drive_index:int = stats.paths[0].back()
		car.rotation.y = -int(parts[drive_index].r)*PI/2
	for i in mini(car.get_child_count(),parts.size()):
		var part:Dictionary = parts[i]
		var d:Dictionary = defs.get(part.kind,{})
		var part_center:Vector3 = car.get_child(i).position
		var top_y:float = part_center.y + float(d.get("h",0))*0.36
		car_height = maxf(car_height,top_y)
		var w:int = d.d if int(part.r)%2 else d.w
		var l:int = d.w if int(part.r)%2 else d.d
		span = maxf(span,maxf(absf(part_center.x)*2+w,absf(part_center.z)*2+l))
		if absf(part_center.x) < w*0.5+2.3 and absf(part_center.z) < l*0.5+2.3:
			roof = maxf(roof,top_y)
		if d.get("role","") in ROLLING:
			var center:Vector3 = car.transform * part_center
			var tread_span:float = d.d*0.5 - 1.7 if d.role=="track" else 0.0
			half_base = minf(10.0,maxf(half_base,absf(center.z)+tread_span))
		if d.get("role","") in ["track","wheel","gear","axle","motor"]:
			gear_nodes[i] = car.get_child(i)
			gear_turns[i] = 0.0
	home_size = clampf(maxf(car_height*2.8,span*1.95),36.0,190.0)
	frame_size = home_size
	chassis.add_child(inspector)
	inspector.hide()
	for wheel in stats.links:
		for link in stats.links[wheel]: driven[link] = true
	for path in stats.paths:
		for i in path: driven[i] = true
		_transmission(path)
	_build_track()
	_add_cargo()

func _part_center(i:int) -> Vector3:
	var d:Dictionary = Bricks.catalog()[parts[i].kind]
	return car.transform * car.get_child(i).position + Vector3.UP * float(d.h)*0.18

# Luminous links move over the exposed power path. They ignore depth so
# the flow through the core stays readable through either side of a wheel.
func _transmission(path:Array) -> void:
	var curve := Curve3D.new()
	for i in path:
		curve.add_point(_part_center(i))
	var material := StandardMaterial3D.new()
	material.no_depth_test = true
	material.render_priority = 5
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("75fcda")
	var mesh := SphereMesh.new()
	mesh.radius = 0.19
	mesh.height = 0.38
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = material
	for idx in 5:
		var dot := MeshInstance3D.new()
		dot.mesh = mesh
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inspector.add_child(dot)
		inspection_paths.append([curve, dot, idx*0.2])

func _process(delta:float) -> void:
	if not ghost or inspection_paths.is_empty(): return
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	inspection_time = fposmod(inspection_time+delta*(0.62 if running else 0.24),1.0)
	for data in inspection_paths:
		var curve:Curve3D = data[0]
		data[1].position = curve.sample_baked(curve.get_baked_length()*fposmod(inspection_time + data[2],1.0))
	if inspected_index >= 0 and running: _hint()

func _inspect(screen_pos:Vector2) -> void:
	var nearest := 94.0
	inspected_index = -1
	for i in car.get_child_count():
		if not car.get_child(i).visible or i>=parts.size(): continue
		var pixel := camera.unproject_position(chassis.to_global(_part_center(i)))
		var dist := pixel.distance_to(screen_pos * Vector2(viewport.size) / size)
		if dist < nearest:
			nearest = dist
			inspected_index = i
	_hint()

func _add_cargo() -> void:
	if is_instance_valid(cargo): cargo.queue_free()
	cargo = Track.freight(payload)
	cargo.position.y = roof
	chassis.add_child(cargo)

func _build_track() -> void:
	if is_instance_valid(track): track.queue_free()
	track = Track.create(lane,grade,scene)
	stage.add_child(track)

func _camera_update() -> void:
	if not is_instance_valid(camera): return
	var aim:Vector3 = chassis.position + Vector3(0,car_height*0.32,1.0)
	var offset := Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
	var right := Vector3(cos(yaw),0,-sin(yaw))
	aim -= right * frame_size * (-164.0 if mirrored else 164.0)/maxf(size.y,1.0)
	camera.position = aim + offset*90.0
	camera.look_at(aim)
	camera.size = frame_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _zoom(delta: float) -> void:
	frame_size = clampf(frame_size+delta,19,maxf(79,home_size+18))
	_camera_update()

func _camera_event(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			drag = e.pressed
			if drag: press_origin = e.position
			elif ghost and press_origin.distance_to(e.position)<9: _inspect(e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(-3 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 3)
	elif e is InputEventMouseMotion and drag and fingers.size()<2 and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		yaw -= e.relative.x * 0.008
		elevation = clampf(elevation+e.relative.y*0.006,0.18,1.47)
		_camera_update()
	elif e is InputEventScreenTouch:
		if e.pressed: fingers[e.index] = e.position
		else: fingers.erase(e.index)
		pinch = 0.0
	elif e is InputEventScreenDrag:
		fingers[e.index] = e.position
		if fingers.size()==2:
			var pair := fingers.values()
			var dist:float = pair[0].distance_to(pair[1])
			if pinch > 0: _zoom((pinch-dist)*0.08)
			pinch = dist

func _box(parent:Control,vertical:bool,sep:int) -> BoxContainer:
	var b:BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	parent.add_child(b)
	b.add_theme_constant_override("separation",sep)
	return b

func _label(parent:Control, title:String, px:int=18, color:String="213453", bold:bool=false) -> Label:
	var l := UI.label(title,px,color,bold)
	parent.add_child(l)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _button(parent:Control, title:String, cb:Callable, style:String="white", h:int=52, px:int=19) -> Button:
	var b := UI.btn(title,cb,style,px)
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

func _panel(bg:String="ffffff",p:int=16) -> PanelContainer:
	var card := UI.panel(bg,p,20)
	add_child(card)
	return card

func _spacer(parent:Control) -> void:
	var pad := Control.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(pad)

func _metric(parent:Control,title:String,number:String) -> Label:
	var col := _box(parent,true,0)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(col,title,15,"698298")
	return _label(col,number,23,"213453",true)

func _controls() -> void:
	side = _panel("ffffff",20)
	var v := _box(side,true,8)
	var title := _box(v,false,6)
	var car_name:=_label(title,host.data.get("title","当前作品") if trial_car.is_empty() else "试驾 · "+trial_car,22,"213453",true)
	car_name.size_flags_horizontal=SIZE_EXPAND_FILL
	car_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	car_name.tooltip_text=car_name.text
	_label(title,("已通电" if stats.speed>0 else "待检查"),17,("0a986a" if stats.speed>0 else "e76920"),true)
	var stats_box := UI.panel("edf5ff",13,14)
	v.add_child(stats_box)
	var details := _box(stats_box,false,12)
	mass_label = _metric(details,"总质量 / kg","")
	ratio_label = _metric(details,"传动比","%.2f : 1" % stats.ratio)
	scene_button = _button(v,"",_choose_scene,"primary",49,18)
	scene_button.icon = UI.icon("map",22)
	for i in 2:
		var row := _box(v,false,7)
		for j in 3:
			var n := i*3+j
			var btn := _button(row,["铺装","沙地","泥地","碎石","雪地","木板"][n],_terrain.bind(n),"soft",48,18)
			terrain_buttons.append(btn)
	var grade_row := _box(v,false,8)
	_label(grade_row,"坡度",19,"213453",true)
	_spacer(grade_row)
	grade_label = _label(grade_row,"%d°" % grade,21,"2867f6",true)
	slider = HSlider.new()
	slider.max_value = 32
	slider.step = 2
	slider.value = grade
	slider.custom_minimum_size.y = 42
	slider.add_theme_stylebox_override("slider",UI.pad(UI.box("e4edf6",5),5))
	for key in ["grabber_area","grabber_area_highlight"]:
		slider.add_theme_stylebox_override(key,UI.pad(UI.box("2867f6",5),5))
	var thumb := Image.new()
	thumb.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30"><circle cx="15" cy="15" r="14" fill="#2867f6"/><circle cx="15" cy="15" r="8" fill="white"/></svg>')
	for key in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(key,ImageTexture.create_from_image(thumb))
	slider.value_changed.connect(func(n):
		grade = int(n)
		grade_label.text = "%d°" % grade
		_rebuild_course.call_deferred()
	)
	v.add_child(slider)
	_label(v,"附加载荷",19,"213453",true)
	var stepper := _box(v,false,4)
	_button(stepper,"−",_load_change.bind(-5),"soft",50,23)
	load_label = _label(stepper,"0 kg",19,"213453",true)
	load_label.custom_minimum_size.x = 110
	load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(stepper,"+",_load_change.bind(5),"soft",50,23)
	_spacer(v)
	var note := UI.panel("e8f9f1" if stats.speed>0 else "fff3df",12,14)
	v.add_child(note)
	var message := _box(note,true,4)
	_label(message,"动力诊断",17,"167357" if stats.speed>0 else "b15415",true)
	var diagnosis := _label(message,stats.reason,16,"364e64")
	diagnosis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnosis.custom_minimum_size = Vector2(240,50)
	diagnostic = _button(v,"查看传动路径",_toggle_diagnostic,"soft",50,18)
	diagnostic.icon = UI.icon("eye")
	var workshop := _box(v,false,5)
	_button(workshop,"换车",_choose_car,"soft",50,18).icon = UI.icon("rotate",21)
	_button(workshop,"工坊改装" if trial_car.is_empty() else "带回工坊",_edit_car,"white",50,18).icon = UI.icon("build",21)
	top = _panel("ffffff",13)
	var line := _box(top,false,16)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var progress := _box(line,true,6)
	progress.size_flags_horizontal = SIZE_EXPAND_FILL
	progress.size_flags_stretch_ratio = 2.0
	distance_label = _label(progress,"",18,"213453",true)
	guide = ProgressBar.new()
	guide.custom_minimum_size = Vector2(185,14)
	guide.show_percentage = false
	guide.max_value = Track.END
	guide.add_theme_stylebox_override("background",UI.box("e8eef5",8))
	guide.add_theme_stylebox_override("fill",UI.box("2867f6",8))
	progress.add_child(guide)
	speed_label = _metric(line,"车速 / 格每秒","0.0")
	slope_label = _metric(line,"当前坡度","0°")
	timer_label = _metric(line,"用时 / 秒","0.0")
	mode_label = _metric(line,"运行状态","待出发")
	var courses := UI.action("map",host.go.bind("trialmap"),"地图试车","soft",22,19)
	courses.custom_minimum_size = Vector2(146,54)
	courses.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(courses)
	footer = _panel("ffffff",13)
	var row := _box(footer,false,10)
	_button(row,"重置",_reset,"soft",59,20).icon = UI.icon("rotate")
	for signum in [-1,1]:
		var turn := _button(row,"左转" if signum<0 else "右转",func(): pass,"white",59,20)
		turn.icon = UI.icon("back" if signum < 0 else "next")
		turn.button_down.connect(_steer.bind(signum))
		turn.button_up.connect(_steer.bind(0))
	program_btn = _button(row,"运行程序",_play.bind("code"),"primary",59,20)
	program_btn.icon = UI.icon("code")
	program_btn.size_flags_stretch_ratio = 1.45
	start = _button(row,"开始试车",_play.bind("auto"),"orange",59,20)
	start.icon = UI.icon("play")
	start.size_flags_stretch_ratio = 1.45
	buttons = VBoxContainer.new()
	add_child(buttons)
	buttons.add_theme_constant_override("separation",10)
	_button(buttons,"+",_zoom.bind(-4),"white",56,28)
	_button(buttons,"−",_zoom.bind(4),"white",56,28)
	_button(buttons,"正视",func():
		yaw = -0.99
		elevation = 0.52
		frame_size = home_size
		_camera_update()
	,"white",56,16)
	tips = _panel("213453",12)
	hint_label = _label(tips,"",18,"ffffff")
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner = _panel("ffffff",12)
	banner_text = _label(banner,"",22,"2867f6",true)
	banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.hide()

func _choose_car() -> void:
	var col:VBoxContainer=host.popup("选择试车模型")
	var head:=col.get_child(0)
	var own:=UI.action("build",host.go.bind("lab"),"试我的作品","soft")
	head.add_child(own)
	head.move_child(own,-2)
	_label(col,"换车保留路况和载荷。只有点「带回工坊」才会换掉当前作品，原作品会存入作品库。",18,"526e8a")
	Catalog.models(col,func(title:String,_parts:Array):host.go("lab",title),"cars")

func _edit_car() -> void:
	if trial_car.is_empty():host.go("build")
	else:host.new_work(trial_car,parts)

func _choose_scene() -> void:
	var col:VBoxContainer=host.popup("选择试车场景")
	_label(col,"切换场景会从起点重新出发，使用推荐路面和坡度。保留当前载荷 %d kg。"%payload,18,"526e8a")
	var choices:=Catalog.grid(col,3,16)
	for i in Track.SCENES.size():
		var setting:="%s    ·    %d°    ·    %s"%[Track.LANES[DEFAULT_LANES[i]],DEFAULT_GRADES[i],
			["单坡","直线测速","连续三坡","两段爬升","平桥长跨","起伏山路"][i]]
		Catalog.card(choices,Track.SCENES[i],setting,Catalog.preview(Catalog.ROAD_ART,i),
			_set_scene.bind(i),Vector2(294,224),"edf5ff",i==scene)

func _set_scene(index:int) -> void:
	if host.has_method("close_dialog"): host.close_dialog()
	scene = index
	lane = DEFAULT_LANES[index]
	grade = DEFAULT_GRADES[index]
	slider.set_value_no_signal(grade)
	grade_label.text = "%d°" % grade
	_rebuild_course()

func _terrain(n:int) -> void:
	lane = n
	_rebuild_course()

func _record_key() -> String:
	# Preserve existing classic-course best times.
	var conditions := "%d-%d-%d" % [lane,grade,payload]
	return conditions if scene==0 else "s%d-%s" % [scene,conditions]

func _save_settings() -> void:
	host.data.lab = {"scene":scene,"grade":grade,"lane":lane,"payload":payload,"records":records,"best":best}
	if host.has_method("save"): host.save()

func _rebuild_course() -> void:
	_save_settings()
	_build_track()
	_reset()

func _load_change(offset:int) -> void:
	payload = clampi(payload + offset, 0, 40)
	_save_settings()
	_add_cargo()
	_reset()

func _toggle_diagnostic() -> void:
	ghost = not ghost
	inspector.visible = ghost
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	inspected_index = -1
	diagnostic.text = "显示完整车身" if ghost else "查看传动路径"
	var catalog := Bricks.catalog()
	for i in mini(car.get_child_count(),parts.size()):
		var d:Dictionary = catalog.get(parts[i].kind,{})
		car.get_child(i).visible = not ghost or driven.has(i) or d.get("role","") in AXIAL+["battery","controller"]
	cargo.visible = not ghost
	_hint()

func _hint() -> void:
	if ghost:
		if inspected_index>=0:
			var d:Dictionary = Bricks.catalog()[parts[inspected_index].kind]
			var state := "已接入" if driven.has(inspected_index) else "未参与传动"
			if d.role=="controller": state = "自动控制"
			var speed_text := ""
			if gear_nodes.has(inspected_index):
				var rpm:float = revolutions.get(inspected_index,0.0) if running else 0.0
				speed_text = "     ·     转速  %.1f 转/分" % absf(rpm)
			hint_label.text = "%s     ·     %s%s     ·     轻点其他零件查看状态" % [d.name,state,speed_text]
		else:
			hint_label.text = "%d 块电池    →    %d 台电机    →    %d / %d 个驱动件连接     ·     轻点零件查看状态" % [stats.cells,stats.motors,stats.connected,stats.drives]
	elif stats.speed <= 0:
		hint_label.text = stats.reason
	elif driver=="auto" and running:
		var previous:String = "上次 %.1f 秒" % records[_record_key()] if records.has(_record_key()) else Track.LANES[lane]
		hint_label.text = "按住左转或右转改变方向    ·    最大坡度 %d°    ·    %s" % [grade,previous]
	elif driver == "code" and running:
		hint_label.text = "程序试车    ·    第 %d 条指令    ·    左电机 %d%%    右电机 %d%%" % [command_index+1,_command().left*100,_command().right*100]
	else:
		hint_label.text = QUESTIONS[scene]+"    ·    拖动画面旋转视角"

func _reset() -> void:
	sounds.stop_drive()
	var was_running:=running
	running = false
	if was_running and host.has_method("refresh_header"): host.refresh_header()
	ended = false
	driver = "auto"
	steering = 0
	speed = 0.0
	climb = 0.0
	elapsed = 0.0
	blocked = 0.0
	heading = 0.0
	pos = Vector2.ZERO
	command_index = 0
	remaining = -1.0
	banner.hide()
	for i in gear_nodes:
		gear_turns[i] = 0.0
		Bricks.drive(gear_nodes[i],0.0)
	scene_button.text = "换场景   ·   "+Track.SCENES[scene]
	for i in terrain_buttons.size():
		var btn:Button = terrain_buttons[i]
		btn.add_theme_stylebox_override("normal", UI.box("2867f6" if i==lane else "edf5ff",14))
		btn.add_theme_color_override("font_color",Color.WHITE if i==lane else Color("2867f6"))
	mode_label.text = "待出发" if stats.speed>0 else "未就绪"
	start.text = "开始试车"
	program_btn.text = "运行程序"
	mass_label.text = "%.1f" % (stats.mass + payload)
	load_label.text = "%d kg" % payload
	cargo.visible = not ghost
	_hint()
	_update_position()

func _steer(dir:int) -> void:
	steering = dir
	if dir and (not running or driver!="auto"): host.toast("开始试车后，长按转向。")

func _play(mode:String) -> void:
	if stats.speed <= 0:
		host.toast(stats.reason)
		return
	if mode=="code":
		rules = host.rules()
		if rules.get("error","")!="":
			host.toast("程序需要调整，请在编程中心检查指令。")
			return
	if ended or mode != driver: _reset()
	if host.has_method("earn"): host.earn("lab")
	driver = mode
	running = not running
	if not running:
		sounds.stop_drive()
	elif host.get("vault") and not host.vault.store.get("sound",false):
		host.toast("音效已关闭，可在家长设置中开启")
	_drive_controls()
	if host.has_method("refresh_header"): host.refresh_header()

func _drive_controls() -> void:
	if driver=="code":
		program_btn.text = "暂停程序" if running else "继续程序"
	else:
		start.text = "暂停试车" if running else "继续试车"
	mode_label.text = ("程序中" if driver=="code" else "试车中") if running else "已暂停"
	_hint()

func _finish(message:String, explanation:String) -> void:
	sounds.stop_drive()
	running = false
	if host.has_method("refresh_header"): host.refresh_header()
	ended = true
	banner_text.text = message
	banner.show()
	mode_label.text = "已结束"
	hint_label.text = explanation
	speed = 0
	speed_label.text = "0.0"
	start.text = "再试一次"
	program_btn.text = "运行程序"

func _command() -> Dictionary:
	if driver=="auto": return {"op":"move","n":10000,"left":1.0,"right":1.0,"pace":1.0}
	if rules.commands.is_empty():
		return {"op":"move","n":10000,"left":rules.left,"right":rules.right,"pace":rules.pace}
	return rules.commands[command_index]

func _physics_process(delta: float) -> void:
	if not running: return
	if is_instance_valid(host.get("dialog")):
		sounds.stop_drive()
		return
	var cmd := _command()
	if remaining < 0.0:
		blocked = 0.0
		remaining = absf(cmd.n)
		_hint()
	elapsed += delta
	var old_pos := pos
	var left:float = cmd.left
	var right:float = cmd.right
	var center := (left+right)*0.5
	var rotation_rate := (right-left)*1.25
	if driver=="auto":
		rotation_rate = steering * 1.38
	elif cmd.op=="wait":
		center = 0
		rotation_rate = 0
	elif cmd.op=="turn":
		center = 0
		rotation_rate = signf(cmd.n)*1.5*maxf(absf(left),absf(right))
	elif cmd.n<0:
		center *= -1
	var tilt := atan(Track.grade_at(pos.y,grade,scene)) * cos(heading)
	var total_mass:float = stats.mass + payload
	var friction := float(GRIP[lane])
	var rolling_drag := float(DRAG[lane])
	var torque:float = stats.power * stats.ratio * 12.6 / maxf(5.0,total_mass)
	var traction:float = stats.grip*friction*0.74
	demand = maxf(0.02,rolling_drag+sin(tilt)*signf(center))
	var slipping := traction < demand and torque > traction
	var stalled := torque < demand and not slipping
	var pace:float = cmd.pace
	var omega:float = rotation_rate*delta*pace
	if cmd.op=="turn": omega = signf(omega)*minf(absf(omega),deg_to_rad(remaining))
	heading += omega
	var max_speed:float = 14.0*stats.speed*friction*pace*sqrt(stats.mass/maxf(0.05,total_mass))
	var drive_factor := clampf(1.15 - demand*0.7/maxf(0.01,torque),0.1,1.0)
	var target_speed:float = 0 if stalled or slipping else center*max_speed*drive_factor
	if cmd.op=="move":
		speed = move_toward(speed,target_speed,delta*26.0)
	else:
		speed = 0
	var distance := signf(speed)*minf(absf(speed*delta),remaining)
	pos += Vector2(sin(heading),cos(heading)*cos(tilt))*distance
	# Use the driven contact speed so spinning in place or slipping still
	# revs the motor, even when the chassis is not moving forward.
	var wheel_speed := 0.0
	for i in gear_nodes:
		var d:Dictionary = Bricks.catalog()[parts[i].kind]
		if not stats.spins.has(i) and d.role not in ROLLING: continue
		var node:Node3D = gear_nodes[i]
		var spin := distance if not slipping or not stats.spins.has(i) else max_speed*delta*signf(center)
		spin -= (car.transform*node.position).x*omega
		if stats.spins.has(i) and d.role in ROLLING:
			wheel_speed = maxf(wheel_speed,absf(spin)/delta)
		var radius:float = float(d.h)*0.18 if d.role=="wheel" else 1.75
		var gain:float = 1.0 if d.role in ROLLING else float(stats.spins.get(i,1.0))*stats.ratio
		if cos(car.rotation.y+node.rotation.y)<0.0: gain *= -1
		var cycle := spin/(TAU*radius)*gain
		gear_turns[i] += cycle
		revolutions[i] = cycle*60.0/delta
		Bricks.drive(node,gear_turns[i])
	if host.get("vault") and host.vault.store.get("sound",false):
		# The lab's base speed is 14 studs/s, equivalent to 3.2 map cells/s.
		var effort := payload/40.0 + maxf(0.0,sin(tilt)*signf(center))
		sounds.drive(stats.track,LANE_SOUNDS[lane],wheel_speed*3.2/14.0,effort)
	else:
		sounds.stop_drive()
	if cmd.op=="wait": remaining -= delta
	elif cmd.op=="turn": remaining -= absf(rad_to_deg(omega))
	else: remaining -= absf(distance)
	_update_position()
	if pos.y >= Track.END:
		var report := "%s   ·   %s   ·   %d°    试试换车或加重载荷。" % [Track.SCENES[scene],Track.LANES[lane],grade]
		if driver=="auto":
			if records.has(_record_key()):
				var previous:float = records[_record_key()]
				var diff := previous-elapsed
				report = "相同路况、载荷，上次 %.1f 秒    ·    %s" % [previous,"与上次持平" if absf(diff)<0.05 else ("快了 %.1f 秒" % diff if diff>0 else "慢了 %.1f 秒" % -diff)]
			records[_record_key()] = elapsed
			best[_record_key()] = minf(elapsed,best.get(_record_key(),elapsed))
			report += "    ·    最快 %.1f 秒" % best[_record_key()]
			_save_settings()
		_finish("完成试车    %.1f 秒" % elapsed,report)
		return
	if absf(pos.x)>14 or pos.y < -13:
		_finish("离开跑道","调整左右电机转速或转弯角度，再试一次。")
		return
	if remaining<=0.0001:
		command_index += 1
		remaining = -1.0
		if command_index>=rules.commands.size():
			_finish("程序运行完毕","完成 %d 条运动指令，共用时 %.1f 秒。" % [command_index,elapsed])
		return
	if cmd.op != "wait" and old_pos.distance_to(pos)<0.001 and (cmd.op!="turn" or absf(omega)<0.000001):
		blocked += delta
	else: blocked = 0.0
	if blocked > 1.0:
		if absf(center*pace)<0.001:
			_finish("电机停止前进","检查程序里的左右电机转速与运行速度。")
		elif slipping:
			_finish("抓地力不足","履带或车轮正在打滑。试试换履带、降低坡度或选择更坚实的路面。")
		else:
			_finish("电机负载过大","试试用小齿轮带动大齿轮，或降低载荷与坡度。")
	elif elapsed > 120:
		_finish("本次测试结束","已达到两分钟试车上限。")

func _update_position() -> void:
	climb = atan(Track.grade_at(pos.y,grade,scene))
	# The vehicle bridges the foot of a slope but balances on the crest.
	# Keep the loaded chassis above both wheel contacts on a grade change.
	var extent := half_base*cos(climb)
	var floor_y := Track.height_at(pos.y,grade,scene)
	var axle_y := (Track.height_at(pos.y+extent,grade,scene)+Track.height_at(pos.y-extent,grade,scene))*0.5
	chassis.position = Vector3(pos.x,maxf(floor_y,axle_y)+0.06,pos.y)
	chassis.basis = Basis(Vector3.RIGHT,-climb)*Basis(Vector3.UP,heading)
	speed_label.text = "%.1f" % absf(speed)
	timer_label.text = "%.1f" % elapsed
	slope_label.text = "%.0f°" % rad_to_deg(climb)
	guide.value = pos.y
	distance_label.text = "试车进度     %d / %d 格" % [roundi(pos.y),Track.END]
	_camera_update()

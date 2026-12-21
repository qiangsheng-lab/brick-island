extends RefCounted
## Modal for the standard track. The preview and all its resources belong to the
## dialog so dismissing it (including Android Back) discards the partial build.
const UI = preload("res://shared/ui/ui.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const GROUPS = ["主动轮", "导向轮", "支重轮 × 3"]
const TIPS = [
	"点左侧的主动轮，它负责带动整条履带。",
	"装上右侧的导向轮，让履带绕回去。",
	"装上中间的三个支重轮，分担车身的重量。",
	"点橙色履带片逐片扣上，首尾相接就能试转。",
]

var preview: TrackView
var wheels: Array[Button] = []
var link_actions: Array[Button] = []
var count: Label
var progress: ProgressBar
var tip: Label
var auto: Button
var reverse: Button
var pause: Button
var accept: Button

func open(host, callback: Callable) -> void:
	var v: VBoxContainer = host.popup("履带组装台", 820)
	wheels.clear()
	link_actions.clear()
	preview = TrackView.new()
	preview.custom_minimum_size = Vector2(764, 292)
	v.add_child(preview)
	preview.wheel_selected.connect(_wheel)
	preview.link_selected.connect(_add_links.bind(1))
	tip = UI.label("", 18, "355677")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(tip, 0, 244, 764, 36)
	preview.add_child(tip)

	var row := _row(v, "轮组")
	for i in GROUPS.size():
		var b := UI.action("plus", _wheel.bind(i), GROUPS[i], "soft", 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		wheels.append(b)

	row = _row(v, "履带片")
	var meter := UI.vbox(6)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(meter)
	count = UI.label("", 18, UI.NAVY, true)
	meter.add_child(count)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = Bricks.LINKS
	progress.custom_minimum_size.y = 9
	progress.add_theme_stylebox_override("background", UI.box("e2eaf5", 5))
	progress.add_theme_stylebox_override("fill", UI.box(UI.BLUE, 5))
	meter.add_child(progress)
	for n in [-1, 1, 5]:
		var b := UI.action("minus" if n < 0 else "plus", _add_links.bind(n), "%d 片" % absi(n), "soft", 20)
		b.custom_minimum_size.x = 110
		row.add_child(b)
		link_actions.append(b)
	auto = UI.action("bolt", _complete, "一键组装", "primary", 21)
	auto.custom_minimum_size.x = 143
	row.add_child(auto)

	var bottom := UI.hbox(10)
	bottom.custom_minimum_size.y = 58
	v.add_child(bottom)
	bottom.add_child(UI.action("undo", _reset, "重新组装", "flat", 22))
	bottom.add_child(UI.spacer())
	reverse = UI.action("flip", _reverse, "反转", "soft", 22)
	pause = UI.action("play", _pause, "暂停", "soft", 22)
	reverse.custom_minimum_size.x = 115
	pause.custom_minimum_size.x = 115
	bottom.add_child(reverse)
	bottom.add_child(pause)
	accept = UI.action("next", _accept.bind(host, callback), "", "orange", 22)
	accept.custom_minimum_size.x = 204
	accept.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(accept)
	_refresh()

func _row(v: VBoxContainer, title: String) -> HBoxContainer:
	var row := UI.hbox(10)
	row.custom_minimum_size.y = 55
	v.add_child(row)
	var label := UI.label(title, 20, UI.NAVY, true)
	label.custom_minimum_size.x = 74
	row.add_child(label)
	return row

func _accept(host, callback: Callable) -> void:
	host.close_dialog()
	if callback.is_valid():
		callback.call()

func _wheel(i: int) -> void:
	if preview.links > 0: return
	preview.fitted[i] = not preview.fitted[i]
	_refresh()

func _add_links(n: int) -> void:
	if preview.fitted.has(false): return
	preview.links = clampi(preview.links + n, 0, Bricks.LINKS)
	_refresh()

func _reset() -> void:
	preview.fitted.fill(false)
	preview.links = 0
	_refresh()

func _complete() -> void:
	preview.fitted.fill(true)
	preview.links = Bricks.LINKS
	_refresh()

func _reverse() -> void:
	preview.direction *= -1
	preview.set_motion(true)
	_update_drive()

func _pause() -> void:
	preview.set_motion(not preview.is_processing())
	_update_drive()

func _update_drive() -> void:
	var moving := preview.is_processing()
	reverse.text = "反转" if preview.direction > 0 else "正转"
	pause.text = "暂停" if moving else "试转"
	pause.icon = null if moving else UI.icon("play", 20)
	tip.text = "履带已闭合，观察橙色履带片是怎样绕过两端的。" if moving else "试转已暂停。点「试转」继续，也可以换个方向。"

func _refresh() -> void:
	var missing := preview.fitted.find(false)
	var ready := missing < 0
	var done := preview.links == Bricks.LINKS
	for i in wheels.size():
		var b := wheels[i]
		var fitted := preview.fitted[i]
		UI.skin(b, "dark" if fitted else ("primary" if i == missing else "soft"))
		b.icon = UI.icon("ok" if fitted else "plus", 21)
		b.disabled = preview.links > 0
		if b.disabled:
			b.add_theme_stylebox_override("disabled", UI.pad(UI.box("e4f8f0", 13), 10))
			b.add_theme_color_override("font_disabled_color", Color("12845f"))
			b.add_theme_color_override("icon_disabled_color", Color("12845f"))
	count.text = "%d / %d 片" % [preview.links, Bricks.LINKS]
	progress.value = preview.links
	link_actions[0].disabled = preview.links == 0
	link_actions[1].disabled = not ready or done
	link_actions[2].disabled = not ready or done
	auto.text = "已闭合" if done else ("自动补齐" if ready else "一键组装")
	auto.icon = UI.icon("ok" if done else "bolt", 21)
	auto.disabled = done
	reverse.visible = done
	pause.visible = done
	accept.text = "使用这条履带" if done else "直接使用整套"
	preview.update_parts()
	if done:
		_update_drive()
	else:
		tip.text = TIPS[3 if ready else missing]

class TrackView extends Control:
	signal wheel_selected(group: int)
	signal link_selected
	var fitted: Array[bool] = [false, false, false]
	var links := 0
	var direction := 1
	var turns := 0.0
	var track: Node3D
	var shoes: MultiMesh
	var guide: MultiMeshInstance3D
	var marker: MeshInstance3D
	var camera: Camera3D
	var rollers: Array[MeshInstance3D] = []
	var ghost := StandardMaterial3D.new()
	var pins := Control.new()
	var view := SubViewport.new()
	const FRAME := Vector2i(764, 248)

	func _ready() -> void:
		view.size = FRAME
		view.own_world_3d = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_2X
		add_child(view)
		var image := TextureRect.new()
		image.texture = view.get_texture()
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.size = FRAME
		add_child(image)
		pins.size = FRAME
		pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pins.draw.connect(_draw_targets)
		add_child(pins)
		var env := Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("eff7ff")
		env.ambient_light_energy = 0.75
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, -60, 0)
		sun.light_energy = 0.91
		view.add_child(sun)
		camera = Camera3D.new()
		camera.environment = env
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.size = 17.8
		view.add_child(camera)
		camera.look_at_from_position(Vector3(-20, 7.4, 5.2), Vector3(0, 1.8, 0))

		track = Bricks.make("track", Bricks.SUN)
		view.add_child(track)
		for node in track.get_children():
			if String(node.name).begins_with("Rotor"):
				rollers.append(node)
		ghost.albedo_color = Color("87a9c9")
		ghost.roughness = 0.8
		shoes = track.get_node("Shoes").multimesh
		# Keep the bounds valid across the first transition from zero links.
		shoes.custom_aabb = AABB(Vector3(-1, 0, -7), Vector3(2, 3.6, 14))
		# The guide is ordered backwards. Every real link hides its matching
		# guide instance, keeping the two meshes from intersecting.
		guide = MultiMeshInstance3D.new()
		guide.multimesh = MultiMesh.new()
		guide.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		guide.multimesh.mesh = shoes.mesh
		guide.multimesh.custom_aabb = shoes.custom_aabb
		guide.multimesh.instance_count = Bricks.LINKS
		for i in Bricks.LINKS:
			guide.multimesh.set_instance_transform(Bricks.LINKS - 1 - i, shoes.get_instance_transform(i))
		guide.material_override = ghost
		view.add_child(guide)
		marker = MeshInstance3D.new()
		marker.mesh = shoes.mesh
		var accent := StandardMaterial3D.new()
		accent.albedo_color = Color("ff7021")
		marker.material_override = accent
		view.add_child(marker)

	func _draw() -> void:
		draw_style_box(UI.box("ebf5ff", 18), Rect2(Vector2.ZERO, size))
		for x in range(22, 760, 24):
			for y in range(16, 245, 24):
				draw_circle(Vector2(x,y), 1.25, Color("c5dbf1"))
		draw_set_transform(Vector2(380, 201), 0.065, Vector2(1, 0.118))
		for i in 9:
			draw_circle(Vector2.ZERO, 281 - i*8, Color("143e6706"))
		draw_set_transform(Vector2.ZERO)

	func _group(node: Node3D) -> int:
		if absf(node.position.z) < Bricks.TREAD_SPAN * 0.49: return 2
		return 0 if node.position.z < 0 else 1

	func _draw_targets() -> void:
		var next := fitted.find(false)
		for wheel in rollers:
			var group := _group(wheel)
			if fitted[group]: continue
			var at := camera.unproject_position(wheel.position + Vector3.LEFT * 0.96)
			var bg := Color(UI.BLUE) if group == next else Color.WHITE
			var ink := Color.WHITE if group == next else Color(UI.BLUE)
			pins.draw_circle(at, 20, Color.WHITE, true, -1, true)
			pins.draw_circle(at, 17, bg, true, -1, true)
			for axis in [Vector2.RIGHT, Vector2.DOWN]:
				pins.draw_line(at - axis * 8, at + axis * 8, ink, 3, true)

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
		if not fitted.has(false):
			if links < Bricks.LINKS and event.position.distance_to(camera.unproject_position(marker.position)) < 48:
				link_selected.emit()
			return
		for wheel in rollers:
			var group := _group(wheel)
			var where := camera.unproject_position(wheel.position + Vector3.LEFT * 0.85)
			if not fitted[group] and event.position.distance_to(where) < (48 if group == 2 else 60):
				wheel_selected.emit(group)
				return

	func update_parts() -> void:
		var done := links == Bricks.LINKS
		turns = 0
		direction = 1
		for wheel in rollers:
			wheel.material_override = null if fitted[_group(wheel)] else ghost
		pins.queue_redraw()
		shoes.visible_instance_count = links
		guide.multimesh.visible_instance_count = Bricks.LINKS - links
		marker.visible = not fitted.has(false)
		Bricks.drive(track, turns)
		_mark(0 if done else links)
		set_motion(done)

	func set_motion(active: bool) -> void:
		set_process(active)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_ONCE

	func _mark(i: int) -> void:
		marker.transform = shoes.get_instance_transform(i).scaled_local(Vector3.ONE * 1.045)

	func _process(delta: float) -> void:
		turns += delta * 0.53 * direction
		Bricks.drive(track, turns)
		_mark(0)

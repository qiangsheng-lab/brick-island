extends Control
## One cold-start overlay. Textures live only as long as the cover.
const HOLD := 1.15
const FADE := 0.25
var _art: Texture2D
var _title: Texture2D
var _english: bool
var _elapsed := 0.0

func _init(locale: String):
	name = "LaunchScreen"
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_english = locale == "en"
	# Keep the same scene when Android hands off from the system splash.
	_art = load(ProjectSettings.get_setting("application/boot_splash/image"))
	_title = load("res://assets/launch/wordmark-en.svg" if _english else "res://assets/launch/wordmark-zh.svg")

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _input(event: InputEvent):
	if event is InputEventScreenTouch or event is InputEventMouseButton \
			or event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			queue_free()

func _process(delta: float):
	_elapsed += delta
	if _elapsed >= HOLD + FADE:
		queue_free()
		return
	modulate.a = 1.0 - smoothstep(HOLD, HOLD + FADE, _elapsed)
	queue_redraw()

func _draw():
	if size.x <= 0 or size.y <= 0:
		return
	var title_box := _draw_scene()
	draw_texture_rect(_title, title_box, false)
	# A few glints in the open sky, clear of the lettering.
	_glint(title_box, Vector2(.01 if _english else .085, .20), .040, .4)
	_glint(title_box, Vector2(.035, .105) if _english else Vector2(.055, .31), .019, 1.5)
	_glint(title_box, Vector2(.93, .19), .047, 2.8)
	_glint(title_box, Vector2(.98, .11), .019, 3.6)

func _draw_scene() -> Rect2:
	var art := _art.get_size()
	var lettering := _title.get_size()
	# Keep the sprout, treads and type inside the frame. In narrow windows
	# put the title above the driver and extend only the empty sky.
	if size.aspect() < 1.16:
		var w := clampf(.94 * size.y, size.x, 1.7 * size.x)
		var h := w / art.aspect()
		var pos := Vector2(maxf(size.x - w, size.x * .5 - .65 * w), size.y - h)
		var sky := pos.y + .12 * h
		draw_texture_rect_region(_art, Rect2(pos.x, 0, w, sky), Rect2(0, 0, art.x, .12 * art.y))
		draw_texture_rect_region(_art, Rect2(pos.x, sky, w, h * .88), Rect2(0, .12 * art.y, art.x, art.y * .88))
		var room := pos.y + .16 * h
		var title_size := lettering * minf(.78 * size.x / lettering.x, .82 * room / lettering.y)
		return Rect2((Vector2(size.x, room) - title_size) * .5, title_size)

	var width := clampf(size.x, size.y * art.aspect(), 2.0 * size.y)
	var height := width / art.aspect()
	var y := (size.y - height) * .5
	var extra := maxf(0, size.x - width)
	if extra > 0:
		# Phones wider than 2:1 need more sky on the left. Keep the rover
		# at its original proportions instead of clipping the top and base.
		var split := width * .3
		draw_texture_rect_region(_art, Rect2(0, y, split + extra, height), Rect2(0, 0, art.x * .3, art.y))
		draw_texture_rect_region(_art, Rect2(split + extra, y, width - split, height), Rect2(art.x * .3, 0, art.x * .7, art.y))
	else:
		draw_texture_rect(_art, Rect2(0, y, width, height), false)
	var span := minf(size.x * .46, width * .41 + extra)
	var title_size := lettering * minf(.91 * span / lettering.x, .63 * size.y / lettering.y)
	return Rect2(Vector2(span * .51, size.y * .455) - title_size * .5, title_size)

func _glint(box: Rect2, anchor: Vector2, radius: float, phase: float):
	var center := box.position + box.size * anchor
	var extent := radius * box.size.x * (.84 + .16 * sin(_elapsed * 5.0 + phase))
	var points := PackedVector2Array()
	for i in 8:
		points.append(center + Vector2.from_angle(i * TAU / 8) * extent * (1.0 if i % 2 == 0 else .32))
	draw_colored_polygon(points, Color.WHITE)
	points.append(points[0])
	draw_polyline(points, Color.WHITE, 1.0, true)

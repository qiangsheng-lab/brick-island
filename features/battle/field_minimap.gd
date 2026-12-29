extends Control
## North-up overview of the board currently rendered, including in replays.
## The map only moves the camera. It never sends a placement or squad order.
const UI = preload("res://shared/ui/ui.gd")
const Fields = preload("res://core/maps/armor_fields.gd")
const Modes = preload("res://core/simulation/game_modes.gd")
const LAND = [
	"299bce","90cc76","f5d080","ded2bc","eff8ff","ab7253","ce7743","99cb68",
	"218059","788b9f","8394ac","b85b44","fadda3","a17c61","e1a937","945541",
	"53d3c5","8c99a3","a3eaff"]
const TEAMS = [Color("1662f7"), Color("f14832")]
const GOLD = Color("ffcd27")
const INK = Color("142e54")
const SIDE := 148
var page
var stage
var _terrain: ImageTexture
var _last_tick := -1
var _last_view := Transform3D.IDENTITY
var _last_span := 0.0
var _finger := -1

func setup(controller):
	page = controller
	stage = page.stage
	name = "FieldMinimap"
	custom_minimum_size = Vector2.ONE * SIDE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "点小地图定位，拖动切换战线"
	_terrain = terrain(stage.board)

static func terrain(data: Dictionary) -> ImageTexture:
	var n: int = data.n
	var image := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var colors := LAND.map(func(code): return Color(code))
	for i in data.tiles.size():
		var tile := int(data.tiles[i])
		var tint: Color = colors[tile % 20] if tile % 20 < colors.size() else INK
		image.set_pixel(i % n, i / n, tint.darkened(.052 * (tile / 20)))
	return ImageTexture.create_from_image(image)

func _process(_delta: float):
	var tick: int = page.sim.ticks if page.sim != null else 0
	if tick == _last_tick and stage.cam.transform == _last_view and stage.cam.size == _last_span:
		return
	_last_tick = tick
	_last_view = stage.cam.transform
	_last_span = stage.cam.size
	queue_redraw()

func _point(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z) + Vector2.ONE * .5) * size / stage.n

func _objective(at: Vector2, tint: Color):
	var diamond := PackedVector2Array([at+Vector2.UP*7, at+Vector2.RIGHT*7,
		at+Vector2.DOWN*7, at+Vector2.LEFT*7, at+Vector2.UP*7])
	draw_colored_polygon(diamond, tint)
	draw_polyline(diamond, INK, 2, true)

func _draw():
	if not _terrain: return
	var rect := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_terrain, rect, false)
	for side in 2:
		var base := _point(stage.cell(stage.board.marks[side]))
		draw_rect(Rect2(base - Vector2.ONE*6, Vector2.ONE*12), Color.WHITE)
		draw_rect(Rect2(base - Vector2.ONE*5, Vector2.ONE*10), TEAMS[side])
	if stage.armor_marks:
		var lanes := Fields.lanes(stage.n)
		for i in lanes.size():
			var owner: int = page.sim.owners[i] if page.sim != null else -1
			var at := _point(Vector3((stage.n-1)*.5, 0, lanes[i]))
			_objective(at, GOLD if owner == -1 else TEAMS[owner])
	elif stage.board.mode != Modes.Id.DEFENSE:
		var tint:=GOLD
		if page.sim!=null and stage.board.has("flags") and stage.board.flags.size()==1 and page.sim.owners[0]>=0:
			tint=TEAMS[page.sim.owners[0]]
		_objective(_point(stage.cell(stage.board.marks[2])), tint)
	if stage.board.has("posts") and stage.board.has("mines"):
		for mine in stage.board.mines:
			var pt:=_point(stage.cell(mine))
			draw_rect(Rect2(pt-Vector2.ONE*4,Vector2.ONE*8),INK)
			draw_rect(Rect2(pt-Vector2.ONE*3,Vector2.ONE*6),Color("ff9535"))
		for i in stage.board.posts.size():
			var owner:int=page.sim.post_owners[i] if page.sim!=null else -1
			var pt:=_point(stage.cell(stage.board.posts[i]))
			draw_circle(pt,5.5,INK)
			draw_circle(pt,4,TEAMS[owner] if owner>=0 else Color("57ffcf"))
	# Only deployed, visible models. In a family hand-off the hidden team
	# has no pawns and must never be inferred from the saved formation.
	for pawn in stage.pawns:
		if not pawn.root.visible: continue
		var pos := _point(pawn.root.position)
		draw_circle(pos, 3.7, Color.WHITE, true, -1, true)
		draw_circle(pos, 2.7, TEAMS[pawn.team], true, -1, true)
	var corners := PackedVector2Array()
	var window: Vector2 = page.canvas.size
	for edge in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
		corners.append(_point(stage.on_plane(window * edge)))
	draw_polyline(corners, INK, 4, true)
	draw_polyline(corners, Color.WHITE, 2, true)
	draw_rect(rect, Color("1a427e88"), false, 2)

func _jump(point: Vector2):
	var cell := Vector2i((point * stage.n / size).floor()).clampi(0, stage.n-1)
	page.locate(cell.y * stage.n + cell.x)

func release_input():
	_finger=-1

func _gui_input(event: InputEvent):
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_jump(event.position)
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_jump(event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_jump(event.position)
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_jump(event.position)
	accept_event()

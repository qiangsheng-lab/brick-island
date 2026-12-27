extends Control
## Paint-only projection over the 3D battlefield. Touch and mouse gestures
## stay with the battle page so a pinch or drag never places a rally flag.
const Orders = preload("res://core/simulation/campaign_dispatch.gd")
const UI = preload("res://shared/ui/ui.gd")
const INK := Color("11335b")
const BLUE := Color("1764e9")
const CYAN := Color("70f4ff")
const GOLD := Color("ffcd39")
var desk
var stage
var sim
var _badges := {}
var _cam := Transform3D.IDENTITY
var _scale := 0.0

func setup(panel):
	desk = panel
	stage = panel.page.stage
	sim = panel.page.sim
	name = "DispatchMap"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The health overlay publishes its screen-space layout during drawing.
	# A paused single step also needs a pass with the new bar positions.
	if is_instance_valid(panel.page.integrity_hud):
		panel.page.integrity_hud.draw.connect(_bars_drawn, CONNECT_DEFERRED)

func _bars_drawn():
	if desk.visible and not desk.page.playing: queue_redraw()

func _process(_dt: float):
	if desk.visible or sim.snap.has("dispatches"):
		if desk.page.playing or stage.cam.transform != _cam or _scale != stage.cam.size:
			_cam = stage.cam.transform
			_scale = stage.cam.size
			queue_redraw()

func _at(id: int, above := 0.0) -> Vector2:
	return stage.cam.unproject_position(stage.pawns[id].root.position + Vector3.UP * above)

func pick(point: Vector2, opponent: bool) -> int:
	if not opponent:
		for i in _badges:
			if _badges[i].distance_to(point) <= 19: return i
	if is_instance_valid(desk.page.integrity_hud):
		var hit: int = desk.page.integrity_hud.pick(point)
		if hit >= 0 and (Orders.enemy(sim, hit) if opponent else sim.units[hit].team == 0):
			return hit
	var nearest := -1
	var radius := 39.0
	for u in sim.units:
		if not stage.pawns[u.id].root.visible: continue
		if not (Orders.enemy(sim, u.id) if opponent else u.team == 0): continue
		var dist := minf(_at(u.id, 1).distance_to(point), _at(u.id).distance_to(point))
		if dist < radius:
			radius = dist
			nearest = u.id
	return nearest

func _point(cell: int) -> Vector2:
	return stage.cam.unproject_position(stage.cell(cell) + Vector3.UP * .20)

func _trail(i: int, path: Array, first: int, color: Color):
	if path.size() <= first: return
	var points := PackedVector2Array([_at(i)])
	for j in range(first, path.size()):
		points.append(_point(path[j]))
	draw_polyline(points, Color("12345bce"), 6.5, true)
	draw_polyline(points, color, 3.5, true)
	for j in range(2, points.size(), 3):
		var b := points[j]
		var dir := points[j - 1].direction_to(b)
		var wing := dir.orthogonal() * 4.0
		draw_colored_polygon(PackedVector2Array([b + dir * 5, b - dir * 4 + wing, b - dir * 4 - wing]), Color.WHITE)

func _flag(cell: int):
	var base := _point(cell)
	var pole := base - Vector2(0, 39)
	draw_circle(base, 9, INK, true, -1, true)
	draw_circle(base, 6, GOLD, true, -1, true)
	draw_line(base, pole, INK, 6, true)
	draw_line(base, pole, Color.WHITE, 2, true)
	var flag := PackedVector2Array([pole, pole+Vector2(26, 0), pole+Vector2(19, 9), pole+Vector2(26, 18), pole+Vector2(0, 18), pole])
	draw_colored_polygon(flag, GOLD)
	draw_polyline(flag, INK, 2.5, true)

func _reticle(id: int):
	var center := _at(id, .85)
	var radius := clampf(size.y / stage.cam.size * 1.25, 24, 93)
	for sign_ in [Vector2.ONE, -Vector2.ONE, Vector2(1, -1), Vector2(-1, 1)]:
		var corner: Vector2 = center + sign_ * radius
		var line := PackedVector2Array([corner - Vector2.RIGHT * sign_.x * radius * .6, corner,
			corner - Vector2.DOWN * sign_.y * radius * .6])
		draw_polyline(line, INK, 8, true)
		draw_polyline(line, GOLD, 4, true)

func _slot(base: Vector2, radius: float) -> Vector2:
	var health = desk.page.integrity_hud
	for extra in [13, 36, 62, 88]:
		for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2(-.8, .8), Vector2(.8, .8), Vector2(-.8, -.8), Vector2(.8, -.8)]:
			var candidate: Vector2 = base + offset * (radius + extra)
			var box := Rect2(candidate - Vector2.ONE * 17, Vector2.ONE * 34)
			if is_instance_valid(health) and health.overlaps_bar(box): continue
			if _badges.values().any(func(p):return candidate.distance_to(p) < 34): continue
			return candidate
	return base + Vector2.DOWN * (radius + 13)

func _badge(i: int):
	var active: bool = i in desk.selected
	var base := _at(i)
	var radius := clampf(size.y / stage.cam.size * (1.32 if sim.units[i].kind == 0 else .79), 17.0, 90.0)
	if active:
		var ring := PackedVector2Array()
		for j in 33:
			var a := j * TAU / 32
			ring.append(base + Vector2(cos(a), sin(a) * sin(stage.pitch)) * radius)
		draw_polyline(ring, INK, 6, true)
		draw_polyline(ring, CYAN, 3.5, true)
	# Look to the sides first, clear of the model, overhead bars and
	# previously placed squad numbers. Keep a leader line to the pawn.
	var at := _slot(base, radius)
	if not Rect2(Vector2.ZERO, size).grow(-15).has_point(at): return
	_badges[i] = at
	draw_line(base, at, INK, 2, true)
	draw_circle(at, 16, INK, true, -1, true)
	draw_circle(at, 14, Color.WHITE, true, -1, true)
	draw_circle(at, 12, BLUE if active else Color.WHITE, true, -1, true)
	draw_string(UI.BOLD, at + Vector2(-12, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 17, Color.WHITE if active else INK)

func _draw():
	_badges.clear()
	var marks := {}
	var goals := {}
	var pending_plans := {}
	for u in sim.units:
		if u.team != 0: continue
		var index: int = u.id
		var chosen: bool = desk.visible and index in desk.selected
		var aim: Dictionary = sim.dispatch.pending(index, true)
		if aim.is_empty(): aim = sim.dispatch.targets.get(index, {})
		if chosen and desk.picking == "focus" and desk.target >= 0:
			aim = {"action":"focus", "value":desk.target}
		if aim.get("action") == "focus" and Orders.enemy(sim, int(aim.value)):
			var target := int(aim.value)
			marks[target] = true
			if chosen and desk.fire:
				draw_dashed_line(_at(index, .8), _at(target, .8), INK, 5, 10)
				draw_dashed_line(_at(index, .8), _at(target, .8), GOLD, 2.5, 10)
		if not Orders.mobile(u): continue
		var row: Dictionary = sim.dispatch.pending(index, false)
		var path: Dictionary = {}
		if chosen and desk.picking == "rally" and desk.target >= 0:
			path = desk.preview.paths.get(index, {})
			goals[desk.target] = true
		elif not row.is_empty():
			if row.action == "hold": continue
			if not pending_plans.has(index):
				var plan := Orders.plan(sim, row.units, row.action, row.value)
				pending_plans.merge(plan.get("paths", {}))
			path = pending_plans.get(index, {})
			if row.action == "rally": goals[row.value] = true
		if not path.is_empty():
			_trail(index, path.path, 1, GOLD)
			continue
		var move: Dictionary = sim.dispatch.moves.get(index, {})
		if move.get("action") == "rally" and not u.standby: goals[move.point] = true
		if not u.get("standby", false) and not u.hold and ((chosen and not desk.fire) or not move.is_empty()):
			_trail(index, u.path, u.index + 1, CYAN if chosen else Color.WHITE)
	for cell in goals: _flag(cell)
	for id in marks: _reticle(id)
	if desk.visible:
		for u in sim.units:
			if u.team == 0 and u.active: _badge(u.id)

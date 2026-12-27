extends RefCounted
## Mission-only orders. Record decisions in the battle snapshot, never paths,
## screen coordinates, selections or references to the mutable live units.
const Modes = preload("res://core/simulation/game_modes.gd")
const Integrity = preload("res://core/simulation/integrity.gd")
const MARCH := ["rally", "hold", "home", "resume", "route"]
const FIRE := ["aim", "focus"]
const ROUTES := ["自动", "上路", "下路"]
const PRIORITIES := ["自动瞄准", "领跑优先", "最近优先", "强敌优先"]
const NAMES := {"rally":"集结", "hold":"原地待命", "home":"返回蓝营", "resume":"继续任务", "focus":"集火"}
var read_only := false
var moves := {}
var targets := {}
var _orders: Array = []
var _next := 0

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value == int(value)

func begin(sim):
	moves.clear()
	targets.clear()
	_next = 0
	_orders = []
	read_only = sim.snap.has("dispatches")
	var history: Variant = sim.snap.get("dispatches")
	if not history is Array: return
	for row in history:
		if not row is Dictionary or not _integer(row.get("tick")): continue
		if row.tick < 1 or row.tick > sim.time_limit * 10: continue
		if not row.get("action") is String or not _integer(row.get("value")): continue
		if not row.get("units") is Array: continue
		if not _orders.is_empty() and row.tick < _orders.back().tick: continue
		_orders.append(row)

static func mobile(u: Dictionary) -> bool:
	return u.team == 0 and u.active and u.kind in [0, 1, 3]

static func shooter(u: Dictionary) -> bool:
	return u.team == 0 and u.active and (u.kind == 2 or (u.kind == 0 and
		u.weapons.any(func(key): return key != "shield_emitter")))

static func enemy(sim, id: int) -> bool:
	if id < 0 or id >= sim.units.size(): return false
	var u: Dictionary = sim.units[id]
	return u.team == 1 and u.active and u.kind != 2 and u.repair == 0 and not (u.kind == 4 and u.wait > 0)

static func caption(action: String, value: int) -> String:
	if action == "route": return "路线 · " + ROUTES[value]
	if action == "aim": return PRIORITIES[value]
	return NAMES.get(action, "")

# A turn in the middle of an edge must first finish that edge or retrace it.
# Never round across a bank, snap a vehicle to a cell, or edit cached A* paths.
static func _path(sim, u: Dictionary, goal: int, preference: int) -> Array:
	var start: int = u.path[u.index]
	if sim.pos(start).is_equal_approx(u.pos) or u.index + 1 == u.path.size():
		return sim.route(start, goal, preference)
	var end: int = u.path[u.index + 1]
	var forward: Array = sim.route(end, goal, preference)
	var back: Array = sim.route(start, goal, preference)
	if forward.is_empty() or back.is_empty(): return []
	if back.size() + sim.pos(start).distance_to(u.pos) < forward.size() + sim.pos(end).distance_to(u.pos):
		return [end] + back
	return [start] + forward

static func _open(sim, cell: int) -> bool:
	if cell < 0 or cell >= sim.board.tiles.size() or cell in sim.board.marks: return false
	if sim.nav.is_point_solid(sim.xy(cell)): return false
	for u in sim.units:
		if u.kind == 2 and u.origin == cell: return false
	return true

# Flood outwards through walkable neighbours. A squad on a narrow bridge
# lines up along it instead of occupying the same point or spilling into water.
static func _formation(sim, center: int, count: int) -> Array:
	if not _open(sim, center): return []
	var cells := [center]
	var cursor := 0
	while cursor < cells.size() and cells.size() < count:
		var from: Vector2i = sim.xy(cells[cursor])
		cursor += 1
		for delta in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]:
			var point: Vector2i = from + delta
			if not sim.nav.region.has_point(point): continue
			var id: int = point.y * sim.n + point.x
			if id not in cells and _open(sim, id): cells.append(id)
			if cells.size() == count: break
	return cells

# The same planner powers the touch preview, validation and the replay.
# A group is accepted as a whole, including the return leg of a supply run.
static func plan(sim, ids: Array, action: String, value := -1) -> Dictionary:
	if sim.snap.is_empty() or sim.finished(): return {"error":"战役尚未开始或已经结束"}
	if ids.is_empty(): return {"error":"先点选蓝队单位"}
	if action not in MARCH and action not in FIRE: return {"error":"未知指令"}
	if action == "route" and (value < 0 or value >= ROUTES.size()): return {"error":"请选择行进路线"}
	if action == "aim" and (value < 0 or value >= PRIORITIES.size()): return {"error":"请选择瞄准方式"}
	if action == "focus" and not enemy(sim, value): return {"error":"请点选场上的红队目标"}
	var selected := []
	for id in ids:
		if not _integer(id) or id < 0 or id >= sim.units.size() or int(id) in selected:
			return {"error":"请重新选择蓝队单位"}
		var u: Dictionary = sim.units[int(id)]
		if action in FIRE:
			if not shooter(u): return {"error":"请选择泡泡塔或装有炮的蓝车"}
		elif not mobile(u) or u.path.is_empty():
			return {"error":"请选择能移动的蓝队单位"}
		elif u.recover_home:
			return {"error":"队员正在回营，请稍后下令"}
		selected.append(int(id))
	var paths := {}
	if action == "hold" or action in FIRE: return {"paths":paths}
	var cells := []
	if action == "rally":
		cells = _formation(sim, value, ids.size())
		if cells.is_empty(): return {"error":"请点可通行的空地，避开建筑、深水和任务点"}
		if cells.size() < ids.size(): return {"error":"这里太窄，换个集结点试试"}
	var home := int(sim.board.marks[0])
	var center := int(sim.board.marks[2])
	for id in selected:
		var u: Dictionary = sim.units[id]
		var preference: int = value if action == "route" else u.preference
		var goal := home if u.load else center
		var mission := action in ["resume", "route"]
		if action == "rally": goal = cells[paths.size()]
		if action == "home": goal = home
		var path := _path(sim, u, goal, preference if mission and not u.hold else 0)
		if path.is_empty(): return {"error":"有队员走不到这里，请换个位置"}
		paths[id] = {"path":path, "goal":goal}
		if mission and sim.mode == Modes.Id.CRYSTAL:
			var back: Array = sim.route(home, center, preference)
			if back.is_empty(): return {"error":"无法运回蓝营，请换一条路"}
			paths[id].back = back
	return {"paths":paths}

func submit(sim, ids: Array, action: String, value := -1) -> String:
	if read_only: return "回放中不能下令"
	var preview := plan(sim, ids, action, value)
	if preview.has("error"): return preview.error
	# Replace only overlapping units in the same channel this tick. While
	# paused a player can change their mind and still assign independent fire.
	var tick: int = sim.ticks + 1
	for j in range(_orders.size() - 1, _next - 1, -1):
		var prior: Dictionary = _orders[j]
		if prior.tick != tick: break
		if (prior.action in MARCH) != (action in MARCH): continue
		for id in ids: prior.units.erase(int(id))
		if prior.units.is_empty(): _orders.remove_at(j)
	_orders.append({"tick":tick, "units":ids.map(func(id): return int(id)), "action":action, "value":value})
	sim.snap.dispatches = _orders
	return ""

func pending(id: int, fire: bool) -> Dictionary:
	if not read_only:
		for j in range(_next, _orders.size()):
			var row: Dictionary = _orders[j]
			if (row.action in FIRE) == fire and id in row.units: return row
	return {}

func advance(sim):
	# Exhausted runners lose their load and return to camp in Integrity.
	# Their old rally point must never be mistaken for a mission objective.
	for id in moves.keys():
		if sim.units[id].recover_home:
			sim.units[id].standby = false
			moves.erase(id)
	while _next < _orders.size() and _orders[_next].tick <= sim.ticks:
		var order: Dictionary = _orders[_next]
		_next += 1
		if order.tick != sim.ticks: continue
		var choice := plan(sim, order.units, order.action, int(order.value))
		if choice.has("error"): continue
		var badges := PackedStringArray()
		for raw in order.units:
			var id := int(raw)
			badges.append(str(id + 1))
			if order.action in FIRE:
				if order.action == "aim" and order.value == 0: targets.erase(id)
				else: targets[id] = order
			else:
				_march(sim.units[id], order, choice.paths.get(id, {}))
		sim.note("蓝队 %s 号 · %s" % ["、".join(badges), caption(order.action, int(order.value))])

func _march(u: Dictionary, order: Dictionary, path: Dictionary):
	u.route_revision = u.get("route_revision", 0) + 1
	u.standby = order.action == "hold"
	if u.standby:
		moves[u.id] = {"action":"hold"}
		if not u.hold and u.repair == 0: u.state = "原地待命"
		return
	if order.action == "route": u.preference = int(order.value)
	if order.action in ["resume", "route"]:
		moves.erase(u.id)
		if u.hold: return
		if path.has("back"): u.back = path.back
	else:
		u.hold = false
		moves[u.id] = {"action":order.action, "goal":path.goal, "point":int(order.value)}
	u.path = path.path
	u.index = 0

func priority_name(id: int) -> String:
	if not targets.has(id): return ""
	var order: Dictionary = targets[id]
	return "指定集火" if order.action == "focus" else PRIORITIES[int(order.value)]

func prune_targets(sim):
	for id in targets.keys():
		var order: Dictionary = targets[id]
		if order.action == "focus" and not enemy(sim, int(order.value)): targets.erase(id)

# A designated target takes priority only when a normal shot is legal.
# A miss falls back to the weapon's original automatic behaviour.
func preferred(sim, u: Dictionary, possible: Array, radius_squared: float) -> int:
	if not targets.has(u.id): return -1
	var order: Dictionary = targets[u.id]
	var best := -1
	var rank := -INF
	var closest := INF
	for candidate in possible:
		if candidate.team == u.team or candidate.kind == 2 or candidate.wait > 0: continue
		if not Integrity.available(candidate, sim.ticks): continue
		var distance: float = u.pos.distance_squared_to(candidate.pos)
		if distance > radius_squared: continue
		if order.action == "focus":
			if candidate.id == order.value: return candidate.id
			continue
		var score := 0.0
		if order.value == 1: score = sim._progress(candidate)
		elif order.value == 3: score = candidate.max_hp
		if score > rank or (score == rank and distance < closest):
			rank = score
			closest = distance
			best = candidate.id
	return best

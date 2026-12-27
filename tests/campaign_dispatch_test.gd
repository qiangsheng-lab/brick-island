extends "res://tests/campaign_rules_test.gd"
## Orders picked with the clock stopped, halfway along an edge and under fire.
const Dispatch = Battle.Dispatch
const CENTER := 16 * 32 + 16
const UPPER := 12 * 32 + 16
const LOWER := 20 * 32 + 16

func _mission(i: int, solo := false, n := 32) -> Battle:
	var sim := Battle.new()
	var board := R.create(i, n)
	if solo: board.units = [[0, 1, CENTER - 9]]
	sim.start({"map":board, "teams":teams, "rules":R.scenario(i, n), "seed":4729+i, "integrity":1})
	return sim

func _send(sim: Battle, ids: Array, action: String, value := -1):
	var reason: String = sim.dispatch.submit(sim, ids, action, value)
	check(reason.is_empty(), "Expected valid %s / %s order. %s" % [action, ids, reason])

func _step(sim: Battle, count: int):
	for i in count: sim.step()

func _walk():
	var sim := _mission(1, true)
	var runner: Dictionary = sim.units[0]
	_step(sim, 3)
	var here: Vector3 = runner.pos
	check(here.x > 7 and here.x < 8, "Mid-edge start")
	_send(sim, [0], "hold")
	_step(sim, 12)
	check(runner.pos == here and runner.standby and not runner.hold, "Waiting is independent of flag possession")
	_send(sim, [0], "home")
	sim.step()
	check(runner.pos.x < here.x and runner.pos.distance_to(here) <= runner.speed * Battle.STEP + .0001,
		"Turning back respects the remaining edge and the speed limit")
	_step(sim, 25)
	check(runner.pos == sim.pos(sim.board.marks[0]) and runner.standby and sim.score[0] == 0,
		"Reaching camp empty cannot deliver")
	_send(sim, [0], "route", 1)
	sim.step()
	check(UPPER in runner.path and UPPER in runner.back and not runner.standby, "Outbound and future return legs use the upper bridge")
	_step(sim, 135)
	check(runner.load and UPPER in runner.path, "Cargo retained on return leg")
	_send(sim, [0], "rally", CENTER - 4)
	_step(sim, 75)
	check(runner.load and runner.standby and runner.pos == sim.pos(CENTER - 4) and sim.score[0] == 0,
		"A waypoint cannot create, unload or deliver cargo")
	_send(sim, [0], "home")
	_step(sim, 90)
	check(sim.score[0] == 1 and runner.delivered == 1 and not runner.load and runner.standby,
		"Return order completes a genuine delivery, exactly once")
	_send(sim, [0], "resume")
	sim.step()
	check(UPPER in runner.path and not runner.standby, "Resume uses last chosen route")
	_send(sim, [0], "route", 2)
	sim.step()
	check(LOWER in runner.path and LOWER in runner.back, "Change route during a trip")
	_send(sim, [0], "route", 0)
	sim.step()
	check(LOWER not in runner.path and UPPER not in runner.path, "Clear detour")

func _formation():
	var sim := _mission(0)
	var members := [0, 1, 2, 3]
	var checkpoint := CENTER - 6
	var original := sim.snap.duplicate(true)
	var preview := Dispatch.plan(sim, members, "rally", checkpoint)
	check(not preview.has("error") and sim.snap == original, "Seeing a route is side-effect free")
	var destinations := []
	for path in preview.paths.values():
		check(path.goal not in destinations and Battle.passable(sim.board.tiles[path.goal]), "Separate, walkable rally positions")
		destinations.append(path.goal)
	_send(sim, members, "rally", checkpoint)
	_send(sim, [0], "aim", 1)
	members.clear()
	check(sim.snap.dispatches[0].units == [0, 1, 2, 3] and sim.dispatch.moves.is_empty(), "Snapshot owns the unit list. No action before stepping")
	_step(sim, 38)
	for i in 4:
		check(sim.units[i].standby and sim.units[i].pos == sim.pos(destinations[i]), "Arrive and wait at the predicted slot")
	check(sim.score[0] == 0 and not sim.order_used(), "No flag points or skill cost for rallying")
	_send(sim, [0, 1, 2], "resume")
	_send(sim, [1, 3], "hold")
	_send(sim, [0], "aim", 2)
	_send(sim, [0], "aim", 3)
	check(sim.snap.dispatches.size() == 5 and sim.snap.dispatches[2].units == [0, 2] and
		sim.dispatch.pending(0, true).value == 3, "Paused edits only replace the same squad and channel")
	_step(sim, 48)
	check(sim.units[0].hold and sim.units[2].hold and not sim.units[1].hold and not sim.units[3].hold, "Only resumed units score at the flag")
	_send(sim, [2], "home")
	sim.step()
	check(not sim.units[2].hold and sim.units[2].path.back() == sim.board.marks[0], "Recalled flag holder immediately leaves the flag")
	_send(sim, [0], "hold")
	sim.step()
	check(sim.units[0].hold, "Holding at the flag keeps control")
	_send(sim, [0], "resume")
	sim.step()
	check(sim.units[0].hold and not sim.units[0].standby, "Resume while holding a flag")

func _rejections():
	var sim := _mission(1)
	for args in [[[4], "hold", -1], [[0, 4], "home", -1], [[1, 1], "resume", -1], [[-1], "route", 1],
		[[0], "route", 3], [[], "aim", 3], [[1], "aim", 1], [[0], "aim", 4], [[0], "focus", 1],
		[[0], "rally", -1], [[0], "rally", 1024], [[0], "rally", CENTER], [[1], "rally", 11 * 32 + 11],
		[[0], "rally", 8 * 32 + 13], [[0], "warp", -1]]:
		check(not sim.dispatch.submit(sim, args[0], args[1], args[2]).is_empty(), "Reject invalid order %s" % [args])
	check(not sim.snap.has("dispatches"), "Rejected orders leave no recording")
	var island := 24 * 32 + 10
	for delta in [-32, -1, 1, 32]: sim.nav.set_point_solid(sim.xy(island + delta))
	check(not sim.dispatch.submit(sim, [0], "rally", island).is_empty(), "Passable but unreachable island")
	sim = _mission(2)
	check(not sim.dispatch.submit(sim, [0], "home").is_empty(), "Towers cannot move")
	var bad := sim.snap.duplicate(true)
	bad.dispatches = [null, 3, {}, {"tick":1, "units":[0], "action":"rally", "value":99},
		{"tick":1, "units":["0"], "action":"aim", "value":1}, {"tick":1, "units":[0], "action":"aim", "value":3.5}]
	sim.start(bad)
	sim.step()
	check(sim.dispatch.targets.is_empty() and sim.dispatch.moves.is_empty(), "Malformed replay entries do not execute")

func _fire():
	var sim := _mission(2)
	var tower: Dictionary = sim.units[2]
	sim.next_wave = 999
	for u in sim.units:
		u.cool = 30
		u.weapon_cool.frost_cannon = 30
	sim.add_unit(1, 4, CENTER - 7)
	sim.add_unit(1, 4, CENTER - 5, 0, true)
	sim.add_unit(1, 4, CENTER + 7)
	var close: Dictionary = sim.units[3]
	var strong: Dictionary = sim.units[4]
	var far: Dictionary = sim.units[5]
	_send(sim, [2], "focus", strong.id)
	tower.weapon_cool.frost_cannon = 0
	sim.step()
	check(strong.hp == 10 and close.hp == 20 and tower.shots == 1, "Powered cannon focuses the designated cloud")
	tower.cool = 0
	sim.step()
	check(not strong.active and close.active and sim.score[0] == 1 and tower.hit_index == strong.id, "Regular tower also respects focus")
	check(sim.dispatch.targets.is_empty(), "Sunset the focus when the target retires")
	check(not sim.dispatch.submit(sim, [2], "focus", strong.id).is_empty(), "Cannot mark a collected cloud")
	_send(sim, [2], "focus", far.id)
	tower.cool = 0
	sim.step()
	check(not close.active and far.hp == 20 and sim.dispatch.targets.has(2), "No out-of-range hit, auto fallback while waiting")
	_send(sim, [2], "aim", 0)
	sim.step()
	check(sim.dispatch.targets.is_empty(), "Restore automatic targeting")
	sim.add_unit(1, 4, CENTER - 7)
	sim.add_unit(1, 4, CENTER - 5, 0, true)
	var fast: Dictionary = sim.units[6]
	var heavy: Dictionary = sim.units[7]
	_send(sim, [2], "aim", 3)
	sim.step()
	check(sim._tower_target(tower) == heavy.id and sim._weapon_target(tower, [fast, heavy], 6.0) == heavy.id,
		"Strong-first priority for the tower and its add-on")
	_send(sim, [2], "aim", 2)
	sim.step()
	check(sim._tower_target(tower) == fast.id, "Nearest target")
	heavy.index = 3
	heavy.pos = sim.pos(heavy.path[heavy.index])
	_send(sim, [2], "aim", 1)
	sim.step()
	check(sim._tower_target(tower) == heavy.id, "Lead target by path progress")
	heavy.protected_until = sim.ticks + 3
	check(sim._tower_target(tower) == fast.id, "Target priority cannot bypass protection")
	sim = _mission(1)
	_send(sim, [0], "focus", 5)
	_send(sim, [0], "route", 1)
	sim.step()
	check(sim.dispatch.targets[0].value == 5 and sim.units[0].preference == 1, "Vehicle can move and target independently")

func _recovery():
	var sim := _mission(1, true)
	var u: Dictionary = sim.units[0]
	sim.integrity.impact(sim, {}, u, 15)
	_send(sim, [0], "rally", CENTER - 5)
	check(sim.service(0) and sim.issue(0), "Service and special ability coexist with a move")
	var origin: Vector3 = u.pos
	_step(sim, 20)
	check(u.repair == 1 and u.pos == origin, "Orders do not shortcut repair time")
	sim.step()
	check(u.repair == 0 and u.pos != origin, "Resume moving once service completes")
	_step(sim, 16)
	sim.integrity.impact(sim, {}, u, 200)
	check(u.recover_home and not sim.dispatch.submit(sim, [0], "resume").is_empty(), "Spent runner is returning")
	sim.step()
	check(sim.dispatch.moves.is_empty() and not u.standby and u.pos == sim.pos(sim.board.marks[0]),
		"A forced recovery clears the old waypoint")
	_step(sim, 43)
	check(u.pos != sim.pos(sim.board.marks[0]) and u.path.back() == CENTER, "Automatic return to mission after exhaustion")

func _trace(sim: Battle) -> Array:
	var row := [sim.score.duplicate(), sim.active_ticks(), sim.shots.duplicate(true), sim.weather, sim.outcome]
	for u in sim.units:
		row.append([u.pos, u.load, u.hold, u.get("standby", false), u.preference, u.hp,
			u.active, u.repair, u.delivered, u.cool, u.shots, u.state])
	return row

func _full_round(i: int, n: int):
	var sim := _mission(i, false, n)
	var frames := []
	var defense := sim.mode == 2
	var serviced := false
	var before := sim.board.duplicate(true)
	while not sim.finished():
		match sim.ticks:
			0:
				if defense: _send(sim, [0, 1, 2], "aim", 3)
				else:
					_send(sim, [0, 1, 2], "hold")
					_send(sim, [0, 2], "route", 1)
					_send(sim, [0], "focus", 4 if i < 3 else 5)
			3:
				if defense: _send(sim, [1, 2], "focus", sim.board.units.size())
				else: _send(sim, [1, 3], "rally", sim.board.marks[2] - n/4)
			11:
				if defense: _send(sim, [2], "aim", 1)
				else: _send(sim, [2], "home")
				check(sim.issue(i % 2), "One-shot order still available")
			24:
				if not defense:
					_send(sim, [0, 1], "route", 0)
					_send(sim, [2, 3], "resume")
			70:
				if defense: _send(sim, [0], "aim", 2)
				else: _send(sim, [1], "route", 2)
		if not serviced:
			for u in sim.units:
				if u.team == 0 and sim.can_service(u.id):
					serviced = sim.service(u.id)
					break
		sim.step()
		frames.append(_trace(sim))
	check(sim.board == before and sim.snap.has("dispatches"), "No formation edits during play")
	check(not sim.dispatch.submit(sim, [0], "hold").is_empty(), "No orders after the round")
	var replay := Battle.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.snap))
	replay.start(saved)
	check(replay.dispatch.read_only and not replay.dispatch.submit(replay, [0], "aim", 1).is_empty(), "Playback rejects edits")
	check(replay.dispatch.pending(0, defense).is_empty() and replay.dispatch.targets.is_empty(), "No advance disclosure")
	for frame in frames:
		replay.step()
		if _trace(replay) != frame:
			check(false, "%s replay diverged on tick %d" % [sim.board.name, replay.ticks])
			return
	check(replay.events == sim.events and replay.ticks == sim.ticks and R.rating(replay) == R.rating(sim),
		"%s exactly reproduces moves, fire, service, events and medals" % sim.board.name)
	sim.start({"map":before, "rules":R.scenario(i, n), "teams":teams})
	check(sim.dispatch.targets.is_empty() and sim.dispatch.moves.is_empty() and not sim.dispatch.read_only, "Restart clears orders")

func _initialize():
	for side in teams:
		side.stats = Lab.analyze(side.parts)
		side.rules = Code.rules(side.program)
	_walk()
	_formation()
	_rejections()
	_fire()
	_recovery()
	for i in R.MISSIONS.size():
		for n in [32, 64]: _full_round(i, n)
	print("Campaign dispatch: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

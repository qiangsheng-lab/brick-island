extends "res://tests/support/ui_test.gd"
## Tap the actual controls and send tablet gestures through the viewport.
var p

func _screen(local: Vector2) -> Vector2:
	return p.canvas.get_global_transform_with_canvas() * local

func _cell(id: int) -> Vector2:
	return _screen(p.stage.cam.unproject_position(p.stage.cell(id) + Vector3.UP * .03))

func _touch(index: int, at: Vector2, down: bool):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	root.push_input(event, true)
	await process_frame

func _drag(index: int, at: Vector2, delta: Vector2):
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at + delta
	event.relative = delta
	root.push_input(event, true)
	await process_frame

func _bounds():
	await process_frame
	await process_frame
	var rect: Rect2 = p.get_global_rect()
	var buttons := []
	for b in p.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree(): continue
		check(rect.encloses(b.get_global_rect()), "Visible control stays in play area " + b.text)
		if not p.desk.is_ancestor_of(b): continue
		for other in buttons:
			check(not other.intersects(b.get_global_rect()), "No overlapping command actions")
		buttons.append(b.get_global_rect())
	check(not p.desk.get_global_rect().intersects(p.pause_button.get_parent().get_parent().get_global_rect()),
		"Sidebar clears playback controls")

func _gestures():
	var pt := _cell(12 * 32 + 12)
	var shift := Vector2(32, 10)
	var prior: Vector3 = p.stage.focus
	await _touch(0, pt, true)
	await _drag(0, pt, shift)
	await _touch(0, pt + shift, false)
	check(p.stage.focus != prior and p.desk.target == -1, "Drag pans without confirming a point")
	var zoom: float = p.stage.zoom
	await _touch(0, pt, true)
	await _touch(1, pt + Vector2.RIGHT * 130, true)
	await _drag(1, pt + Vector2.RIGHT * 130, shift)
	await _touch(1, pt + Vector2.RIGHT * 130 + shift, false)
	await _touch(0, pt, false)
	check(p.stage.zoom > zoom and p.desk.target == -1 and not p._multi, "Pinching never places a flag")

func _mobile():
	await _tap("官渡之战")
	await _tap("开始战役")
	await _tap("指挥调度")
	check(not p.playing and p.desk.visible and not p.weapon_hud.visible and not p.integrity_hud.card.visible,
		"Opening pauses and clears space for orders")
	await _bounds()
	await _tap("调度说明")
	check(is_instance_valid(p._modal), "Context help")
	await _tap("回到指挥")
	await _tap("取消全选")
	check(_find("点地集结").disabled, "No order without a selected unit")
	await _tap("全选")
	await _tap("Squad1")
	check(p.desk.selected == [0], "Choose one unit on the list")
	var unit: Vector2 = _screen(p.desk.chart._at(1, .8))
	await _touch(0, unit, true)
	await _touch(0, unit, false)
	check(p.desk.selected == [0, 1], "Tap a second unit on the battlefield")
	await _tap("点地集结")
	check(_find("确认集结").disabled and p.step_button.disabled and p.pause_button.disabled, "Choose first, then confirm")
	await _gestures()
	await _click(_cell(11 * 32 + 11))
	check(_find("确认集结").disabled and not p._replay.has("dispatches"), "No accidental orders on deep water")
	var target := 12 * 32 + 13
	var at := _cell(target)
	await _touch(0, at, true)
	await _touch(0, at, false)
	check(p.desk.target == target and not _find("确认集结").disabled, "Touch previews the correct grid cell after zoom")
	game._back()
	check(p.desk.visible and p.desk.picking == "" and p.step_button.disabled == false, "Android back cancels just the preview")
	await _tap("点地集结")
	await _click(_cell(target))
	await _tap("确认集结")
	check(p.sim.ticks == 0 and p._replay.dispatches[0].units == [0, 1] and p._replay.dispatches[0].value == target, "Selected units and rally location recorded on confirmation")
	await _tap("火力分配")
	check(p.desk.selected == [0], "Fire tab narrows the team to armed units")
	await _tap("领跑优先")
	await _tap("单步")
	check(p.sim.ticks == 1 and p.sim.dispatch.moves.size() == 2 and p.sim.dispatch.targets.has(0), "Step applies both kinds of orders")
	await _tap("行进调度")
	await _tap("上路")
	await _tap("单步")
	check(p.sim.units[0].preference == 1 and p.sim.dispatch.moves.has(1), "One car diverts without cancelling its team mate")
	await _tap("原地待命")
	await _tap("单步")
	check(p.sim.units[0].standby, "Hold immediately on next step")
	await _tap("继续任务")
	await _tap("单步")
	check(not p.sim.units[0].standby, "Resume the objective")
	await _tap("返回蓝营")
	await _tap("继续战役")
	check(p.playing and not p.desk.visible and p.weapon_hud.visible and p.integrity_hud.card.visible, "Resume closes the command desk")
	check(p.weapon_hud._title.text.contains("领跑优先"), "Weapon panel reflects command priority")
	await _tap("鸣鼓加速")
	p._advance()
	check(p.sim.order_used() and p.sim.dispatch.moves[0].action == "home", "Recall plus one-shot ability")
	await _tap("指挥调度")
	await _tap("继续")
	await _tap("全选")
	await _tap("自动")
	check(p.playing and p.desk.visible, "Issue route while live")
	p._advance()
	check(p.sim.dispatch.moves.is_empty() and p.sim.units[0].preference == 0, "Return to automatic navigation")
	game._back()
	check(not p.desk.visible and not is_instance_valid(p._modal), "Back closes desk before offering to leave")
	await _tap("跟随")
	await _tap("指挥调度")
	check(p.desk.selected == [0] and p.focus_i == -1, "The followed ally is selected without a closeup")
	await _tap("轮履特写")
	check(not p.desk.visible and not p._prior_camera.is_empty(), "Return to camera mode")
	await _tap("指挥调度")
	check(p._prior_camera.is_empty(), "Exit closeup for tactical camera")
	await _tap("收起指挥")
	p._focus(4)
	await _tap("指挥调度")
	check(p.desk.fire and p.desk.target == 4 and not _find("确认集火").disabled, "Following an opponent offers focus without firing")
	await _tap("取消选择")
	check(p.sim.dispatch.targets[0].action == "aim", "Cancelling focus preserves the earlier priority")
	await _tap("收起指挥")
	var events: Array = p.sim.events.duplicate(true)
	var n: int = p.sim.ticks
	await _tap("重播")
	check(p.replaying and p._dispatch_button.disabled and not p.desk.visible, "No commands over replay")
	for i in n: p._advance()
	check(p.sim.events == events, "Orders replay at the original steps")
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("开始战役")
	check(not p.sim.snap.has("dispatches") and not p.desk.visible, "New round starts fresh")
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("选关")

func _defense():
	await _tap("赤壁之战")
	await _tap("开始战役")
	for i in 34: p._advance()
	await _tap("指挥调度")
	await _bounds()
	check(_find("点地集结") == null and p.desk.fire, "Only fire orders for towers")
	await _tap("强敌优先")
	await _tap("Squad1")
	await _tap("指定集火")
	await _click(_cell(16 * 32 + 8))
	check(_find("确认集火").disabled, "Cannot attack own tower")
	await _click(_screen(p.desk.chart._at(3, .8)))
	check(p.desk.target >= 3, "Cloud selected by projected position")
	await _tap("确认集火")
	await _tap("单步")
	check(p.sim.dispatch.targets[0].action == "focus" and p.sim.dispatch.targets[1].value == 3, "Towers can be split between two assignments")
	await _tap("全选")
	await _tap("自动瞄准")
	await _tap("单步")
	check(p.sim.dispatch.targets.is_empty(), "Clear priorities without restarting")
	await _tap("继续战役")
	while not p.sim.finished(): p._advance()
	check(not p.desk.visible and p._dispatch_button.disabled, "No late orders in debrief")
	await _tap("下一战")
	check(p.sim == null and p._replay.is_empty(), "Orders stay with one battle")
	await _tap("选关")

func _run():
	root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _tap("游戏乐园")
	await _tap("经典战役")
	p = game.page
	p.set_process(false)
	var work: Dictionary = game.data.duplicate(true)
	await _tap("快速局")
	await _mobile()
	root.size = Vector2i(1024, 768)
	await _defense()
	root.size = Vector2i(1280, 720)
	p._pick(3)
	p.board.units = [[0,1,423], [0,3,517], [0,1,615], [0,3,453], [0,2,326], [0,2,328]]
	p._begin(false)
	await _tap("指挥调度")
	await _bounds()
	await _tap("Squad5")
	check(p.desk.fire and p.desk.selected == [4], "Selecting a tower switches to fire orders")
	await _tap("Squad2")
	check(not p.desk.fire and p.desk.selected == [1], "Selecting a robot switches to movement")
	await _tap("全选")
	await _tap("返回蓝营")
	for i in 58: p._advance()
	var bays := []
	for i in 4:
		var pos: Vector3 = p.stage.pawns[i].root.position
		check(pos not in bays and p.sim.units[i].standby, "Recalled allies remain individually visible")
		bays.append(pos)
	check(game.data == work, "Campaign commands do not change workshop or ordinary replays")
	game.home()
	game.free()
	await create_timer(.4).timeout
	print("Campaign dispatch tablet: %d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)

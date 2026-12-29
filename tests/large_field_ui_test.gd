extends "res://tests/campaign_dispatch_ui_test.gd"
## Real tablet events on the large maps. The minimap is for navigation only,
## even during placement, waypoint preview, a two-player hand-off or replay.
const Rules = preload("res://core/simulation/campaign_rules.gd")
const Nav = preload("res://app/navigation/navigation.gd")

func _locator() -> Control:
	return p.hud.find_child("FieldMinimap", true, false)

func _check_view():
	await process_frame
	await process_frame
	var locator := _locator()
	if not locator:
		check(false, "Large board has an overview")
		return
	var panel := locator.get_parent().get_parent() as Control
	check(p.get_global_rect().encloses(panel.get_global_rect()), "Minimap within tablet bounds")
	var region := panel.get_global_rect()
	for b in p.hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			check(not region.intersects(b.get_global_rect()), "Map clears " + b.text)
	for pawn in p.stage.pawns:
		if not pawn.root.visible: continue
		var at := _screen(p.stage.cam.unproject_position(pawn.root.position))
		check(p.get_global_rect().has_point(at) and not region.grow(18).has_point(at), "Formation clears minimap")
	for mark in p.stage.board.marks:
		check(p.get_global_rect().has_point(_cell(mark)), "Camp and objective remain on screen")

func _navigate():
	var locator := _locator()
	var rect := locator.get_global_rect()
	var at := rect.position + rect.size * Vector2(.27, .25)
	var to := rect.position + rect.size * Vector2(.73, .75)
	var start: float = p.stage.zoom
	await _touch(3, at, true)
	check(p.stage.zoom > start and p.stage.focus.x < p.stage.n*.3 and p.stage.focus.z == p.stage.n/4, "Touch the north west")
	await _drag(3, at, to-at)
	await _touch(3, to, false)
	check(p.stage.focus.x > p.stage.n*.7 and p.stage.focus.z == p.stage.n*3/4, "Drag to the south east")
	check(not p.painting and p._touches.is_empty(), "No input leaked to the board")
	await _tap("战场全景")
	check(is_equal_approx(p.stage.zoom,start) and p.focus_i==-1, "Restore the correct camera without following a unit")

func _campaign():
	game.save_progress("campaign",{"0":{"stars":2,"ticks":145}})
	await _tap("游戏乐园")
	await _tap("经典战役")
	p=game.page
	p.set_process(false)
	check(p.field_size==64, "Default large campaigns")
	await _tap("快速局")
	check(_find("Chapter1").find_children("*","Label",true,false).any(func(l):return "14.5" in l.text),"Existing medals visible in quick battles")
	await _tap("大地图")
	check(not _find("Chapter1").find_children("*","Label",true,false).any(func(l):return "14.5" in l.text),"Quick times never compete with long routes")
	await _tap("井陉之战")
	var original: Array = p.board.units.duplicate(true)
	await _check_view()
	await _navigate()
	check(p.undo_stack.is_empty() and p.board.units==original, "Zoom does not move the formation")
	await _tap("移除")
	await _click(_cell(original[0][2]))
	await _tap("运输车")
	await _click(_cell(24*64+10))
	check(Rules.index_at(p.board,24*64+10)>=0, "Deploy on the northern edge")
	await _tap("重置")
	check(p.board.units==original, "Reset keeps the large formation")
	await _tap("开始战役")
	await _check_view()
	await _tap("指挥调度")
	await _tap("点地集结")
	await _navigate()
	check(p.desk.target==-1 and not p._replay.has("dispatches"), "Minimap is not a rally command")
	var target:=24*64+25
	await _click(_cell(target))
	await _tap("确认集结")
	await _tap("单步")
	check(p.sim.dispatch.moves[0].point==target and p.sim.ticks==1, "Confirm a waypoint beyond the old board")
	await _tap("继续任务")
	await _tap("继续战役")
	await _tap("鸣鼓加速")
	while not p.sim.finished():p._advance()
	var saved:Dictionary=game.progress("campaign")
	check(saved["0"]=={"stars":2,"ticks":145} and saved["64/0"].stars==3, "Preserve old progress alongside new stars")
	await _tap("再看回放")
	await _navigate()
	check(p.replaying and p.sim.board.n==64 and game.progress("campaign")==saved,"Readonly replay with navigation")
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("选关")
	await _tap("快速局")
	await _tap("官渡之战")
	check(p.board.n==32 and not _locator(),"No inset on the short map")
	await _tap("首页")
	game.flush()
	var vault:=Vault.new()
	vault.open()
	check(vault.profile().campaign["64/0"].stars==3 and vault.profile().campaign["0"].stars==2,"Both records survive a restart")
	check(Nav.last_activity(vault.profile()).options.field_size==32,"Remember the selected map size")
	await _tap("再玩一次")
	check(game.page.board.n==32 and game.page.chapter==1,"Replay shortcut opens selected compact campaign")
	game.home()

func _armor():
	await _tap("游戏乐园")
	await _tap("钢铁洪流")
	p=game.page
	p.set_process(false)
	await _tap("12 对 12")
	await _tap("远征")
	for viewport in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(1024,768)]:
		root.size=viewport
		await process_frame
		await _check_view()
	await _navigate()
	await _tap("大地图")
	for viewport in [Vector2i(1280,720), Vector2i(1440,900), Vector2i(1024,768)]:
		root.size=viewport
		await process_frame
		await _check_view()
	await _navigate()
	await _tap("开始对抗")
	await _check_view()
	await _tap("暂停")
	await _tap("B 中线")
	for i in 85:p._advance()
	var before:Dictionary=p.sim.snap.duplicate(true)
	p._focus(1)
	await _click(_locator().get_global_rect().get_center())
	check(p.focus_i==-1 and p.sim.ticks==85 and p.sim.snap==before,"Panning does not dispatch or progress the battle")
	await _tap("战场全景")
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("快速局")
	await _tap("上局回放")
	check(p.board.n==32 and p.sim.n==64 and _locator()!=null,"Replay uses its own large map")
	await _navigate()
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	check(p.stage.n==32 and not _locator(),"Back to the selected quick map")
	await _tap("首页")
	await _tap("再玩一次")
	check(game.page.board.n==32 and game.page.force==2,"Recent armor formation keeps size and count")
	game.home()

func _custom():
	await _tap("游戏乐园")
	await _tap("自定义推演")
	await _tap("水晶争夺")
	p=game.page
	p.set_process(false)
	check(p.board.n==64,"A new custom task opens on a large island")
	await _check_view()
	await _tap("家庭轮流布阵")
	await _navigate()
	check(p.stage.pawns.all(func(a):return a.team==0),"Hidden red team has no minimap markers")
	await _tap("交给红队")
	await _tap("红队准备好了")
	check(p.stage.pawns.all(func(a):return a.team==1),"Hidden blue markers disappear on hand-off")
	await _tap("退出轮流布阵")
	await _tap("双岛争夺赛")
	await _tap("128 格")
	await _tap("雨林浅溪")
	check(p.board.n==128 and _locator()!=null,"Editable 128-cell maps keep their navigation tools")
	await _navigate()
	await _tap("开始推演")
	await _navigate()
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("雨林浅溪")
	await _tap("32 格")
	await _tap("星夜古城")
	var old:Dictionary=p.board.duplicate(true)
	await _tap("首页")
	await _tap("再玩一次")
	check(game.page.board==old and game.page.board.n==32,"Never upgrade an existing creation in place")
	game.home()

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.vault.store.sound=false
	var work:Dictionary=game.data.duplicate(true)
	await _campaign()
	await _armor()
	check(game.data==work, "Dedicated maps leave the workshop untouched")
	await _custom()
	game.free()
	await create_timer(.4).timeout
	print("Large field tablet: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

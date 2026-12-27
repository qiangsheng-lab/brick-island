extends "res://tests/support/ui_test.gd"
## Use the live tablet controls, including Android back, touch exploration,
## four-speed cue pauses, the actual skill queue and profile isolation.
const Practice = preload("res://features/battle/campaign_practice.gd")
var p

func _find(label:String) -> Button:
	if is_instance_valid(game.page.get("_modal")):
		for b in game.page._modal.find_children("*","Button",true,false):
			if b.is_visible_in_tree() and (b.name == label or b.text == label or b.tooltip_text == label): return b
	return super._find(label)

func _bounds():
	await process_frame
	await process_frame
	var scope:Control = p._modal if is_instance_valid(p._modal) else p.hud
	var bounds:Rect2 = p.get_global_rect().grow(1.0)
	var buttons := []
	for item in scope.find_children("*","Control",true,false):
		if not item.is_visible_in_tree() or item.is_queued_for_deletion(): continue
		if not is_instance_valid(p._modal) and not item is Button: continue
		check(bounds.encloses(item.get_global_rect()), "Visible " + item.name)
		if not item is Button: continue
		for other in buttons:
			check(not other.intersects(item.get_global_rect().grow(-1)), "No collisions " + item.text)
		buttons.append(item.get_global_rect())

func _point(cell:int):
	var chart:Control = p.study.map
	var at:Vector2 = chart.get_global_rect().position + chart._point(cell)
	var finger := InputEventScreenTouch.new()
	finger.position = at
	finger.index = 1
	for down in [true,false]:
		finger.pressed = down
		root.push_input(finger,true)
		await process_frame

func _prepare():
	var initial:Dictionary = p.board.duplicate(true)
	await _tap("CampaignLesson")
	await _bounds()
	var q = p.study._study.challenge
	check(p.study._section == Practice.READING and q.index >= 0, "Opens the selected reading")
	await _tap("Choice" + str(1 - int(q.card.answer)))
	check(q.answer != q.card.answer and "再想想" in p._modal.find_child("Reason",true,false).text, "Explain the tempting choice")
	await _tap("Choice" + str(q.card.answer))
	check(q.answer == q.card.answer, "Can retry the question")
	await _tap("去看实战任务")
	await _bounds()
	var m = p.study.map
	check(m.finding, "Location game in preview")
	await _point(0)
	check(not m.found() and p.study._section == Practice.MISSION and m.guess == 0, "Wrong point gives a clue")
	await _point(m.find_target())
	check(m.found() and "找到" in p._modal.find_child("MapFeedback",true,false).text, "Finger finds the objective")
	check(p.board == initial and p.sim == null and p._touches.is_empty(), "Reading changes no deployment or camera tool")
	await _tap("兵法小课")
	check(p.study._study.challenge.answer == q.answer, "Choice survives a page change")
	await _tap("实战任务")
	await _tap("开始跟练")
	check(p.study.practice.active() and p.sim.ticks == 0 and p.study.watch.challenge.answer == q.answer, "Start with the chosen plan")

func _to_cue():
	for j in 80:
		if not p.playing: break
		p._clock.advance(.5, p._advance)
	check(not p.playing and p.study.watch.challenge.cue and not p.sim.finished(), "Clock paused at a decision")
	await _bounds()
	var tick:int = p.sim.ticks
	await _tap("PracticeCue")
	check(p.study._section == Practice.MISSION and not p.study.map.finding, "Inspect the live checklist")
	game._back()
	check(not p.playing and p.sim.ticks == tick, "Back respects the teaching pause")

func _classic():
	game.go("campaign")
	await _tap("Chapter2")
	p = game.page
	p.set_process(false)
	await _prepare()
	check(p.playing and game.progress(Practice.STORE).is_empty(), "No award for reading alone")
	p.speed = 4.0
	await _to_cue()
	check(p.sim.ticks == 95 and not p.sim.snap.has("order"), "At four times normal speed the game still stops before an order")
	await _tap("鸣鼓加速")
	check("已安排" in _find("PracticeCue").text and p.study.watch.challenge.times.is_empty(), "Pending command is not progress")
	await _tap("继续")
	for i in 60: p._advance(true)
	var seal := {"classic/1":true}
	check(game.progress(Practice.STORE) == seal and game.progress("campaign").is_empty(), "Separate seal earned before the finish")
	await _tap("PracticeCue")
	await _bounds()
	await _tap("关闭跟练")
	check(p.playing and not p.study.practice.active(), "Can leave guidance without ending the round")
	while not p.sim.finished(): p._advance(true)
	await _bounds()
	var report = p._modal
	await _tap("LessonReport")
	check(p.study.watch.challenge.complete() and not report.visible, "Return to the precise outcome")
	check(p._modal.find_child("StrategySeal",true,false) != null, "Earned name appears on the seal")
	await _bounds()
	game._back()
	check(p._modal == report and report.visible, "Back restores original result")
	game.flush()
	var loaded := Vault.new()
	loaded.open()
	check(loaded.profile().get(Practice.STORE) == seal, "Recorded in a normal version-one save")
	check(not loaded.store.profiles[1].has(Practice.STORE), "A different child does not inherit it")
	var best:Dictionary = game.progress("campaign")
	game.save_progress(Practice.STORE,{})
	await _tap("再看回放")
	while not p.sim.finished(): p._advance(true)
	check(p.study.watch.challenge.complete() and not p.study.practice.active() and game.progress(Practice.STORE).is_empty(), "Classic replay cannot award a seal")
	check(game.progress("campaign") == best, "Unchanged stars")
	await _tap("返回布阵")
	await _tap("开始战役")
	for t in 110: p._advance(true)
	check(p.playing and not p.study.practice.active(), "An ordinary start does not pause")
	await _tap("FieldClass")
	await _tap("实战任务")
	await _tap("开启跟练")
	check(not p.playing and p.study.practice.active(), "Enable coaching at an existing opportunity")
	p._stop()
	game.save_progress(Practice.STORE,seal)

func _dispatch_and_retry():
	await _tap("选关")
	await _tap("快速局")
	check(p.hud.find_child("StrategySeal",true,false) != null, "Same lesson seal across field sizes")
	await _tap("Chapter5")
	await _prepare()
	await _to_cue()
	await _tap("指挥调度")
	await _tap("Squad1")
	await _tap("返回蓝营")
	check("已安排" in _find("PracticeCue").text, "Water delivery order is ready")
	await _tap("继续战役")
	while not p.sim.finished(): p._advance(true)
	await _tap("LessonReport")
	check(p.study.watch.challenge.complete() and game.progress(Practice.STORE).has("classic/4"), "The commanded carrier returned")
	var prior:Dictionary = p.board.duplicate(true)
	await _tap("再练一局")
	check(p.playing and p.sim.ticks == 0 and p.board == prior, "Retry from report with the same formation")
	check(p.study.practice.active() and p.study.watch.challenge.times.is_empty(), "Fresh steps with a retained seal")
	check(not is_instance_valid(p._modal) and not is_instance_valid(p._below_lesson), "No hidden previous report")
	check("首壶 9.0 秒" in p.study.practice.prior_reading, "A retry remembers the last measurement")
	await _to_cue()
	await _tap("PracticeCue")
	await _tap("关闭跟练")
	check(not p.study.practice.active() and not p.playing, "Turning off tips respects the pause")
	check("首壶 9.0 秒" in p.study.practice.prior_reading, "Opting out of hints keeps the comparison")
	await _tap("继续")
	while not p.sim.finished(): p._advance(true)
	await _tap("LessonReport")
	var comparison = p._modal.find_child("PracticeComparison",true,false)
	check(comparison.get_child_count()==2 and "上局" in comparison.get_child(0).text and "本局" in comparison.get_child(1).text, "Two comparable runs")
	await _bounds()
	await _tap("返回战报")
	p._stop()
	check(p.study.practice.prior_reading.is_empty(), "No comparison carried across a formation change")
	p._pick(2)
	p._choose_unit(-1)
	for i in 2: p._place(p.board.units.back()[2])
	await _tap("CampaignLesson")
	await _tap("实战任务")
	check("2 座泡泡塔" in p.study._study.challenge.needs and _find("开始跟练") == null, "Explain how to adapt a custom formation")
	await _tap("返回准备")
	await _tap("开始战役")
	check(p.sim != null and p.playing and p.sim.units.size() == 1, "One-tower campaign remains playable")
	p._stop()

func _strategy():
	await _tap("即时战略")
	p = game.page
	p.set_process(false)
	await _tap("选择战场")
	await _tap("街亭之战")
	await _prepare()
	check(not is_instance_valid(p.guide._coach) and not game.progress("strategy").get("trained",false), "First-time guide still available later")
	await _to_cue()
	await _tap("战法")
	await _tap("鸣鼓加速")
	check(p.sim.front.used == -1 and "已安排" in _find("PracticeCue").text, "Skill is only queued")
	await _tap("撤销")
	check(p.sim.logbook.pending.is_empty() and "已安排" not in _find("PracticeCue").text, "Undo restores the hint")
	await _tap("战法")
	await _tap("鸣鼓加速")
	await _tap("继续")
	for j in 130: p._advance(true)
	check(p.study.watch.challenge.complete(), "Water really arrived")
	await _tap("返回")
	await _tap("结束并看战报")
	await _bounds()
	var book:Dictionary = game.progress(Practice.STORE)
	check(book == {"classic/1":true,"classic/4":true,"rts/4":true}, "Both styles, separate seals")
	var record:Dictionary = game.progress("strategy_campaign")
	check(not record.has(Practice.STORE) and not record.has("challenge"), "Historical command format unchanged")
	await _tap("兵法复盘")
	await _bounds()
	await _tap("返回战报")
	game.save_progress(Practice.STORE,{})
	await _tap("从头回放")
	check(not p.study.practice.active(), "No coaching by default on replay")
	while not p.sim.finished(): p._advance(true)
	await _tap("兵法复盘")
	check(p.study.watch.challenge.complete() and not _find("开启跟练"), "Read-only strategy review")
	check(game.progress(Practice.STORE).is_empty() and game.progress("strategy_campaign") == record, "No award, record or profile change")
	await _tap("返回战报")
	await _tap("返回准备")
	await _tap("选择战场")
	await _tap("定军山之战")
	await _prepare()
	check(not p.playing and p.sim.ticks == 0 and p.sim.logbook.pending.is_empty(), "Start paused to let the child arrange units")
	p._stop()
	game.home()

func _run():
	root.size = Vector2i(1280,800)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _classic()
	root.size = Vector2i(1280,720)
	await _dispatch_and_retry()
	root.size = Vector2i(1024,768)
	await _strategy()
	game.queue_free()
	await process_frame
	print("Campaign lesson tablet: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

extends "res://tests/support/ui_test.gd"
## Work through the same buttons as the tablet. Exercise real finger drags,
## pause restoration, replay isolation and nested Android Back navigation.
var p

func _find(label:String)->Button:
	if is_instance_valid(game.page.get("_modal")):
		for b in game.page._modal.find_children("*","Button",true,false):
			if b.is_visible_in_tree() and (b.text==label or b.tooltip_text==label):return b
	return super._find(label)

func _layout():
	await process_frame
	await process_frame
	var panel:Control=p._modal
	check(panel.name=="BattleClassroom","Classroom in front")
	var bounds:Rect2=p.get_global_rect().grow(1.0)
	var buttons:=[]
	for control in panel.find_children("*","Control",true,false):
		if not control.is_visible_in_tree() or control.is_queued_for_deletion():continue
		check(bounds.encloses(control.get_global_rect()),"On-screen "+str(control.name))
		if not control is Button:continue
		for other in buttons:
			check(not control.get_global_rect().grow(-1).intersects(other.get_global_rect()),"Buttons avoid overlap "+control.text)
		buttons.append(control)

func _drag_map():
	var map:=p.study.map as Control
	var rect:=map.get_global_rect()
	var at:=rect.position+rect.size*Vector2(.52,.41)
	var to:=rect.position+rect.size*Vector2(.85,.2)
	var event:=InputEventScreenTouch.new()
	event.index=2
	event.position=at
	event.pressed=true
	root.push_input(event,true)
	await process_frame
	var drag:=InputEventScreenDrag.new()
	drag.index=2
	drag.position=to
	drag.relative=to-at
	root.push_input(drag,true)
	await process_frame
	event.position=to
	event.pressed=false
	root.push_input(event,true)
	await process_frame
	var n:int=map.sim.n
	check(map.selected==floori(n*.2)*n+floori(n*.85),"Touch and drag reads the correct row and column")
	check(p.study._section==1 and "第" in p.study._tile.text,"Touching the map opens terrain")
	check(p._touches.is_empty() and not p.painting,"No paint or camera drag")

func _preview():
	game.go("campaign")
	await _tap("即时战略")
	p=game.page
	p.set_process(false)
	await _tap("选择战场")
	await _tap("官渡之战")
	var initial:Dictionary=p.prep.preview.snap.duplicate(true)
	await _tap("战场课堂")
	await _layout()
	await _tap("继续等在原地")
	check(p.study._study.answer==1,"Retry a mistaken guess")
	await _tap("送回蓝营")
	check(p.study._study.answer==0,"Correct guess")
	await _drag_map()
	await _tap("比较到这格")
	check(p.study.reader.end==p.study.map.selected,"Compare arbitrary endpoints")
	await _tap("北站")
	check(p.study.reader.end==p.board.posts[0],"A map pin leads to the actual post")
	await _tap("中央")
	await _layout()
	check(p.sim==null and p.prep.preview.snap==initial,"Reading the preview is harmless")
	await _tap("带着目标开局")
	check(p.sim.ticks==0 and p.study.watch.answer==0,"No command is issued on entry")
	await _tap("跳过引导")

func _live():
	var s=p.sim
	p.orders.choose([4])
	p.orders.send("escort",3)
	var before:Dictionary=s.snap.duplicate(true)
	var queue:Array=s.logbook.pending.duplicate(true)
	var selected:Array=p.orders.ids().duplicate()
	await _tap("FieldClass")
	check(not p.playing and _find("单步").disabled,"Modal freezes the round and top row")
	await _tap("战况分析")
	await _layout()
	await _tap("30 秒实验")
	await _tap("我猜能做到")
	await _layout()
	check(p.study.watch.experiment.started==0 and s.ticks==0,"Predict during pause")
	await _drag_map()
	var cell:int=p.study.map.selected
	await _tap("去地图看这里")
	check(p.playing and p.stage.focus==p.stage.cell(cell),"Running state and camera")
	check(s.snap==before and s.logbook.pending==queue and p.orders.ids()==selected,"No command, spending or selection change")
	await _tap("暂停")
	await _tap("FieldClass")
	check(p.study._section==3,"Active experiment reopens directly")
	game._back()
	check(not p.playing and not is_instance_valid(p._modal) and not _find("单步").disabled,"Back preserves pause and restores buttons")
	for i in 301:p._advance(true)
	await _tap("看结果")
	check(p.study.watch.experiment.report_seen and p.study.watch.experiment.stop==300,"Check at exactly thirty seconds")
	await _tap("重新预测 30 秒")
	await _tap("可能来不及")
	await _tap("回到战场")
	for i in 321:p._advance(true)
	await _tap("返回")
	await _tap("结束并看战报")
	var report=p._modal
	await _tap("战后复盘")
	check(p.study._section==2 and not report.visible and p.study.watch.reached>=0,"Report opens the completed lesson")
	await _layout()
	await _tap("实验结果")
	await _layout()
	game._back()
	check(is_instance_valid(report) and report==p._modal and report.visible,"Return to same debrief")
	var record:Dictionary=game.progress("strategy_campaign").duplicate(true)
	check(record.has("study_minute"),"Summary attached only to completed record")
	await _tap("从头回放")
	for i in 51:p._advance(true)
	await _tap("FieldClass")
	await _tap("战况分析")
	await _tap("回到回放")
	check(p.replaying and p.study.watch.previous.is_empty() and game.progress("strategy_campaign")==record,"No profile write while observing replay")
	while not p.sim.finished():p._advance(true)
	await _tap("战后复盘")
	await _tap("返回战报")
	await _tap("返回准备")
	await _tap("开始指挥")
	for i in 604:p._advance(true)
	await _tap("FieldClass")
	await _tap("战况分析")
	check("同图首分钟" in p.study.watch.compare(p.sim),"Second live game teaches a fair comparison")
	await _layout()
	await _tap("回到战场")
	p._stop()
	game.home()

func _classic(tab:String,button:String):
	game.go(tab)
	if game.page.has_method("combat_header"):game._switch_strategy(false)
	p=game.page
	p.set_process(false)
	await _tap(button)
	await _tap("暂停")
	for i in 15:p._advance(true)
	var snap:Dictionary=p.sim.snap.duplicate(true)
	await _tap("FieldClass")
	await _layout()
	if tab=="armor":await _tap("两座各守 10 秒")
	await _drag_map()
	await _layout()
	await _tap("战况分析")
	await _layout()
	await _tap("30 秒实验")
	await _tap("可能来不及")
	await _tap("回到战场")
	check(p.sim.snap==snap and not p.playing,"Classic isolation "+tab)
	for i in 1801:
		if p.sim.finished():break
		p._advance(true)
	if p.sim.finished():
		await _tap("战后复盘")
		await _layout()
		await _tap("返回战报")
		await _tap("返回布阵")
		check(p.sim==null,"Leave classic results")
	else:p._stop()
	game.home()

func _run():
	root.size=Vector2i(1280,720)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _preview()
	await _live()
	root.size=Vector2i(1024,768)
	await _classic("armor","开始对抗")
	root.size=Vector2i(1280,800)
	await _classic("campaign","开始战役")
	await _classic("battle","开始推演")
	game.queue_free()
	await process_frame
	print("Field classroom tablet: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

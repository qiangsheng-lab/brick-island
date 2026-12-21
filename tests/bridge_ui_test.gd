extends SceneTree
## Pointer-driven tablet flow. Only the animation clock is accelerated.
const Vault=preload("res://storage.gd")
var game
var checks:=0
var errors:=0

func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		printerr("Run via tools/test.sh using isolated temporary storage.")
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool, description:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(description)

func _find(label:String)->Button:
	var scope:Node=game.dialog if is_instance_valid(game.dialog) else game
	var fallback:Button
	for b in scope.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion(): continue
		if b.text==label or b.tooltip_text==label or b.name==label: return b
		if b.text.replace(" ","").contains(label.replace(" ","")): fallback=b
	return fallback

func _click(point:Vector2):
	if not root.get_visible_rect().has_point(point):
		check(false,"Tap outside visible area: "+str(point))
		quit(1)
		await process_frame
		return
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
		await process_frame

func _tap(label:String):
	await process_frame
	await process_frame
	var b:=_find(label)
	if not b or b.disabled:
		check(false,"Missing or disabled button: "+label)
		quit(1)
		await process_frame
		return
	await _click(b.get_global_rect().get_center())

func _slot(index:int):
	await process_frame
	var board=game.page.board
	await _click(board.get_global_transform_with_canvas()*board.slot_center(index))

func _matches(expected:Array)->bool:
	var actual:Array=game.page.run.parts
	return actual.size()==expected.size() and expected.all(func(i): return i in actual)

func _drive():
	var p=game.page
	check(p.run.phase=="run","Truck starts moving")
	for i in 6000:
		if p.run.phase!="run" or p.handoff: break
		p._advance(0.05)
	await process_frame
	check(p.run.phase!="run" or p.handoff,"The load test finishes within the time limit")

func _launch():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _tap("工程实验")
	await _tap("造桥挑战")
	check(game.current=="bridge","Engineering opens bridge building")

func _profile(index:int):
	await _tap("家庭档案与设置")
	await _tap("切换档案")
	await _tap(game.vault.store.profiles[index].name)
	check(game.vault.store.active==index and game.current=="studio","Profile change starts at home")

func _practice():
	var p=game.page
	check(p.run.index==0 and p.run.level.n==4 and p.run.level.target==5,"First challenge loads at its target")
	check(p.run.phase=="build" and _matches([0,2,3]),"A single gap in the starter deck")
	await _tap("开始试车")
	check(p.run.phase=="build" and p.board.marked==1,"A missing deck blocks the truck and highlights the gap")
	await _slot(1)
	check(_matches([0,1,2,3]),"Tap closes the deck gap")
	await _tap("撤销")
	check(_matches([0,2,3]),"Undo restores the gap")
	await _tap("重做")
	check(_matches([0,1,2,3]),"Redo restores the deck")
	await _tap("桥面")
	await _slot(4)
	check(_matches([0,1,2,3]),"Selecting deck pieces prevents accidental brace placement")
	await _tap("全部")
	for i in [4,5,6]: await _slot(i)
	check(p.run.parts.size()==p.run.level.budget,"Last available brick is usable")
	check(p.run.frame.effective==4,"Unconnected braces spend bricks but do not reinforce the deck")
	await _slot(7)
	check(_matches([0,1,2,3,4,5,6]),"Budget rejects an extra brace without replacing a piece")
	for i in [4,5,6]: await _slot(i)
	check(_matches([0,1,2,3]),"Dismantling restores available bricks")
	await _tap("开始试车")
	await _tap("暂停")
	var progress:float=p.run.progress
	p._advance(.25)
	check(p.run.paused and p.run.progress==progress,"Pause freezes truck and load")
	await _tap("1 倍速")
	check(p.run.speed==2 and p.run.paused,"Changing speed preserves pause")
	await _tap("继续")
	await _drive()
	check(p.run.phase=="result" and p.run.passed<5,"Unsupported deck fails the target load")
	check(p.run.record.peak<5 and p.run.record.fewest==0,"A failed crossing does not earn a clear record")
	await _tap("继续改造")
	check(p.run.phase=="build" and _matches([0,1,2,3]),"Failure leaves the design editable")
	await _slot(15)
	check(_matches([0,1,2,3,15]),"Central pier added with a tap")
	await _tap("开始试车")
	await _drive()
	check(p.run.phase=="result" and p.run.passed==5,"The pier supports the same truck")
	check(p.run.record.peak==5 and p.run.record.fewest==5,"Personal load and piece-count records updated")

func _profiles():
	game.flush()
	game.free()
	await process_frame
	await _launch()
	check(_matches([0,1,2,3,15]) and game.page.run.record.peak==5,"Bridge and record survive a cold launch")
	await _profile(1)
	await _tap("工程实验")
	await _tap("造桥挑战")
	check(game.current=="bridge","The new profile can open the challenge")
	check(_matches([0,2,3]) and game.page.run.record.peak==0,"Other family member starts with a separate bridge")
	await _slot(1)
	await _profile(0)
	await _tap("工程实验")
	await _tap("造桥挑战")
	check(_matches([0,1,2,3,15]) and game.page.run.record.fewest==5,"Returning to the first profile restores its own design")

func _round(extra:int):
	var p=game.page
	check(p.duel==1 and p.scores.is_empty() and _matches([0,2,3]),"Player one starts with the default challenge")
	await _slot(1)
	await _tap("交卷试车")
	await _drive()
	check(p.duel==2 and p.handoff and _find("我准备好了")!=null,"First submission opens the handover screen")
	await _tap("我准备好了")
	check(not p.handoff and _matches([0,2,3]),"Player two gets a fresh design")
	await _slot(1)
	if extra>=0: await _slot(extra)
	await _tap("交卷试车")
	await _drive()
	check(_find("结束比赛")!=null,"Both submissions lead to the comparison screen")
	check(p.scores.size()==2 and p.scores[0].count==4 and p.scores[1].count==(5 if extra>=0 else 4),"Duel counts both designs separately")

func _duel():
	var p=game.page
	var personal:Dictionary=p.run.record.duplicate(true)
	await _tap("亲子赛")
	await _tap("开始比赛")
	await _round(15)
	check(p.scores[0].load<p.scores[1].load and p.winner==2,"The stronger bridge wins despite using an extra brick")
	await _tap("再比一场")
	await _round(4)
	check(p.scores[0].load==p.scores[1].load and p.winner==1,"A loose brace costs the second player the material tiebreak")
	await _tap("再比一场")
	await _round(-1)
	check(p.scores[0]==p.scores[1] and p.winner==0,"Equal designs draw")
	await _tap("结束比赛")
	check(p.duel==0 and _matches([0,1,2,3,15]),"Ending the duel restores the practice bridge")
	check(p.run.record==personal,"Duel scores never overwrite the personal records")

func _run():
	root.size=Vector2i(1440,900)
	var old:=Vault.new()
	old.open()
	var original:=old.store.duplicate(true)
	old.store.active=0
	old.store.auto_update=false
	old.store.sound=false
	for profile in old.store.profiles: profile.erase("bridges")
	check(old.write(),"Start with an offline legacy save")
	await _launch()
	await _practice()
	await _profiles()
	await _duel()
	await _tap("开始试车")
	await _drive()
	await _tap("下一关")
	check(game.page.run.index==1 and game.page.run.level.n==6,"Next challenge switches to a longer span")
	game.free()
	old.store=original
	old.write()
	await process_frame
	print("Bridge UI: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

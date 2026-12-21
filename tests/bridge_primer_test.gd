extends "res://tests/bridge_ui_test.gd"
## Exercise the same buttons a child taps, without relying on a menu entry.
const Primer=preload("res://features/bridge/bridge_primer.gd")

func _picture()->Primer.Picture:
	for node in game.dialog.find_children("*","Control",true,false):
		if node is Primer.Picture:return node
	return null

func _readout(line:String)->bool:
	for label in game.dialog.find_children("*","Label",true,false):
		if label.text==line and label.is_visible_in_tree():return true
	return false

func _example(topic:int,changed:bool):
	await process_frame
	await process_frame
	var pic:=_picture()
	check(pic!=null and pic.topic==topic,"The selected diagram is visible")
	check(_find("动手实验")!=null,"An experiment is offered on each page")
	for button in game.dialog.find_children("*","Button",true,false):
		check(root.get_visible_rect().encloses(button.get_global_rect()),"Button fits on screen: "+button.text)
	var f:Dictionary=pic.run.frame
	match topic:
		0:
			check(pic.run.tested==5 and is_equal_approx(f.reactions[0],3.88 if changed else 2.63),"Left support carries more near the left bank")
			check(is_equal_approx(f.reactions[0]+f.reactions[4],5.26) and _readout("两岸一共托住 5.26"),"Support forces include the bridge's own weight")
		1:
			var sag:float=f.dy.slice(0,5).max()
			check(pic.run.tested==5 and (sag<.002 if changed else sag>.06),"Adding a pier reduces sag at the same truck position and weight")
			check(_readout("最大挠度 %.4f 格"%sag),"Displacement label uses unscaled grid units")
		2:
			check(f.effective==(13 if changed else 6),"The missing tie prevents truss action")
			check((f.axial[2]<0 and f.axial[19]>0) if changed else is_zero_approx(f.axial[19]),"Connected bottom tie in tension, upper deck in compression")
			check(_readout("底部横梁拉力 %.2f"%f.axial[19]),"Tie readout matches the bar")
		3:
			check(f.ok!=changed and f.frames.all(func(frame):return frame.peak<=f.peak),"The extra load crosses the limit in a full scan")
			check(_readout(("超出上限 %.1f%%" if changed else "还剩 %.1f%% 的余量")%absf(100-100*f.peak)),"Percentage uses the correct side of the limit")

func _run():
	root.size=Vector2i(1440,900)
	var save:=Vault.new()
	save.open()
	var original:=save.store.duplicate(true)
	save.store.auto_update=false
	save.store.sound=false
	save.profile().erase("bridges")
	check(save.write(),"Use a fresh offline bridge notebook")
	await _launch()
	var page=game.page
	await _slot(1)
	var draft:Dictionary=page.run.save_data()
	var notebook:Dictionary=page._notebook.duplicate(true)
	var history:Array=page.run.undo_stack.duplicate(true)
	Primer.open(page)
	for topic in Primer.TOPICS.size():
		if topic>0:await _tap("下一页")
		await _example(topic,false)
		await _tap(Primer.PAIRS[topic][1])
		await _example(topic,true)
	await _tap(Primer.TOPICS[0])
	await _example(0,false)
	await _tap(Primer.TOPICS[2])
	await _example(2,false)
	await _tap("") # The title bar's icon-only close button.
	check(not is_instance_valid(game.dialog),"Close returns to the draft")
	if page.has_method("_open_lesson"):
		for topic in Primer.TOPICS.size():
			await _tap("造桥原理")
			await _tap(Primer.TOPICS[topic])
			await _tap("动手实验")
			check(not is_instance_valid(game.dialog) and page.lab.lesson==topic,"Jump directly to the matching lab topic")
			await _tap("返回造桥")
	check(page.run.phase=="build" and page.run.save_data()==draft and page.run.undo_stack==history,"Exploring examples preserves the bridge and undo history")
	check(page._notebook==notebook,"No lesson or personal record changes")
	game.free()
	save.store=original
	save.write()
	await process_frame
	print("Bridge primer: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

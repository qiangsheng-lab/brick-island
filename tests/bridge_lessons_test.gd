extends "res://tests/bridge_ui_test.gd"
## Reuse the tablet click driver, isolated storage guard and test clock.
const ANSWERS=["左岸","桥中央","被拉长","平时装 10"]
const MODES=["支撑力","拉与压","看弯曲"]

func _complete()->bool:
	# JSON stores integral lesson indices as floating point values after a restart.
	var lessons:Array=game.page._notebook.get("learned",[])
	return lessons.size()==4 and range(4).all(func(i):return lessons[i]==i)

func _says(fragment:String)->bool:
	var scope:Node=game.dialog if is_instance_valid(game.dialog) else game.page.lab.col
	for label in scope.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text.contains(fragment):return true
	return false

func _gapped():
	var p=game.page
	await _tap("工程实验室")
	await _tap("我的桥")
	check(not p.lab.ready_deck and p.lab.view.gap()==-1 and _find("我的设计").disabled,"A temporary deck supports experiments when my deck has gaps")
	check(_says("缺口") and _says("临时桥面"),"The lab explains why my unfinished bridge was replaced")
	await _tap("继续造桥")
	check(_matches([0,2,3]) and p.run.gap()==1,"Temporary deck does not fill the gap in my draft")

func _change_weight(delta:int):
	await process_frame
	await process_frame
	var lab=game.page.lab
	var controls:Array=[]
	for b in lab.col.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.text.is_empty():controls.append(b)
	check(controls.size()==2,"The load has a plus and minus control")
	if controls.size()!=2:return
	var original:int=lab.view.tested
	var x:float=lab.view.frame.x
	await _click(controls[int(delta>0)].get_global_rect().get_center())
	check(lab.view.tested==original+delta and lab.view.frame.x==x,"Adjusting the test weight leaves the truck where I put it")

func _move_truck(ratio:float):
	await process_frame
	var lab=game.page.lab
	var diagram=lab.diagram
	var point:Vector2=diagram.size*Vector2(ratio,.44)
	await _click(diagram.get_global_transform_with_canvas()*point)
	var n:int=lab.view.level.n
	var expected:=clampf((ratio-.13)*n/.74,.5,n-.5)
	var frame:Dictionary=lab.view.frame
	check(absf(frame.x-expected)<.01,"Tap moves the truck, keeping both wheels on the bridge")
	var supported:=0.0
	var applied:=0.0
	for force in frame.reactions:supported+=force
	for weight in frame.weights:applied+=weight
	check(is_equal_approx(supported,applied),"Displayed supports balance the live load and bridge weight")

func _notes():
	var lab=game.page.lab
	var frame:Dictionary=lab.view.frame
	var moment:=0.0
	for i in frame.weights.size():moment+=i*frame.weights[i]
	await _tap("工程笔记")
	check(_says("卡车重 %d"%lab.view.tested) and _says("力矩为 %.2f"%moment),"Notes use the actual truck weight and moment about the left bank")
	check(_says("游戏单位") and _says("真实造桥"),"Notes explain the limits of this educational model")
	await _tap("回去做实验")
	check(not is_instance_valid(game.dialog) and lab.view.frame==frame,"Closing the notes preserves the current experiment")

func _inspect():
	var p=game.page
	var lab=p.lab
	check(lab.lesson==4 and lab.view.phase=="inspect","Free exploration opens with a static truck")
	check(lab.view!=p.run and lab.view.parts==p.run.parts,"Free exploration uses a copy of my bridge")
	for i in [1,2,0]:
		await _tap(MODES[i])
		check(lab.diagram.mode==i,"Diagram switches to "+MODES[i])
		check(lab.readout.text.contains(["支撑力","拉力","弯矩"][i]) and not lab.explain.text.is_empty(),"Explanation and readout follow the selected diagram")
	await _move_truck(.04)
	var left:float=lab.view.frame.reactions[0]
	await _move_truck(.96)
	check(lab.view.frame.reactions[0]<left,"Moving to the right changes the support forces")
	await _move_truck(.38)
	var pos:float=lab.view.frame.x
	await _change_weight(1)
	await _tap("纯桥面")
	check(lab.view.frame.x==pos and lab.view.parts==range(4) and lab.view.tested==6,"Bare deck comparison preserves position and test weight")
	await _tap("我的设计")
	check(lab.view.frame.x==pos and lab.view.parts==p.run.parts and lab.view.tested==6,"Reinforced comparison uses the same position and weight")
	await _notes()
	await _change_weight(-1)
	await _tap("移到中央")
	check(lab.view.frame.x==2 and lab.verdict.text.contains("有效 5 块"),"Return to the centre and see the effective brick count")
	check(lab.view.frame.reactions[2]>0 and lab.view.frame.axial[15]<0,"The central pier pushes up and is in compression")
	await _change_weight(1)

func _comparison(i:int,before:Dictionary,after:Dictionary):
	match i:
		0:check(after.reactions[0]>before.reactions[0],"Left bank carries more when the truck moves closer")
		1:check(after.dy[2]<before.dy[2],"The central pier reduces midspan deflection")
		2:check(after.effective>before.effective and after.axial[20]>0,"The restored lower chord works in tension")
		3:check(before.ok and not after.ok,"The load with reserve passes and the heavier load overloads the bridge")

func _lessons():
	var p=game.page
	var draft:Dictionary=p.run.save_data()
	await _tap("工程实验室")
	var lab=p.lab
	check(p._notebook.get("learned",[]).is_empty(),"Opening the lab earns no credit by itself")
	for i in ANSWERS.size():
		check(lab.lesson==i and lab.view.phase=="inspect","Experiment %d opens in inspection mode"%(i+1))
		check(_says("先猜") and _says("选一个答案"),"Explain how to unlock the comparison")
		await _tap(ANSWERS[i])
		check(p._notebook.learned==range(i+1),"Experiment %d is saved when answered"%(i+1))
		check(_says("猜对") and _says(ANSWERS[i]),"Correct feedback names the answer")
		await _tap("看原来")
		var before:Dictionary=lab.view.frame.duplicate(true)
		await _tap("看变化")
		_comparison(i,before,lab.view.frame)
		check(p.run.phase=="build" and p.run.save_data()==draft,"Examples leave the student's draft and records unchanged")
		await _tap("下个实验" if i<3 else "研究我的桥")
	await _inspect()
	await _tap("返回造桥")
	check(p.run.phase=="build" and p.run.save_data()==draft,"Return to the original design")
	await _tap("撤销")
	check(_matches([0,1,2,3]),"Original edit history remains available")
	await _tap("重做")
	check(p.run.save_data()==draft,"Restoring the pier restores the pre-lab draft")

func _result():
	var p=game.page
	await _tap("开始试车")
	await _tap("工程实验室")
	var progress:float=p.run.progress
	await _move_truck(.66)
	check(p.lab.lesson==4 and p.run.progress==progress,"The running test waits while the truck is inspected")
	await _tap("返回造桥")
	await _drive()
	check(p.run.phase=="result" and p.run.passed==5,"Practice bridge reaches the target before inspection")
	var saved:Dictionary=p.run.save_data()
	var report:Dictionary=p.run.report.duplicate(true)
	await _tap("看原理")
	await _inspect()
	await _tap("返回造桥")
	check(p.run.phase=="result" and p.run.report==report,"Return to the same truck test and peak stress")
	check(p.run.save_data()==saved and p.run.record.peak==5,"Free exploration cannot earn a practice record")

func _replay():
	game.flush()
	game.free()
	await process_frame
	await _launch()
	var p=game.page
	check(_complete() and p.run.record.peak==5,"Cold launch restores lesson progress alongside practice records")
	await _tap("工程实验室")
	check(p.lab.lesson==0 and p.lab._learned==range(4),"Completed experiments can be replayed")
	await _tap("右岸")
	check(_says("一起验证") and _says("左岸") and not _says("猜对"),"A wrong guess offers an explanation and the correct answer")
	await _tap("看原来")
	await _tap("看变化")
	check(p.lab.view.frame.x==1,"A wrong answer still allows the experiment")
	await _tap("返回造桥")
	check(_complete(),"Replaying earns no duplicate completion")
	await _profile(1)
	await _tap("工程实验")
	await _tap("造桥挑战")
	check(game.page._notebook.get("learned",[]).is_empty(),"Lesson progress is private to each family profile")

func _run():
	root.size=Vector2i(1440,900)
	var old:=Vault.new()
	old.open()
	var original:=old.store.duplicate(true)
	old.store.active=0
	old.store.auto_update=false
	old.store.sound=false
	for profile in old.store.profiles:profile.erase("bridges")
	check(old.write(),"Start with an offline profile without lesson data")
	await _launch()
	await _gapped()
	await _slot(1)
	await _slot(15)
	await _lessons()
	await _result()
	await _replay()
	game.free()
	old.store=original
	old.write()
	await process_frame
	print("Bridge lessons: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

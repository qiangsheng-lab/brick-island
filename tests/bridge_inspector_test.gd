extends "res://tests/bridge_ui_test.gd"
## Inspecting a bridge must illustrate the exact scoring model without
## changing the draft, scoring a crossing, or consuming a paused trial.
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Forces=preload("res://features/bridge/bridge_forces.gd")
const Session=preload("res://features/bridge/bridge_session.gd")

func _dialog_has(value:String)->bool:
	for label in game.dialog.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and value in label.text:return true
	return false

func _calculations():
	check(Forces.percent(.9999)=="<100%" and Forces.percent(1.0)=="100%" and Forces.percent(1.0001)==">100%","Limit rounding respects pass/fail")
	var view:=Session.new()
	for k in Rules.levels().size():
		view.setup(k)
		var n:int=view.level.n
		for parts in [range(n),Rules.solution(view.level)]:
			view.parts=parts
			var model:=Rules.prepare(view.level,parts,view.level.target)
			for x in [-.32,0.0,.46,1.68,n*.5,n-.28,n+.32]:
				view.frame=Rules.at(model,x)
				var totals:=Forces.balance(view.frame)
				check(is_equal_approx(totals.up-totals.hold,totals.total),"Signed support forces balance every load")
				check(is_equal_approx(totals.counter,totals.clockwise),"Signed moments balance about the left bank")
				for id in parts:
					var d:=Forces.info(view,id)
					var ratio:float=maxf(d.strength,d.sag_ratio) if d.kind=="deck" else d.axial_ratio
					check(d.active and is_equal_approx(ratio,view.frame.stress[id]),"The displayed calculation reconstructs the actual usage")
	view.setup(3)
	view.frame=Rules.analyze(view.level,range(8),6,4.0)
	check(Forces.info(view,view.frame.weak).governs=="sag","A deflection failure describes displacement")
	view.setup(0)
	view.frame=Rules.analyze(view.level,[0,1,2,3,4],5,2.0)
	check(not Forces.info(view,4).active and view.frame.dead_load>4*Rules.DECK_WEIGHT,"A dangling diagonal adds weight but no stiffness")

func _incomplete():
	var p=game.page
	var before:Dictionary=p.run.save_data()
	await _tap("受力分析")
	check(p.lab.temporary and p.lab.view.parts==range(4),"A gapped draft uses a complete example")
	await _tap("对比搭法")
	check(not _dialog_has("我搭的桥"),"A gapped draft is never attributed a score")
	await _tap("看参考桥")
	check(p.lab.reference and p.lab.view.parts.has(15),"Reference is available on the first visit")
	await _tap("返回造桥")
	check(p.run.save_data()==before and p.run.undo_stack.is_empty(),"Preview never fills the gap, changes a record or makes an undo entry")

func _trial():
	var p=game.page
	await _slot(1)
	await _tap("开始试车")
	p._advance(.24)
	var x:float=p.run.frame.x
	var live:=Forces.balance(p.run.frame)
	check(is_equal_approx(live.truck,2.5) and is_equal_approx(live.total,2.76),"Only the front axle has arrived")
	var exact:=Rules.analyze(p.run.level,p.run.parts,p.run.tested,x)
	check(p.run.frame==exact,"A moving truck gives exact reactions and stresses between samples")
	await _tap("受力分析")
	check(p.lab.view.frame==exact,"Inspector opens at the actual truck position")
	var before:Dictionary=p.run.save_data()
	p._advance(80)
	check(p.run.frame.x==x and p.run.phase=="run","Analysis freezes the trial without toggling pause")
	var trace=p.lab.trace
	await _click(trace.get_global_transform_with_canvas()*trace._axis().get_center())
	check(is_equal_approx(p.lab.view.frame.x,2.0),"Tapping the graph moves the truck")
	await _tap("定位全程峰值")
	var f:Dictionary=p.lab.view.frame
	check(is_equal_approx(f.x,1.68) and f.weak==1 and p.lab._usage.text=="114%","Peak locates the second deck segment")
	await _tap("怎么算的")
	check(_dialog_has("4.330") and _dialog_has("114%") and _dialog_has("44%"),"The calculation distinguishes strength from sag")
	await _tap("返回受力分析")
	await _tap("对比搭法")
	check(_dialog_has("全程峰值 114%") and _dialog_has("全程峰值 38%"),"Like-for-like comparison with the central pier")
	await _tap("看参考桥")
	check(p.lab.view.frame.x==f.x and p.lab.view.tested==5 and p.lab.view.report.ok,"Reference retains position and load")
	check(Forces.balance(p.lab.view.frame).hold>.04,"The end fastening can pull down")
	await _tap("对比搭法")
	await _tap("看我的桥")
	check(p.lab.view.frame==f,"Returning to the draft restores its analysis")
	await _tap("返回造桥")
	check(p.run.frame.x==x and p.run.save_data()==before and not p.run.paused,"Close resumes without changing the trial")
	await _tap("暂停")
	await _tap("受力分析")
	await _tap("返回造桥")
	check(p.run.paused and p.run.frame.x==x,"An explicit pause persists")
	await _tap("继续")
	await _drive()
	check(p.run.phase=="result" and not p.run.report.ok and p.run.record.peak==0,"Only the original failed crossing was scored")
	await _tap("受力分析")
	check(p.lab.view.frame==f,"A completed test opens at its peak")
	await _tap("返回造桥")

func _members():
	var p=game.page
	p._level(1)
	p.run.replace(Rules.solution(p.run.level))
	p._update_panel()
	var before:Dictionary=p.run.save_data()
	await _tap("受力分析")
	var lab=p.lab
	var diagram=lab.diagram
	var slot:Dictionary=lab.view.slots[20]
	var mid:Vector2=diagram._location(slot.a).lerp(diagram._location(slot.b),.5)
	await _click(diagram.get_global_transform_with_canvas()*mid)
	check(lab.locked==20 and diagram.mode==1 and "拉力" in lab._amounts.text,"Tap a lower chord to see tension")
	await _tap("怎么算的")
	check(_dialog_has("拉力") and _dialog_has("20%"),"Lower chord calculation uses its axial capacity")
	await _tap("返回受力分析")
	lab._move(.68)
	check(lab.locked==20 and diagram.selected_part==20 and lab.view.frame.weak!=20,"Scrubbing retains the selected member")
	await _tap("跟随最吃力的积木")
	check(lab.locked<0 and diagram.selected_part==lab.view.frame.weak,"Follow returns to the governing member")
	await _tap("锁定这块积木")
	var id:int=lab.locked
	await _tap("看弯曲")
	await _tap("移到中央")
	check(id>=0 and lab.locked==id and diagram.mode==2,"Lock survives a change of mode and truck position")
	await _tap("返回造桥")
	check(p.run.save_data()==before and p.run.undo_stack.size()==1,"Inspecting the truss leaves all edits intact")

func _run():
	_calculations()
	root.size=Vector2i(1440,900)
	await _launch()
	game.page.set_process(false)
	await _incomplete()
	await _trial()
	await _members()
	game.free()
	await create_timer(.4).timeout
	print("Bridge inspector: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

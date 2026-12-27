extends "res://tests/support/ui_test.gd"
## Exercise actual tablet controls. Only the fixed clock and hold time are
## stepped directly, so a slow CI machine cannot accidentally drag a button.
const Arena=preload("res://core/strategy/strategy_map.gd")
const Records=preload("res://core/strategy/records.gd")
var p

func _find(label:String)->Button:
	var modal=game.page.get("_modal")
	if not is_instance_valid(modal) and game.page.has_method("combat_header"):modal=game.page.orders.wheel
	if not is_instance_valid(modal):return super._find(label)
	var fallback:Button
	for b in modal.find_children("*","Button",true,false):
		if b.text==label or b.tooltip_text==label:return b
		if label in b.text:fallback=b
	return fallback

func _touch(id:int,at:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=down
	root.push_input(e,true)
	await process_frame

func _move(id:int,at:Vector2,delta:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=at+delta
	e.relative=delta
	root.push_input(e,true)
	await process_frame

func point(pos:Vector3)->Vector2:
	return p.canvas.get_global_transform_with_canvas()*p.stage.cam.unproject_position(pos)

func cell(index:int)->Vector2:
	return point(p.stage.cell(index)+Vector3.UP*.02)

func unit(id:int)->Vector2:
	return point(p.stage.pawns[id].root.position+Vector3.UP*.55)

func layout():
	await process_frame
	await process_frame
	var rect:=root.get_visible_rect().grow(1)
	var active:=[]
	for b in game.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion():continue
		if is_instance_valid(p._modal) and not p._modal.is_ancestor_of(b):continue
		check(rect.encloses(b.get_global_rect()),"On-screen "+b.text)
		for other in active:check(not b.get_global_rect().grow(-1).intersects(other.get_global_rect()),"Overlap "+b.text+" / "+other.text)
		active.append(b)

func _campaign():
	game.save_progress("campaign",{"0":{"stars":2,"ticks":68}})
	game.go("campaign")
	await _tap("即时战略")
	p=game.page
	p.set_process(false)
	check(p.prep.chapter==0 and p.board.n==64,"New large campaign")
	await _tap("选择战场")
	await _tap("官渡之战")
	await _tap("标准")
	await _tap("战役简报")
	await layout()
	await _tap("明白了")
	await _tap("开始指挥")
	check(p.sim!=null and is_instance_valid(p.guide._coach),"New player guide")
	await _tap("跳过引导")
	await _tap("暂停")
	var engineer:=unit(1)
	await _touch(0,engineer,true)
	p.pointer.step(.5)
	await _touch(0,engineer,false)
	check(is_instance_valid(p.orders.wheel) and _find("采集")!=null and _find("抢修")!=null and _find("集火")==null,"Engineer shortcuts reflect actual tasks")
	await _tap("建造")
	await _tap("车辆工厂")
	check(p.orders.action=="build","Choose placement")
	await _click(cell(p.sim.board.marks[0]))
	check(not p.orders.problem.is_empty() and _find("确认建造").disabled,"Blocked landmark")
	await _click(cell(1674))
	await _tap("确认建造")
	check(p.sim.logbook.pending.size()==1 and p.sim.economy.stock[0]==200,"Reserve before execution")
	await _tap("撤销")
	check(p.sim.logbook.pending.is_empty(),"Undo placement")
	await _tap("建造")
	await _tap("车辆工厂")
	await _click(cell(1674))
	await _tap("确认建造")
	await _tap("单步")
	check(p.sim.units[10].left>0 and p.sim.economy.stock[0]==100,"Begin site")
	for j in 240:p._advance()
	await _click(unit(10))
	check(p.orders.site==10,"Pick complete factory")
	var factory:=unit(10)
	await _touch(0,factory,true)
	p.pointer.step(.5)
	await _touch(0,factory,false)
	await _tap("生产")
	check(_find("生产自制战车")!=null,"Factory shortcut opens its own queue")
	await _tap("生产自制战车")
	check(p.desk.pop.text=="人口 5/16" and p.sim.units[10].queue.is_empty(),"Header includes reserved population while paused")
	check(_find("生产重型坦克").disabled and "还需" in _find("生产重型坦克").text,"Show missing bricks before ordering")
	await layout()
	await _tap("完成安排")
	await _tap("单步")
	check(p.sim.units[10].queue.size()==1,"Produce personal car")
	await _tap("战法")
	await _tap("鸣鼓加速")
	await _tap("单步")
	check(p.sim.front.used==0,"Apply strategy skill")
	await _tap("战况")
	await layout()
	p._close_popup()
	await _tap("返回")
	await _tap("结束并看战报")
	check(game.progress("campaign")=={"0":{"stars":2,"ticks":68}},"Classic medals unchanged")
	await _tap("返回准备")
	game.flush()
	var vault:=Vault.new()
	vault.open()
	check(Records.valid(vault.profile().strategy_campaign,"campaign"),"Playable after JSON restart")
	await _tap("上局回放")
	check(p.replaying and not is_instance_valid(p.guide._coach) and not p.hud.find_children("*","Button",true,false).any(func(b):return b.text=="建造"),"Read-only playback")
	var count:int=p.sim.snap.commands.size()
	await _click(unit(4))
	await _click(cell(p.sim.board.marks[0]))
	check(p.sim.snap.commands.size()==count and p.sim.logbook.pending.is_empty(),"No commands on replay taps")
	while not p.sim.finished():p._advance()
	check(p.pause_button.text=="战报","The finished header reopens the report")
	check(p.sim.ticks==243 and p.sim.front.used==0 and p.sim.units[10].queue.size()==1,"Playback ends at saved tick")
	await _tap("返回准备")
	await _tap("开始指挥")
	await _tap("暂停")
	await _tap("生产")
	await _tap("生产机器人")
	await _tap("完成安排")
	await _tap("返回")
	await _tap("结束并看战报")
	check(not p.desk.dock.visible and p.sim.logbook.pending.is_empty() and p.sim.economy.stock[0]==200,"Aborted plans vanish without a charge")
	check(_find("从头回放")==null and p.prep.last.end_tick==243,"Do not mislabel the previous replay as a zero-tick match")
	await _tap("返回准备")
	await _tap("原玩法")
	check(game.page.chapter==1 and game.page.field_size==64,"Carry chapter into classic")
	game.home()

func _gestures():
	game.go("armor")
	await _tap("即时战略")
	p=game.page
	p.set_process(false)
	await _tap("紧凑")
	await _tap("选择战场")
	await _tap("赤沙油田")
	await _tap("挑战")
	await _tap("开始指挥")
	await _tap("暂停")
	check(p.sim.level==2 and p.sim.n==32 and p.sim.board.flags.size()==3,"Three beacons")
	for size in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1280,800)]:
		root.size=size
		await process_frame
		await layout()
	var start:Vector2=unit(4)
	await _touch(0,start,true)
	await _touch(0,start,false)
	check(p.orders.ids()==[4],"Touch selects a tank")
	await layout()
	await _touch(0,start,true)
	p.pointer.step(.5)
	await _touch(0,start,false)
	check(is_instance_valid(p.orders.wheel),"Long press opens wheel")
	await _tap("防守")
	check(p.sim.logbook.pending[0].action=="guard","Radial menu issues order")
	await _tap("撤销")
	var a:=cell(p.sim.board.marks[0])-Vector2(170,130)
	var delta:=Vector2(363,271)
	await _touch(1,a,true)
	p.pointer.step(.45)
	await _move(1,a,delta)
	await _touch(1,a+delta,false)
	check(p.orders.ids().size()>=2,"Hold-drag selects several blue units")
	var list:Array=p.orders.ids().duplicate()
	var squad:Vector2=p.desk.groups[0].get_global_rect().get_center()
	await _touch(0,squad,true)
	p.desk.step(.6)
	await _touch(0,squad,false)
	check(p.orders.group.slots[0]==list,"Store group")
	await _tap("回基地")
	await _click(squad)
	check(p.orders.ids()==list,"Recall group")
	await _tap("纵队")
	await _tap("排队关")
	check(p.orders.group.form==1 and p.orders.group.append,"Formation and queue toggle")
	var pos:=p.get_global_rect().get_center() as Vector2
	var before:float=p.stage.yaw
	await _touch(0,pos,true)
	await _touch(1,pos+Vector2.RIGHT*100,true)
	await _move(1,pos+Vector2.RIGHT*100,Vector2(45,31))
	await _touch(1,pos+Vector2(145,31),false)
	await _touch(0,pos,false)
	check(not is_equal_approx(before,p.stage.yaw) and p.sim.logbook.pending.is_empty(),"Pinch/rotation without orders")
	var map=p.hud.find_child("FieldMinimap",true,false)
	await _click(map.get_global_rect().get_center())
	check(p.stage.focus.x==16 and p.sim.logbook.pending.is_empty(),"Small-field minimap navigation only")
	await _tap("全图")
	await _tap("进攻")
	await _click(cell(p.sim.board.flags[0]))
	check(p.sim.logbook.pending.size()==1,"Free attack route to another flank")
	p.sim.units[3].hp=5
	p.sim.units[4].hp=10
	p.sim.report(0,"另一处事件",p.sim.board.flags[0])
	p._update_score()
	await _tap("待援 2")
	var casualty:int=p.orders.ids()[0]
	check(casualty in [3,4] and p.stage.focus==p.stage.cell(p.sim.grid.cell_at(p.sim.units[casualty].pos)),"Find damage even after a different alert")
	await _tap("待援 2")
	check(p.orders.ids().size()==1 and p.orders.ids()[0]!=casualty and p.sim.logbook.pending.size()==1,"Cycle without issuing orders")
	await _tap("更多")
	await _tap("原地维修")
	check(p.sim.logbook.pending.back().action=="service","Plan a field repair from the selected unit")
	await _tap("返回")
	await _tap("结束并看战报")
	await _tap("返回准备")
	game.home()
	game.open_recent()
	check(game.page.has_method("combat_header") and game.page.prep.field==1 and game.page.prep.level==2 and game.page.board.n==32,"Recent strategy scenario")
	game.home()

func _maps():
	var old:=Arena.World.create_map(64,true)
	old.mode=4
	game.data.world=old
	game.data.world_replay={"legacy":true}
	game.go("battle")
	await _tap("即时战略")
	p=game.page
	p.set_process(false)
	var original:Dictionary=old.duplicate(true)
	await _tap("选择任务")
	await _tap("城堡占点")
	check(p.board.mode==1 and old==original,"Preview never overwrites classic setup")
	await _tap("编辑地图与战略地标")
	p=game.page
	await _tap("战略地标")
	await _tap("蓝队资源")
	var target:=29*64+12
	await _click(cell(target))
	check(Arena.pins(p.board)[0]==target,"Position strategic resource")
	p._restore(true)
	check(Arena.pins(p.board)[0]==-1,"Undo pin")
	p._restore(false)
	check(Arena.pins(p.board)[0]==target,"Redo pin")
	await _tap("水域")
	await _click(cell(target))
	check(p.board.tiles[target]!=0,"Painting cannot flood a pin")
	await _tap("返回")
	p=game.page
	p.set_process(false)
	check(p.prep.mode==1 and p.board.mines[0]==target,"Back from editor updates private preview")
	await _tap("开始指挥")
	await _tap("暂停")
	await _tap("单步")
	await _tap("返回")
	await _tap("结束并看战报")
	await _tap("返回准备")
	check(game.data.world_replay=={"legacy":true} and game.data.world.mode==4,"Separate world replay and task")
	await _tap("选择任务")
	await _tap("建材运输")
	await _tap("开始指挥")
	p.guide.begin(true)
	for j in 5:p.guide._advance()
	check("供料线" in p.guide._title.text,"Final lesson fits the peaceful supply mission")
	p.sim.post_owners=[0,0]
	p.guide.update()
	check(p.guide._coach==null,"Supply guide can be completed without damage")
	await _tap("返回")
	await _tap("结束并看战报")
	await _tap("返回准备")
	game.home()
	game._profile(1)
	game.go("armor")
	check(not game.page.has_method("combat_header"),"New sibling profile starts in classic")
	game.home()

func _run():
	root.size=Vector2i(1280,800)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _campaign()
	await _gestures()
	await _maps()
	game.queue_free()
	await process_frame
	print("Strategy tablet: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

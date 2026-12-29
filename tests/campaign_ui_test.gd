extends "res://tests/support/ui_test.gd"
## Exercise the real buttons, projected battlefield coordinates and a shared tablet profile.
const Missions=preload("res://core/simulation/campaign_rules.gd")
var p

func _find(label:String)->Button:
	# The debrief and the obscured HUD both have a return button.
	if is_instance_valid(game.page.get("_modal")):
		for b in game.page._modal.find_children("*","Button",true,false):
			if b.text==label:return b
	return super._find(label)

func _bounds():
	await process_frame
	await process_frame
	for b in p.find_children("*","Button",true,false):
		if not b.is_visible_in_tree():continue
		check(root.get_visible_rect().encloses(b.get_global_rect()),"Onscreen: "+b.text)

func _tile(id:int):
	var pt:Vector2=p.stage.cam.unproject_position(p.stage.cell(id)+Vector3.UP*.03)
	await _click(p.canvas.get_global_transform_with_canvas()*pt)

func _finish_round():
	for i in 901:
		if not p.sim.result.is_empty():break
		p._advance()
	check(not p.playing and is_instance_valid(p._modal),"Round reaches debrief")

func _ordinary_match():
	await _tap("游戏乐园")
	await _tap("自定义推演")
	await _tap("水晶争夺")
	check(game.current=="battle" and game.page.board.mode==0,"A custom task opens deployment")
	game.page.set_process(false)
	await _tap("开始推演")
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	check(game.page.sim==null and game.data.has("world_replay"),"Back to deployment with a saved custom replay")

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _ordinary_match()
	game.data.title="不改我的地图"
	game.data.world.name="我的训练场"
	var original:Dictionary=game.data.duplicate(true)
	await _tap("换玩法")
	await _tap("经典战役")
	p=game.page
	p.set_process(false)
	check(game.current=="campaign" and p.chapter==-1,"Campaign opens separately")
	await _bounds()
	await _tap("快速局")
	await _tap("井陉之战")
	check(p.chapter==0 and p.board.name=="井陉之战","Playing first challenge")
	await _bounds()
	await _tap("战役故事")
	await _bounds()
	await _tap("回到布阵")
	await _tap("夺星条件")
	await _tap("知道了")
	await _tap("提示")
	await _tap("去试一试")
	await _tap("上路")
	check(p.route==1,"Select route")
	await _tap("战役配车")
	await _tap("我的作品")
	check(p.own and p._sides[0].parts==original.parts and p.route==0,"Use workshop kit without replacing work")
	await _tap("我的作品")
	await _tap("战役配车")
	check(not p.own and p._sides[0].parts!=original.parts,"Restores powered kit")
	var initial:Array=p.board.units.duplicate(true)
	await _tap("移除")
	await _tile(16*32+7)
	check(Missions.spent(p.board)==4,"Tap on blue vehicle refunds cost")
	await _tap("运输车")
	await _tile(16*32+8)
	check(Missions.index_at(p.board,16*32+8)>=0 and Missions.spent(p.board)==7,"New position")
	await _tap("撤销")
	await _tap("撤销")
	check(p.board.units==initial,"Undo both edits")
	await _tap("开始战役")
	await _bounds()
	check(p.weapon_hud.visible and not p.weapon_hud.get_global_rect().intersects(p._orders[0].get_parent().get_parent().get_global_rect()),"Command buttons leave weapon meters visible")
	await _tap("暂停")
	await _tap("鸣鼓加速")
	check(p.sim.order_used() and p._orders[1].disabled and not p.playing,"One order while paused")
	await _tap("单步")
	check(p.sim.ticks==1 and p.sim.active_ticks()==59,"Advance one turn")
	_finish_round()
	var live=p.sim
	var record:Dictionary=game.vault.profile().campaign.duplicate(true)
	check(game.vault.profile().badges.get("campaign",false),"A pass earns the campaign challenge")
	check(record["0"].stars==3 and live.units[0].hold,"Passed and stored")
	for i in p.stage.pawns.size():
		if not live.units[i].hold:continue
		for j in i:
			if live.units[j].hold:
				check(p.stage.pawns[i].root.position.distance_to(p.stage.pawns[j].root.position)>.5,"Flag holders stay visible")
	await _bounds()
	game.vault.profile().badges.erase("campaign")
	await _tap("再看回放")
	check(p.replaying and p._orders[0].disabled,"Replay disables new commands")
	_finish_round()
	check(p.sim.ticks==live.ticks and p.sim.events==live.events and p.sim.score==live.score,"Order replays exactly")
	check(game.vault.profile().campaign==record and not game.vault.profile().badges.has("campaign"),"No new badge or medal for a replay")
	await _tap("下一战")
	check(p.chapter==1 and p.sim==null and p._replay.is_empty(),"Next mission resets replay")
	await _tap("选关")
	await _tap("赤壁之战")
	await _bounds()
	await _tap("移除")
	await _tile(16*32+8)
	check(Missions.spent(p.board)==4,"Remove tower")
	await _tap("开始战役")
	for i in 200:p._advance()
	await _tap("全塔连发")
	_finish_round()
	check(game.vault.profile().campaign["2"].stars==3,"Tower challenge medal")
	await _tap("返回布阵")
	check(p.chapter==2 and p.sim==null and Missions.spent(p.board)==4,"Retain formation on retry")
	game._back()
	await _tap("街亭之战")
	await _tap("开始战役")
	_finish_round()
	check(not game.vault.profile().campaign.has("4"),"No stars on a loss")
	await _tap("返回布阵")
	game._back()
	game._back()
	check(game.current=="games" and game.data==original,"Preserves ordinary map, teams, replay and program")
	game.flush()
	var reload:=Vault.new()
	reload.open()
	check(reload.profile().campaign["0"].stars==3 and reload.profile().campaign["2"].stars==3,"Stars survive restart")
	check(not reload.store.profiles[1].has("campaign"),"Profiles are independent")
	await _tap("经典战役")
	check(game.current=="campaign","Direct game menu entry")
	game.home()
	game.free()
	# Give the audio mixer time to release pending WAV playbacks after teardown.
	await create_timer(.4).timeout
	print("Campaign tablet: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

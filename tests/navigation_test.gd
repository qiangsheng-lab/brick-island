extends "res://tests/support/ui_test.gd"
## Exercise the same touch events and Android back notification as the game.
const Nav=preload("res://app/navigation/navigation.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const MissionFields=preload("res://core/maps/world_battlefields.gd")

func _android_back():
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame

func _start():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await process_frame
	await process_frame

func _check_menu():
	var page:Control=game.page
	var routes:Array=Nav.GROUPS[game.current]
	var buttons:=page.find_children("*","Button",true,false)
	check(buttons.size()==routes.size()+(2 if game.current=="studio" else 0),"One button per destination")
	for tab in routes:
		var b:=_find(Nav.TITLES[tab])
		check(b!=null and b.accessibility_name==Nav.TITLES[tab],"Named menu button "+tab)
		if not b: continue
		var rect:=b.get_global_rect()
		check(root.get_visible_rect().encloses(rect) and rect.size.y>=48,"Visible tablet target "+tab)

func _hub():
	check(game.current=="studio" and game.recent_card().action=="开始拼装","New family profile starts with building")
	_check_menu()
	for hub in Nav.GROUPS.studio:
		await _tap(Nav.TITLES[hub])
		check(game.current==hub,"Open "+hub)
		_check_menu()
		await _android_back()
		check(game.current=="studio" and _find("开始拼装")!=null,"Browsing hubs never replaces an activity")
	await _tap("作品库")
	await _tap("作品管理")
	await _tap("回收站")
	await _android_back()
	check(_find("导出备份")!=null,"Back is scoped to the library")
	await _android_back()
	check(_find("新建作品")!=null,"Back from management")
	await _android_back()
	check(not is_instance_valid(game.dialog),"Library dismisses cleanly")
	await _tap("家庭档案与设置")
	await _tap("成长手册")
	for quest in Nav.QUESTS:check(_find(game.words.text("quest."+quest.key))!=null,"Badge "+game.words.text("quest."+quest.key))
	await _tap("指挥官")
	check(game.current=="custom" and game.data.world.is_empty(),"Commander chooses a task before any map is created")
	await _tap("首页")

func _workshop_round_trip():
	await _tap("动手创造")
	await _tap("积木拼装")
	var parts:Array=game.data.parts.duplicate(true)
	game.page.selected=[0]
	game.page._paint("f8aa23")
	game.page.bench.orbit(Vector2(51,15))
	game.page.bench.zoom(1.2)
	var snap:Dictionary=game.page.nav_state()
	await _tap("试这辆车")
	check(game.current=="lab" and game.page.parts==game.data.parts,"One tap to try this build")
	await _tap("换车")
	await _tap("云梯消防车")
	check(game.page.trial_car=="云梯消防车" and game.page.parts!=game.data.parts,"Demo car is temporary")
	await _tap("地图试车")
	check(game.current=="map" and is_instance_valid(game.page._modal),"Course picker from lab")
	for name_ in ["涉水试车场","林间连弯","雪岭爬坡","黄沙泥潭","海湾连桥"]:
		check(_find(name_)!=null,"Course "+name_)
	await _android_back()
	await _android_back()
	check(game.current=="lab" and game.page.trial_car=="云梯消防车","Back keeps the temporary car")
	await _tap("开始试车")
	check(game.page.running and _find("作品库")==null,"Driving hides global actions")
	await _android_back()
	check(is_instance_valid(game.dialog) and not game.page.running,"A run pauses before exit")
	await _tap("继续试车")
	check(game.page.running,"Continue with the same car")
	await _android_back()
	await _tap("结束并返回")
	check(game.current=="build","Return to the original build")
	for key in ["selected","yaw","pitch","width","before","parts"]:
		check(game.page.nav_state()[key]==snap[key],"Preserve workshop "+key)
	await _tap("首页")
	await _tap("继续编辑")
	check(game.current=="build" and game.page.selected==snap.selected,"Home keeps edit position")
	game.page._history(false)
	check(game.data.parts==parts,"Undo still applies to the original build")
	game.home()

func _editor_links():
	await _tap("动手创造")
	await _tap("人物设计")
	game.page._tab(2)
	game.page._edit_frame(0)
	await _tap("编写行为")
	check(game.current=="code" and game.page.category==2,"Character blocks")
	await _android_back()
	check(game.current=="people" and game.page.editing and game.page.tab==2,"Back to poses")
	await _android_back()
	await _tap("地图编辑")
	var p=game.page
	p._select_brush(4)
	p._radius(1)
	p._paint(322)
	p.stage.zoom=2.0
	var n:int=p.undo_stack.size()
	await _tap("写关卡规则")
	check(game.current=="code" and game.page.category==7,"Level blocks")
	await _android_back()
	p=game.page
	check(p.selected==4 and p.brush==1 and p.stage.zoom==2.0 and p.undo_stack.size()==n,"Brush, camera and undo")
	var terrain:int=p.board.tiles[322]
	await _tap("用这张图布阵")
	await _tap("城堡占点")
	p=game.page
	check(p.board.tiles[322]==terrain and p.board.mode==1,"Use this map with chosen task")
	p._choose_team(1)
	p._choose_unit(3)
	p._place(322)
	var count:int=p.board.units.size()
	p.stage.zoom=2.5
	await _tap("修改地图")
	game.page._select_brush(5)
	game.page._paint(322)
	var next:int=game.page.board.tiles[322]
	await _android_back()
	p=game.page
	check(p.team==1 and p.kind==3 and p.board.mode==1 and p.stage.zoom==2.5,"Deployment restored")
	check(terrain!=next and p.board.tiles[322]==next and p.board.units.size()==count,"Keep changed terrain and valid units")
	p._restore(true)
	check(p.board.units.size()==count-1 and p.board.tiles[322]==next,"Undo a deployment without rolling back the map")
	game.home()

func _tasks():
	await _tap("游戏乐园")
	await _tap("自定义推演")
	_check_menu()
	for i in [2,0,1,3,4]:
		var task:="task%d"%i
		check(Nav.TITLES[task]==Sim.MODES[i],"Stable mission index "+task)
		await _tap(Nav.TITLES[task])
		check(game.current=="battle" and game.page.board.mode==i,"Direct deployment "+task)
		check(_find("换玩法")!=null and _find("钢铁洪流")==null and _find("经典战役")==null,"One mode switch")
		if i==2:check(game.page.kind==2,"Tower selected on entry")
		await _android_back()
		check(game.current=="custom","Return to the five tasks")
	await _tap("建材运输")
	await _tap("换玩法")
	check(game.current=="games","Switch games without an intermediate deployment")
	await _tap("首页")
	check("建材运输" in game.recent_card().caption,"Home names the last task")
	await _tap("再玩一次")
	check(game.current=="battle" and game.page.board.mode==3 and not game.page.round_active(),"Replay shortcut opens setup")
	await _tap("首页")
	await _tap("工程实验")
	await _tap("武器靶场")
	check(game.dialog.find_child("WeaponRange",true,false)!=null,"Standalone range")
	await _tap("星环脉冲炮")
	await _android_back()
	check(game.current=="experiments","Return to experiments")
	await _tap("首页")
	await _tap("再玩一次")
	check(is_instance_valid(game.dialog) and game.current=="studio","Open range from home")
	check(game.dialog.find_child("WeaponRange",true,false).kind=="pulse_cannon","Last weapon is ready to try")
	await _android_back()

func _recent():
	await _tap("游戏乐园")
	await _tap("钢铁洪流")
	var p=game.page
	p.set_process(false)
	await _tap("极光冰港")
	await _tap("6 对 6")
	await _tap("开始对抗")
	check(p.round_active() and _find("作品库")==null and _find("首页")==null,"Keep distractions out of a round")
	await _android_back()
	check(is_instance_valid(p._modal) and not p.playing,"Android back safely pauses")
	await _tap("继续对局")
	check(p.playing and not is_instance_valid(p._modal),"Continue")
	await _tap("返回")
	await _tap("确认返回布阵")
	check(not p.round_active() and _find("作品库")!=null,"Back to setup")
	await _tap("首页")
	check("极光冰港" in game.recent_card().caption,"Home identifies the selected field")
	await _tap("再玩一次")
	check(game.page.field==2 and game.page.force==0 and game.page.sim==null,"No fake resumed battle")
	await _profile(1)
	check(game.recent_card().action=="开始拼装" and game._history.is_empty(),"New profile, new route")
	await _tap("游戏乐园")
	await _tap("经典战役")
	await _tap(MissionFields.NAMES[1])
	await _tap("首页")
	await _profile(0)
	check(game.recent_card().tab=="armor","Family activities remain separate")
	game.flush()
	game.free()
	await _start()
	await _tap("再玩一次")
	check(game.current=="armor" and game.page.field==2,"Recent preparation survives a cold start")
	await _profile(1)
	await _tap("再玩一次")
	check(game.current=="campaign" and game.page.chapter==1 and game.page.sim==null,"Saved campaign opens briefing")
	game.home()
	game.vault.profile().recent={"tab":"lab","car":"不存在的模型"}
	game.open_recent()
	check(game.current=="experiments","Missing preset falls back to its hub")
	game.home()
	game.vault.profile().recent={"tab":"battle","mode":8}
	game.open_recent()
	check(game.current=="custom","Invalid mission falls back to task selection")
	game.home()
	for invalid in [null,[],{"tab":"armor","options":false},{"tab":"campaign","options":{"chapter":"X"}},{"tab":"lab","car":42}]:
		game.vault.profile().recent=invalid
		check(game.recent_card().title!="","Malformed recent entry cannot break home")
	game.vault.profile().recent={"tab":"missing"}
	game.open_recent()
	check(game.current=="build","An unknown activity safely opens the starter")

func _run():
	var saved := ["水晶争夺", "城堡占点", "泡泡塔防", "建材运输", "自由世界"]
	check(Sim.MODES == saved, "Version 1 numeric mode meanings stay fixed")
	for route in ["task3", "task1", "task0", "task4", "task2"]:
		var id := int(route.right(1))
		check(Nav.Modes.ROUTES[route] == id and route in Nav.GROUPS.custom, "Task ID does not depend on menu position")
	root.size=Vector2i(1440,900)
	await _start()
	await _hub()
	await _workshop_round_trip()
	await _editor_links()
	await _tasks()
	await _recent()
	game.queue_free()
	for i in 3: await process_frame
	print("Menu and navigation: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)

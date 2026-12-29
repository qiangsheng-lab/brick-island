extends "res://tests/support/ui_test.gd"
## Exercise a large field through the actual game menu and tablet inputs.
var p

func _touch(id:int,at:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=down
	root.push_input(e,true)
	await process_frame

func _drag(id:int,at:Vector2,delta:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=at+delta
	e.relative=delta
	root.push_input(e,true)
	await process_frame

func _back():
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame

func _fits():
	for i in 3:await process_frame
	var screen:=root.get_visible_rect().grow(1.5)
	var buttons:=[]
	for b in game.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion():continue
		var box:Rect2=b.get_global_rect()
		check(screen.encloses(box),"Control fits "+b.text+" "+str(box))
		check(not buttons.any(func(r):return r.intersects(box.grow(-1))),"Separate controls "+b.text)
		buttons.append(box)
	for l in game.find_children("*","Label",true,false):
		if l.is_visible_in_tree():check(screen.encloses(l.get_global_rect()),"Visible "+l.text)

func _navigate():
	var chart=p.map
	var lens=chart.lens
	var inset=chart.navigator
	var draft:Dictionary=p.orders.draft.duplicate(true)
	check(inset.visible and lens.close>1. and lens.close<2.,"Open on our approach to the three objectives")
	check(lens.active.all(func(id):return id<5),"Unobserved red vehicles are absent from the inset source")
	for post in p.area.posts:
		var at:Vector2=lens.project_cell(post)
		check(Rect2(Vector2.ZERO,chart.size).has_point(at) and not inset.get_rect().has_point(at),"Keep every objective visible on arrival")
	check(p.orders.travel_rounds()>1,"The opening target takes several rounds to reach")
	await _tap("途经点")
	var bounds:Rect2=inset.get_global_rect()
	var nw:=bounds.position+bounds.size*.19
	var se:=bounds.position+bounds.size*.78
	var prior:Vector2=lens.focus
	await _touch(3,nw,true)
	check(inset.watching and lens.focus.y<prior.y,"Jump north on the inset")
	await _touch(4,chart.get_global_rect().get_center(),true)
	await _touch(4,chart.get_global_rect().get_center(),false)
	await _drag(3,nw,se-nw)
	await _touch(3,se,false)
	check(not inset.watching and lens.focus.x>84 and lens.focus.y>84,"Drag the window to the south-east")
	check(inset.window().get_center().x>bounds.size.x*.62,"Camera window tracks the view")
	check(p.orders.tool=="via" and p.orders.draft==draft,"Inset gestures cannot place a waypoint or issue a command")
	await _tap("取消选点")
	await _tap("收起小地图")
	check(not inset.visible,"Move the inset away from a target")
	await _tap("打开小地图")
	for j in 6:await _tap("放大")
	check(lens.close==7. and inset.window().size.x<32.,"Closest expedition view spans about twenty cells")
	await _tap("蓝队盾卫车")
	var cell:int=p.sim.state.cells[0]
	var at:Vector2=lens.project_cell(cell)
	check(p.orders.selected==0 and at.distance_to(chart.size*.5)<40. and lens.pick(at)==cell,"Roster recentres and picks the same vehicle in close-up")
	var small:float=chart.size.x
	await _tap("展开地图")
	await _fits()
	check(p.desk.expanded and chart.size.x>small+300 and not p.desk.panel.visible,"Trade the rail for a wider battlefield")
	check(lens.pick(lens.project_cell(cell))==cell,"Reproject after expansion")
	await _back()
	check(not p.desk.expanded and not is_instance_valid(game.dialog),"Back restores the rail before leaving the game")
	await _tap("全景")
	check(not inset.visible and not inset.tab.visible and lens.close==1. and p.orders.draft==draft,"All camera controls leave the exact draft alone")
	await _tap("展开地图")
	await _tap("确认回合")
	check(p.phase==p.Phase.MOVING,"Issue from the expanded view")
	await _tap("跳过动画")
	await _tap("下一回合")
	await _tap("收起地图")
	check(p.phase==p.Phase.PLAN and p.sim.number()==2,"Continue without closing the map")
	await _back()
	await _tap("暂存并返回")
	await _tap("快速局")
	check(p.area.n==32,"Compact option remains accessible")
	await _tap("继续上局")
	check(p.area.n==128 and p.sim.number()==2 and p.options.field_size==128,"Resume restores the real dimensions")
	await _back()
	await _tap("暂存并返回")

func _briefing_has(words:String)->bool:
	for l in p.desk.rail.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and words in l.text:return true
	return false

func _compare_routes():
	# Follow the family experiment in docs/education.md through real buttons.
	await _tap("选择战场")
	await _tap("官渡之战")
	await _tap("远征")
	await _tap("新开一局")
	await _tap("确认重新开始")
	await _tap("蓝队运输车")
	await _tap("前往主粮仓")
	check(_briefing_has("全程 58 格") and _briefing_has("约 5 轮到达"),"Direct route to the granary")
	await _tap("途经点")
	await _tap("前往南粮仓")
	check(p.orders.draft.orders[3].to==p.area.posts[0],"A detour keeps the same destination")
	check(_briefing_has("全程 106 格") and _briefing_has("约 9 轮到达"),"South granary detour costs four extra turns")
	await _tap("撤销")
	check(_briefing_has("约 5 轮到达") and p.sim.number()==1,"Compare two estimates before moving")

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.vault.store.sound=false
	var work:Dictionary=game.data.duplicate(true)
	await _tap("游戏乐园")
	await _tap("经典战役")
	await _tap("远征")
	await _fits()
	await _tap("赤壁之战")
	check(game.page.board.n==128,"Campaign gallery opens Chibi expedition")
	await _tap("即时战略")
	check(game.page.board.n==128 and game.page.board.battlefield==2,"Carry the same landscape into free command")
	await _tap("紧凑")
	await _tap("远征")
	await _tap("回合布阵")
	check(game.page.area.expedition and game.page.area.n==128,"Expedition orders in the turn map")
	await _tap("三路练习")
	check(game.page.sim.field.n==128 and game.page.sim.field.cells[0]/128==32,"Read the remote crossings in the drill")
	await _tap("大地图")
	await _tap("远征")
	await _tap("战术沙盘")
	p=game.page
	p.set_process(false)
	for resolution in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1440,900)]:
		root.size=resolution
		await _fits()
	await _tap("展开地图")
	await _fits()
	await _tap("开始指挥")
	check(p.phase==p.Phase.PLAN and p.desk.expanded,"Command directly from a full width briefing")
	await _tap("收起地图")
	for resolution in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1440,900)]:
		root.size=resolution
		await _fits()
	await _navigate()
	await _compare_routes()
	game.home()
	game.go("armor")
	await _tap("远征")
	check(game.page.board.n==128,"Armor expedition")
	await _tap("即时战略")
	check(game.page.board.n==128 and game.page.board.flags.size()==3,"Armour beacons survive strategy conversion")
	await _tap("回合布阵")
	p=game.page
	check(p.area.n==128 and p.area.posts[1]/128==32 and p.area.posts[2]/128==96,"Remote north and south beacons")
	await _tap("原玩法")
	check(game.page.board.n==128,"Return the selected size to tank columns")
	check(game.data==work,"Expeditions never replace the workshop map")
	game.free()
	await process_frame
	print("Expedition tablet: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

extends SceneTree
# Review real menu destinations with OpenGL. In headless mode only check routing.
const Nav=preload("res://app/navigation/navigation.gd")
const DIALOGS={
	"library":["作品库"],"manage":["作品库","作品管理"],"trash":["作品库","作品管理","回收站"],
	"family":["家庭档案与设置"],"profiles":["家庭档案与设置","切换档案"],
	"guide":["家庭档案与设置","成长手册"],"settings":["家庭档案与设置","家长设置"]
}
var scene
const FIELD_EXAMPLE=["游戏乐园","经典战役","回合布阵","选择战场","官渡之战","开始指挥","确认回合","跳过动画","下一回合","确认回合","跳过动画","下一回合","红队射程"]
const EXPEDITION_EXAMPLE=["游戏乐园","经典战役","回合布阵","选择战场","赤壁之战","远征","开始指挥","确认回合","跳过动画","下一回合","确认回合","跳过动画","下一回合","全队路线","展开地图"]
const TURN_EXAMPLE=["游戏乐园","经典战役","回合布阵","三路练习","选择战场","官渡之战","开局阵法","双翼阵","开始布阵","使用计策","顺风出发"]

func _compare_orders()->Array:
	var steps:=["游戏乐园","经典战役","回合布阵","选择战场","官渡之战","快速局 32×32","开局部署","北侧集结","开始指挥"]
	for turn in range(1,9):
		if turn>1:steps.append("下一回合")
		if turn==5:steps.append_array(["蓝队盾卫车","护送"])
		steps.append_array(["确认回合","跳过动画"])
	steps.append_array(["回到准备","上局回放","跳过动画","回合记录","第 5 回合","从这轮试排",
		"蓝队盾卫车","休整","对比原回合","推演到终局"])
	return steps

func _river_forecast()->Array:
	var steps:=["游戏乐园","经典战役","回合布阵","选择战场","淝水之战","快速局 32×32","挑战","开始指挥"]
	for turn in 4:steps.append_array(["确认回合","跳过动画","下一回合"])
	steps.append_array(["蓝队修理车","前往北渡口"])
	return steps

func _compare_beacons()->Array:
	var steps:=["游戏乐园","钢铁洪流","回合布阵","选择战场","极光冰港","挑战","开始指挥"]
	for turn in range(1,11):
		if turn>1:steps.append("下一回合")
		steps.append_array(["确认回合","跳过动画"])
	steps.append_array(["回到准备","上局回放","跳过动画","回合记录","更早的回合","第 1 回合","从这轮试排",
		"蓝队飞轮车","前往南信标","对比原回合","推演到终局","首次分差","看终局"])
	return steps

func _initialize():
	call_deferred("review")

func _open(tab:String)->bool:
	scene.home()
	var labels:Array=[]
	if DIALOGS.has(tab):labels=DIALOGS[tab]
	elif tab=="turns":labels=TURN_EXAMPLE
	elif tab=="field-operations":labels=FIELD_EXAMPLE
	elif tab=="expedition":labels=EXPEDITION_EXAMPLE
	elif tab=="field-outcome":labels=_compare_orders()
	elif tab=="beacon-outcome":labels=_compare_beacons()
	elif tab=="feishui-forecast":labels=_river_forecast()
	else:
		var route:="task0" if tab=="battle" else tab
		if not Nav.TITLES.has(route):return false
		while route!="studio":
			labels.push_front(Nav.TITLES[route])
			route=Nav.parent(route)
	for label in labels:
		await process_frame
		var scope:Node=scene.dialog if is_instance_valid(scene.dialog) else scene
		var found:=false
		for b in scope.find_children("*","Button",true,false):
			if b.is_visible_in_tree() and not b.disabled and (b.tooltip_text==label or b.text==label):
				b.pressed.emit()
				found=true
				break
		if not found:
			push_error("Missing screen control "+label)
			return false
	if DIALOGS.has(tab):return is_instance_valid(scene.dialog)
	if tab=="expedition":return scene.current=="campaign" and scene.page.area.expedition and scene.page.desk.expanded and scene.page.sim.number()==3
	if tab=="field-outcome":return scene.current=="campaign" and is_instance_valid(scene.dialog) and scene.page.trial
	if tab=="beacon-outcome":return scene.current=="armor" and is_instance_valid(scene.dialog) and scene.page.trial
	if tab=="feishui-forecast":return scene.current=="campaign" and scene.page.sim.number()==5 and scene.page.orders.selected==4
	if tab in ["turns","field-operations"]:return scene.current=="campaign" and scene.page.has_method("turn_header") and scene.page.round_active()
	if tab=="range":return is_instance_valid(scene.dialog) and scene.dialog.find_child("WeaponRange",true,false)!=null
	if tab in Nav.GROUPS.custom:return scene.current=="battle" and scene.page.board.mode==Nav.Modes.ROUTES[tab]
	return scene.current==tab

func review():
	if DisplayServer.get_name()=="headless":root.size=Vector2i(1440,900)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var pages:=OS.get_cmdline_user_args()
	if pages.is_empty():
		pages=PackedStringArray(["studio","create","experiments","games","custom","build","lab","people","code","map","battle","bridge","range","armor","campaign","seek","library","family"])
	var path:=OS.get_environment("CAPTURE_PATH")
	if path.is_empty():path=OS.get_user_data_dir()
	for tab in pages:
		if not await _open(tab):
			push_error("Missing menu entry for "+tab)
			quit(1)
			return
		for i in 5:await process_frame
		print(tab,": ",scene.page.size," -> ",path)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(path.path_join(tab+".png"))!=OK:
				push_error("Could not save "+tab)
				quit(1)
				return
	scene.free()
	await create_timer(.35).timeout # Drain the last menu chime.
	quit()

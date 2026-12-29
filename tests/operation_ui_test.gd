extends "res://tests/support/ui_test.gd"
## Tablet routes and real input events. Only advance the animation clock
## manually. No private simulation state is changed to achieve the result.
const Journal=preload("res://core/turns/operations/journal.gd")
const Field=Journal.Field
const Records=Journal.Records
const Plan=Journal.Plan
var p

func _boot():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await process_frame
	await process_frame

func _bind():
	p=game.page
	p.set_process(false)

func _back():
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame

func _layout():
	for i in 3:await process_frame
	var screen:=root.get_visible_rect().grow(1.5)
	var scope:Node=game.dialog if is_instance_valid(game.dialog) else game
	var rects:=[]
	for b in scope.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion():continue
		var box:Rect2=b.get_global_rect()
		check(screen.encloses(box),"Button fits "+str([b.name,b.text,box]))
		var free:=true
		for other in rects:
			if box.grow(-1).intersects(other):free=false
		check(free,"No overlapping buttons "+b.name+" "+b.text)
		rects.append(box)
	for label in scope.find_children("*","Label",true,false):
		if label.is_visible_in_tree():check(screen.encloses(label.get_global_rect()),"Visible "+label.text)

func _point(id:int,pos:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos+p.map.global_position
	e.pressed=down
	root.push_input(e,true)
	await process_frame

func _drag(id:int,pos:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos+p.map.global_position
	root.push_input(e,true)
	await process_frame

func _controls():
	await _tap("游戏乐园")
	await _tap("经典战役")
	await _tap("回合布阵")
	_bind()
	check(p.area.n==64 and _find("三路练习")!=null,"The map is the first turn table")
	await _tap("选择战场")
	await _tap("官渡之战")
	await _tap("快速局")
	await _tap("开局部署")
	await _tap("北侧集结")
	await _tap("兵法任务")
	await _layout()
	await _tap("回到沙盘")
	await _tap("开始指挥")
	await _layout()
	check(p.phase==p.Phase.PLAN and p.orders.selected==3 and p.sim.shape==2,"Transport starts selected with northern opening")
	var original:Dictionary=p.orders.draft.duplicate(true)
	var red:Dictionary=p.sim.red.duplicate(true)
	await _tap("全队路线")
	check(p.map.highlight==1,"All paths visible")
	check(p.map.unloading.has_area(),"Home depot shows a return target")
	var home:Vector2=p.map.unloading.get_center()
	await _point(0,home,true)
	await _point(0,home,false)
	check(p.orders.draft.orders[3].to==p.area.board.marks[0] and p.orders.walks[3].stop in p.area.bays[0],"Tap the depot to return")
	await _tap("撤销")
	check(p.orders.draft==original,"Undo the return order")
	var tag:Vector2=p.map.labels[1].get_center()
	await _point(0,tag,true)
	await _point(0,tag,false)
	check(p.orders.selected==1,"Touch a physical vehicle caption")
	await _tap("红队射程")
	check(p.map.highlight==3 and p.orders.draft==original,"Visible threat layer does not issue a command")
	await _tap("射程")
	check(p.map.highlight==2 and p.map._range>0,"Range overlay follows the projected stop")
	var to:Vector2=p.map.sites[2].get_center()
	await _point(0,to,true)
	await _point(0,to,false)
	check(p.orders.draft.orders[1].to==p.area.posts[2],"Touch the southern depot label")
	await _tap("途经点")
	var via:int=p.area.posts[1]
	var pos:Vector2=p.map.lens.project_cell(via)
	await _point(0,pos,true)
	await _point(0,pos,false)
	check(p.orders.draft.orders[1].via==via and via in p.orders.walks[1].path,"Pick a waypoint by projection")
	await _tap("撤销")
	await _tap("撤销")
	check(p.orders.draft==original,"Undo exact destination and waypoint")
	var mid:Vector2=p.map.size*.5
	await _point(0,mid-Vector2(90,0),true)
	await _point(1,mid+Vector2(90,0),true)
	await _drag(1,mid+Vector2(180,0))
	await _point(1,mid+Vector2(180,0),false)
	await _point(0,mid-Vector2(90,0),false)
	check(p.map.lens.close>1.3 and p.orders.draft==original,"Pinch does not issue an order")
	var old:Vector2=p.map.lens.focus
	await _point(0,mid,true)
	await _drag(0,mid-Vector2(108,36))
	await _point(0,mid-Vector2(108,36),false)
	check(p.map.lens.focus!=old and p.orders.draft==original,"Drag to pan")
	await _tap("全景")
	await _point(0,pos,true)
	p.map.pointer.step(.5)
	await _point(0,pos,false)
	await _layout()
	check(_find("设为目的地")!=null and p.orders.draft==original,"Holding inspects the ground without moving")
	await _back()
	await _tap("使用计策")
	await _tap("侦察气球")
	check(_find("确认回合")==null and p.orders.tool=="scan","Finish placing before confirmation")
	await _tap("前往主粮仓")
	check(p.orders.draft.art==Plan.Art.SCAN and p.sim.state.radar[0]==-1 and p.sim.red==red,"A draft scan reveals nothing")
	await _tap("取消计策")
	await _tap("蓝队运输车")
	check(p.orders.draft==original and _find("护送").disabled,"No self escort")
	await _tap("使用计策")
	await _tap("烟幕")
	await _back()
	check(p.orders.tool=="" and p.phase==p.Phase.PLAN,"Android back cancels an unplaced tactic")
	await _back()
	await _tap("暂存并返回")
	await _tap("新开一局")
	await _tap("保留进度")
	game.flush()
	game.queue_free()
	await process_frame
	await _boot()
	check(_find("再玩一次")!=null and "官渡" in _find("继续上局").accessibility_description,"Resume button names the saved map")
	await _layout()
	await _profile(1)
	check(_find("继续上局")==null,"One child's save must not leak onto another home screen")
	await _profile(0)
	await _tap("继续上局")
	_bind()
	check(p.orders.draft==original and p.area.n==32 and p.area.index==1,"Recent opens the saved map and exact orders")

func _demonstration():
	game.vault.store.sound=true
	await _tap("确认回合")
	p.confirm()
	check(p.phase==p.Phase.MOVING and p.sim.number()==2,"Double confirmation commits once")
	p._process(.67)
	await process_frame
	check(p.sound._motor.playing and p.sound._ground.playing,"Audible drive and surface during convoy movement")
	await _tap("暂停")
	var moment:float=p.elapsed
	p._process(4.)
	check(p.elapsed==moment and not p.sound._motor.playing and not p.sound._ground.playing,"Pause stops time and engine")
	await _tap("继续")
	await _tap("速度")
	check(p.speed==2.,"Double speed playback")
	p._process(.08)
	check(p.sound._motor.playing,"Resume motor")
	await _tap("跳过动画")
	check(p.phase==p.Phase.REVIEW and not p.sound._motor.playing,"Skip cleans up voices")
	game.vault.store.sound=false
	await _tap("再看一遍")
	p._process(.31)
	check(not p.sound._motor.playing and not p.sound._cue.playing,"Muted replay stays silent")
	await _tap("跳过动画")
	var before:Dictionary=game.progress("turns")
	var actual:Dictionary=p.report.duplicate(true)
	await _tap("换个打法")
	await _tap("蓝队运输车")
	await _tap("警戒")
	check(p.trial and p.sim.red==actual.plans[1] and p.orders.draft!=actual.plans[0],"Live trial locks the original opponent")
	await _tap("对比原回合")
	await _layout()
	check(_find("推演到终局")==null,"No forecast of unplayed turns in live comparison")
	await _tap("继续试排")
	await _tap("对比原回合")
	await _tap("返回小结")
	check(not p.replay and p.report==actual and game.progress("turns")==before,"A comparison never modifies progress")
	await _tap("运输车战报")
	await _layout()
	await _tap("定位车辆")
	check(p.map.lens.close>2. and not is_instance_valid(game.dialog),"Open vehicle close-up from its report")
	await _tap("全景")
	for turn in range(2,9):
		await _tap("下一回合")
		if turn==5:
			await _tap("蓝队盾卫车")
			await _tap("护送")
			check(p.orders.draft.orders[0].stance==Plan.Stance.ESCORT,"Commit one manual escort")
			await _back()
			await _tap("暂存并返回")
			await _tap("继续上局")
			check(p.sim.number()==5 and p.orders.draft.orders[0].stance==Plan.Stance.ESCORT,"Resume during the rain")
		await _tap("确认回合")
		await _tap("跳过动画")
	check(p.final_turn() and p.reward and p.sim.result().stars==3 and p.sim.state.score==[4,3],"Playable light-gear example and unique award")
	await _layout()
	await _tap("回合记录")
	await _layout()
	await _tap("更早的回合")
	await _tap("第 1 回合")
	await _back()
	check(_find("第 1 回合")!=null,"Back preserves the selected timeline page")
	await _back()
	await _tap("下一关")
	check(p.options.chapter==2 and p.area.n==32,"Next field keeps the selected size")

func _history():
	await _tap("开始指挥")
	await _tap("蓝队飞轮车")
	await _tap("掩护")
	await _back()
	await _tap("暂存并返回")
	var before:Dictionary=game.progress("turns")
	await _tap("上局回放")
	await _tap("跳过动画")
	await _tap("下一回合")
	await _tap("跳过动画")
	check(p.replay and p.report.no==2 and p.area.index==1,"A pending field and a different recorded field")
	await _tap("换个打法")
	await _tap("调全队")
	await _tap("两翼穿插")
	await _tap("对比原回合")
	await _tap("推演到终局")
	await _layout()
	check(_find("下一回合").disabled,"Comparison of automatic endings starts at the end")
	await _tap("第 2 回合")
	check(_find("上一回合").disabled,"Return to the changed decision")
	await _tap("下一回合")
	await _tap("看终局")
	await _back()
	await _tap("返回回放")
	await _tap("上一回合")
	await _tap("跳过动画")
	await _tap("回合记录")
	await _tap("第 5 回合")
	await _tap("从这轮试排")
	check(p.trial and p.sim.number()==5 and p.orders.draft.orders[0].stance==Plan.Stance.ESCORT,"Jump directly to any completed decision")
	await _tap("蓝队盾卫车")
	await _tap("休整")
	await _tap("对比原回合")
	await _tap("推演到终局")
	await _layout()
	await _tap("回到对比")
	await _tap("返回回放")
	check(p.report.no==5 and p.replay,"Leave the experiment at the chosen round")
	await _tap("退出回放")
	check(p.area.index==2 and before==game.progress("turns"),"Exit restores the actual preparation page")
	await _tap("三路练习")
	check(game.page.field.index==2 and game.page.field.n==32,"Same map in compact practice")
	await _tap("开始布阵")
	await _back()
	await _tap("暂存并返回")
	await _tap("战术沙盘")
	_bind()
	var family:=Vault.read_family(game.vault.archive())
	var log:Dictionary=family.profiles[family.active].turns.campaign
	check(not Records.restore(log.resume,"campaign",false).is_empty(),"Independent drill in backup")
	check(Journal.restore(log.map_last,"campaign",true).game.state.score==[4,3],"Replay in backup")
	check(Journal.restore(log.map_resume,"campaign",false).draft.orders[1].stance==Plan.Stance.GUARD,"Pending route in backup")
	await _tap("继续上局")
	check(p.map.fronts.size()>0 and p.map.boundary>0 and p.orders.draft.orders[1].stance==Plan.Stance.GUARD,"Visible defense forecast and restored posture")
	await _back()
	await _tap("暂存并返回")
	await _tap("首页")

func _ice_port():
	# Carry the rest of the initial deployment. Only change the first
	# scout order in the replay, using the armour-specific comparison.
	await _tap("继续上局")
	check(p.sim.number()==2 and p.sim.level==1,"Resume the same beacon challenge")
	for turn in range(2,11):
		if turn>2:await _tap("下一回合")
		await _tap("确认回合")
		await _tap("跳过动画")
	check(p.final_turn() and p.sim.state.score==[1,4],"The original formation loses at Ice Port")
	await _tap("回到准备")
	var before:Dictionary=game.progress("turns")
	for label in ["上局回放","跳过动画","回合记录","更早的回合","第 1 回合","从这轮试排",
			"蓝队飞轮车","前往南信标","对比原回合","推演到终局"]:
		await _tap(label)
	await _layout()
	var lines:PackedStringArray=[]
	for label in game.dialog.find_children("*","Label",true,false):lines.append(label.text)
	var report:="\n".join(lines)
	check(report.contains("飞轮→北信标") and report.contains("飞轮→南信标"),"Compare destinations for the same vehicle and stance")
	check(report.contains("蓝队同时守住南北两座信标") and report.contains("红队同时守住中央信标和南信标") and not report.contains("装货"),"Explain the scoring pair for each team")
	await _tap("首次分差")
	check(_find("首次分差").disabled and game.dialog.find_children("*","Label",true,false).any(func(v):return v.text.begins_with("第 5 回合   进行中")),"Jump to the first different score")
	await _tap("看终局")
	await _tap("回到对比")
	await _tap("返回回放")
	await _tap("退出回放")
	check(game.progress("turns")==before,"Ice Port comparison never changes the saved outcome")

func _has_note(text:String)->bool:
	for label in p.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text.contains(text):return true
	return false

func _river_and_springs():
	# Fresh profile. Inspect the forecast before committing the reposition,
	# then verify a real traffic warning in a different campaign.
	for label in ["游戏乐园","经典战役","回合布阵","选择战场","淝水之战","快速局","挑战","开始指挥"]:
		await _tap(label)
	_bind()
	for i in range(1,8):
		if i>1:await _tap("下一回合")
		if i==5:
			await _layout()
			check(_has_note("下轮新云    北渡口 4    南渡口 1"),"Next wave is visible before redirection")
			await _tap("蓝队修理车")
			await _tap("前往北渡口")
			await _tap("使用计策")
			await _tap("急行军")
			await _layout()
			check(_has_note("北渡口 4"),"Keep the next wave visible with an active tactic")
			await _tap("取消计策")
		if i==6:
			check(p.map.fronts.filter(func(w):return w.trail.front()==p.area.posts[1]).size()>=4,"Four clouds at the predicted ferry")
		await _tap("确认回合")
		await _tap("跳过动画")
	check(p.final_turn() and p.sim.state.score==[14,2],"Repair vehicle sent north before the change of direction")
	for label in ["回到准备","选择战场","街亭之战","大地图","开局部署","南侧集结","开始指挥"]:
		await _tap(label)
	for i in 4:
		await _tap("确认回合")
		await _tap("跳过动画")
		await _tap("下一回合")
	await _layout()
	check(_has_note("盾卫车可能挡住运输车"),"Name the blocking companion at the spring")
	await _tap("蓝队盾卫车")
	await _tap("回营")
	await process_frame
	check(not _has_note("盾卫车可能挡住运输车"),"Redirecting the companion clears its warning")
	await _tap("撤销")
	await process_frame
	check(_has_note("盾卫车可能挡住运输车"),"Undo also restores the route warning")
	await _back()
	await _tap("暂存并返回")
	await _tap("首页")

func _maps():
	root.size=Vector2i(1024,768)
	game.vault.store.mirror=true
	await _tap("游戏乐园")
	await _tap("钢铁洪流")
	await _tap("极光冰港")
	await _tap("回合布阵")
	_bind()
	await _layout()
	await _tap("挑战")
	check(p.sim.level==1,"Armour challenge selected")
	await _tap("本局任务")
	await _layout()
	check(game.dialog.find_children("*","Label",true,false).any(func(v):return v.text.contains("声东击西")),"Beacon lesson before deployment")
	await _tap("回到沙盘")
	await _tap("开始指挥")
	await _tap("确认回合")
	p._process(.66)
	var lens=p.map.lens
	var rolled:float=lens.drives[0]._drawn_distance
	check(p.area.index==2 and rolled>0 and is_finite(rolled),"Armoured column animates its actual tracks after a long frame")
	var corner:=[p.area.starts[0],p.area.starts[0]+1,p.area.starts[0]+1,p.area.starts[0]+1+p.area.n]
	var metres:float=p.area.pos(corner[0]).distance_to(p.area.pos(corner[1]))+p.area.pos(corner[2]).distance_to(p.area.pos(corner[3]))
	check(is_equal_approx(lens._travel(corner,0.,1.),metres) and is_equal_approx(lens._travel(corner,1./6.,5./6.),.5*metres),"Roll on both legs of a corner, skip the waiting step")
	await _tap("暂停")
	lens.refit()
	p._process(.7)
	check(lens.drives[0]._drawn_distance==rolled,"Pan and pause do not unwind or duplicate the tracks")
	await _tap("继续")
	await _tap("速度")
	p._process(.32)
	check(p.speed==2. and lens.drives[0]._drawn_distance>rolled,"Fast playback still rolls the tracks")
	await _tap("跳过动画")
	await _back()
	await _tap("暂存并返回")
	await _ice_port()
	await _tap("首页")
	await _tap("游戏乐园")
	await _tap("自定义推演")
	await _tap("建材运输")
	game.data.world=Field.World.create_map(128)
	await _tap("回合布阵")
	_bind()
	check(p.area.n==128 and p.area.mode==3,"Use the full editor map")
	await _tap("开始指挥")
	await _tap("确认回合")
	await _tap("跳过动画")
	await _back()
	await _tap("暂存并返回")
	game.data.world=Field.World.create_map(32,true)
	for y in 32:game.data.world.tiles[16+y*32]=0
	game.go("task2")
	_bind()
	await _layout()
	check(p.sim==null and _find("新开一局").disabled and _find("开局部署").disabled,"Broken map disables deployment")
	await _tap("继续上局")
	check(p.area.n==128 and p.sim.number()==2,"Saved map still playable after editor changes")
	await _back()
	await _tap("暂存并返回")
	await _tap("去地图编辑")
	check(game.current=="map","Repair link to editor")
	await _tap("首页")
	await _profile(1)
	check(not game._turns_enabled("campaign") and game.progress("turns").is_empty(),"Independent family profiles")
	await _river_and_springs()
	await _profile(0)
	check(Records.unlocked(game.progress("turns"),2),"Original player's unlocked kit survives")

func _run():
	root.size=Vector2i(1280,800)
	await _boot()
	await _controls()
	await _demonstration()
	await _history()
	await _maps()
	game.queue_free()
	await process_frame
	print("Operations tablet: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

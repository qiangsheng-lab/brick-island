extends "res://features/battle/deployment_page.gd"
## Historical missions own their map, formations, rules and replay. Only the
## medal record and lesson seals belong in a profile. Never borrow mutable editor objects.
const Rules=preload("res://core/simulation/campaign_rules.gd")
const Gallery=preload("res://features/campaign/campaign_gallery.gd")
const DispatchPanel=preload("res://features/campaign/dispatch_panel.gd")
const MissionSim=preload("res://core/simulation/campaign_sim.gd")
const Weapons=Rules.Weapons
const Art=preload("res://shared/ui/campaign_art.gd")
var chapter:=-1
var field_size:=Sim.DEFAULT_FIELD
var mission:Dictionary
var route:=0
var own:=false
var _sides:Array=[]
var _replay:Dictionary={}
var _planner:=Sim.new()
var _orders:Array[Button]=[]
var _status:Label
var desk:DispatchPanel
var _dispatch_button:Button
var _skills:PanelContainer

func setup(controller,section:String="campaign"):
	host=controller
	tab=section
	stage.history_props=Stage.CampaignProps.new()
	stage.add_child(stage.history_props)
	_setup_stage()

func nav_state()->Dictionary:
	return {"chapter":chapter,"route":route,"field_size":field_size}

func restore_nav(state:Dictionary):
	field_size=Sim.field_size(state)
	var index:=int(state.get("chapter",-1))
	if index<0 or index>=Rules.MISSIONS.size():
		_draw_hud()
		return
	_pick(index)
	if board.mode!=Modes.Id.DEFENSE:
		_route(clampi(int(state.get("route",0)),0,Rules.ROUTES.size()-1))

func _resize():
	canvas.offset_left=0 if sim!=null else 332
	_viewport_changed.call_deferred()

func _recenter():
	if _commanding():
		desk.overview()
	elif field_size==Sim.QUICK_FIELD:
		super._recenter()
	else:
		focus_i=-1
		# Keep the two gates and the playable lanes between the HUD panels.
		stage.yaw=.10
		stage.pitch=.94
		stage.zoom=1.32
		var center:float=stage.n*.5
		stage.focus=Vector3(center-(3.0 if sim!=null else .5),0,center)
		stage.update_camera()
		if sim!=null:_update_score()

func _stop():
	super._stop()
	_recenter()

func _art()->Dictionary:
	return {"teams":_sides}

func _snapshot()->Dictionary:
	var s:=super._snapshot()
	s.rules=Rules.scenario(chapter,field_size)
	s.seed=4729+chapter
	s.teams[0].rules.route=route
	return s

func _field_size(n:int):
	if n==field_size:return
	field_size=n
	host.save()
	_draw_hud()

func _pick(i:int):
	_close_popup()
	chapter=i
	host.save()
	mission=Rules.mission(i,field_size)
	board=Rules.create(i,field_size)
	_sides=[Rules.standard(false),Rules.standard(true)]
	_replay={}
	own=false
	route=0
	kind=2 if board.mode==Modes.Id.DEFENSE else 1
	undo_stack.clear()
	panning=false
	painting=false
	_touches.clear()
	_multi=false
	# A route finder for the planning dots. No artwork or actor data needed.
	var ground:=board.duplicate(true)
	ground.units=[]
	_planner.start({"map":ground,"rules":Rules.scenario(i,field_size)})
	_stop()

func _gallery():
	var leaving:=round_active()
	sounds.reset()
	_close_popup()
	sim=null
	playing=false
	replaying=false
	focus_i=-1
	chapter=-1
	_replay={}
	stage.remove_pawns()
	_draw_hud()
	if leaving:_refresh_header()

func cancel_tool()->bool:
	if not is_instance_valid(_modal) and _commanding():
		if not desk.cancel_pick(): desk.dismiss()
		return true
	if super.cancel_tool():return true
	if chapter>=0:_gallery()
	else:host.return_page()
	return true

func _draw_hud():
	desk=null
	stage.select(-1)
	host._clear(hud)
	canvas.visible=chapter>=0
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS if chapter>=0 else SubViewport.UPDATE_DISABLED
	if chapter<0:
		var menu:=Gallery.new()
		hud.add_child(menu)
		menu.setup(host.progress("campaign"),_pick,field_size,_field_size,host.progress("campaign_seals"))
		return
	if sim!=null:
		_sim_hud()
	else:
		_plan()
		_paths()
	_camera_tools()

func _paragraph(parent:Control,words:String,width:float,sz:=17,color:="536e8e")->Label:
	var label:=_label(parent,words,sz,color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=width
	return label

func _plan():
	var left:=_make_panel(hud,16,16,330,-16,16)
	var col:=UI.vbox(8)
	left.add_child(col)
	var title:=_strip(col)
	_act(title,"back",_gallery,"选关","soft")
	title.add_child(UI.spacer())
	_label(title,"%s · %d 格"%[board.name,field_size],22,UI.NAVY,true)
	var objective:=UI.panel("edf5ff",12,14)
	col.add_child(objective)
	var brief:=UI.vbox(4)
	objective.add_child(brief)
	_label(brief,"蓝队任务   ·   "+mission.task,18,"205bbd",true)
	_paragraph(brief,Rules.objective(chapter),250,17,"315782")
	var row:=_strip(col)
	_label(row,"布阵点数",21,UI.NAVY,true)
	row.add_child(UI.spacer())
	var total:=Rules.spent(board)
	_label(row,"%d / %d   已用"%[total,mission.budget],18,"3069db",true)
	if board.mode==Modes.Id.DEFENSE:
		_button(col,"泡泡塔    2 点",_choose_unit.bind(2),"primary" if kind==2 else "soft",0,53)
		_paragraph(col,"点岸边空地建塔。橙色圆点是云团可能走的三条路线。",270)
	else:
		var grid:=_grid(col,2)
		for j in Sim.UNITS.size():
			_button(grid,"%s  %d 点"%[Sim.UNITS[j],Rules.COST[j]],_choose_unit.bind(j),"primary" if j==kind else "soft",137,50,17)
		_label(col,"行进路线",19,UI.NAVY,true)
		var paths:=_strip(col)
		for k in 3:
			_button(paths,Rules.ROUTES[k],_route.bind(k),"dark" if k==route else "soft",0,46,17)
		_paragraph(col,"蓝点内放队员和车，蓝方半场可设塔。同种最多两个。",270)
	var edit:=_strip(col)
	_button(edit,"移除",_choose_unit.bind(-1),"dark" if kind==-1 else "soft",0,45,17)
	_button(edit,"撤销",_revert,"soft",0,45,17).disabled=undo_stack.is_empty()
	_button(edit,"重置",_reset_formation,"soft",0,45,17)
	_expand(col)
	var source:Dictionary=_sides[0]
	var equipped:=Weapons.active(Weapons.equipped(source.parts),host.rules(source.program).weapon,board.mode)
	var armament:=PackedStringArray()
	for key in equipped:armament.append(Weapons.SPECS[key].short)
	var description:="装备  ·  "+" / ".join(armament) if armament.size()>0 else "无附加武器"
	_label(col,description,16,"4c7095")
	_button(col,"我的作品  ·  切换" if own else "战役配车  ·  切换",_choose_source,"soft",0,49,18)
	_button(col,"开始战役",_begin.bind(false),"orange",0,60,22)
	var tools:=_strip(_make_panel(hud,351,18,982,81,7))
	_act(tools,"layers",_story,"战役故事","dark")
	study.entry(self,tools,chapter,false)
	_act(tools,"star",_medals,"夺星条件","soft")
	var playback:=_act(tools,"reset",_begin.bind(true),"回放","soft")
	playback.disabled=_replay.is_empty()
	playback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var tip:=_strip(_make_panel(hud,351,-76,1010,-16,10))
	_label(tip,"   "+Sim.WEATHER[board.weather]+"   ·   "+mission.change,17,"30577c",true)
	tip.add_child(UI.spacer())
	_act(tip,"eye",_advice,"提示","soft",40)

func lesson_preview() -> MissionSim:
	var preview := MissionSim.new()
	preview.start(_snapshot())
	return preview

func _story():
	var col:=_popup(board.name+"   ·   "+mission.year)
	var pic:=TextureRect.new()
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size=Vector2(518,204)
	pic.texture=Art.texture(chapter)
	col.add_child(pic)
	_paragraph(col,mission.story,518,19,UI.NAVY)
	_label(col,"积木里的挑战",19,"2265cb",true)
	_paragraph(col,mission.tip,518,18)
	_button(col,"回到布阵",_close_popup,"primary",0,52)

func _medals():
	var col:=_popup("夺星条件")
	_label(col,board.name+"   ·   "+mission.task,21,"2265cb",true)
	_paragraph(col,Rules.objective(chapter)+"本关限时 %d 秒。"%mission.time,450,18)
	_paragraph(col,"过关赢得一颗星，以下两项各奖励一颗星。",450)
	_label(col,"节省点数     至少留 1 点不用",18,UI.NAVY,true)
	_label(col,"额外挑战     "+Rules.bonus(chapter,field_size),18,UI.NAVY,true)
	var record:Dictionary=host.progress("campaign").get(Rules.record_key(chapter,field_size),{})
	if not record.is_empty():
		_label(col,"个人最佳     %d 星    ·    %.1f 秒"%[record.stars,record.ticks*.1],19,"057a61",true)
	_button(col,"知道了",_close_popup,"primary",0,52)

func _advice():
	var col:=_popup("小指挥官提示")
	_paragraph(col,mission.tip,483,19,UI.NAVY)
	_label(col,"指挥调度   ·   随时可以改令",19,UI.BLUE,true)
	var hint:="点「指挥调度」暂停。选蓝队编号，点地集结、改走上路或下路。用「继续任务」让待命的队伍重新出发。"
	if board.mode==Modes.Id.DEFENSE:
		hint="点「指挥调度」暂停。选择蓝塔，分配拦截顺序，或点「指定集火」再点一只云团。超过射程时会自动瞄准。"
	_paragraph(col,hint,480,18)
	_label(col,"临场战法   ·   二选一，每局只能用一次",19,UI.BLUE,true)
	_paragraph(col,"全塔连发让泡泡塔和附加武器的冷却速度翻倍。" if board.mode==Modes.Id.DEFENSE else "鸣鼓加速让蓝队在行进中快一半。",480,18)
	_paragraph(col,"冰晶减速让对方的移动速度减半。两种指令都持续 6 秒，可以暂停思考后再下令。",480,18)
	_label(col,"维修站   ·   先看状态，再选时机",19,UI.BLUE,true)
	var advice:="加强云会反击。趁两波云团之间的空隙，点选受损的蓝塔，花 2 秒维修。修理时塔不能发射。"
	if board.mode!=Modes.Id.DEFENSE:
		advice="点蓝车看掉了哪些积木，点队员看还剩多少体力。主动维修或休息只要 2 秒，等到停机或体力耗尽就要 4 秒。"
	_paragraph(col,advice,480,18)
	_button(col,"去试一试",_close_popup,"primary",0,52)

func _choose_source():
	var col:=_popup("选择蓝队装备")
	_paragraph(col,"战役配车带有冰晶减速炮。也可以使用工坊中的车辆、人物和程序，试试自己设计的装备。",480,18,UI.NAVY)
	_paragraph(col,"战役决定目标、计时和事件。出发路线可在布阵时切换，其他比赛的队伍不受影响。",480)
	_button(col,"战役配车   ·   冰晶履带车",_equip.bind(false),"primary" if not own else "soft",0,56)
	_button(col,"我的作品   ·   "+host.data.title.left(12),_equip.bind(true),"primary" if own else "soft",0,56)

func _equip(personal:bool):
	var source:Dictionary
	if personal:
		var data:Dictionary=host.data
		source={"parts":data.parts,"actor":data.actor,"program":data.program}.duplicate(true)
		var ctrl:Dictionary=host.rules(source.program)
		if ctrl.error!="":
			host.toast("程序有错误，先检查编程或使用战役配车")
			return
		if board.mode!=Modes.Id.DEFENSE and (float(host.stats(source.parts).speed)<=.01 or ctrl.pace<=0 or absf(ctrl.left)+absf(ctrl.right)<=.01):
			host.toast("作品没有动力，检查电机和程序或使用战役配车")
			return
		route=ctrl.route
	else:
		source=Rules.standard(false)
		route=0
	own=personal
	_sides[0]=source
	_close_popup()
	_refresh()

func _route(choice:int):
	route=choice
	host.save()
	_draw_hud()

func _deployment_error(index:int)->String:
	return Rules.error(board,index,kind)

func _place(index:int):
	var reason:=_deployment_error(index)
	if reason!="":
		_reject(index,reason)
		return
	var existing:=Rules.index_at(board,index)
	if existing>=0 and board.units[existing][1]==kind:return
	_remember()
	if existing>=0:board.units.remove_at(existing)
	if kind!=-1:board.units.append([0,kind,index])
	_refresh()

func _remember():
	undo_stack.append(board.units.duplicate(true))
	if undo_stack.size()>24:undo_stack.pop_front()

func _revert():
	if undo_stack.is_empty():return
	board.units=undo_stack.pop_back()
	_refresh()

func _reset_formation():
	_remember()
	board.units=Rules.formation(chapter,field_size)
	kind=2 if board.mode==Modes.Id.DEFENSE else 1
	route=0
	panning=false
	_refresh()

func _paths():
	# Use the actual A* paths (including bridge crossings) for the guide.
	stage.clear(stage.guidance)
	var trail:={}
	if board.mode==Modes.Id.DEFENSE:
		for path in 3:
			for id in _planner.route(board.marks[1],board.marks[0],path):trail[id]="ff993c"
	else:
		var zone:=Rules.Fields.deployment(field_size)
		for z in range(zone.position.y,zone.end.y):
			for x in range(zone.position.x,zone.end.x):
				var tile:=z*field_size+x
				if Placement.dry(board.tiles[tile]):
					stage.piece(stage.cell(tile)+Vector3.UP*.06,Vector3(.26,.09,.26),"209aff",1)
		for u in board.units:
			if u[0]==0 and u[1]!=2:
				for id in _planner.route(u[2],board.marks[2],route):trail[id]="0082fe"
	for id in trail:
		if id in board.marks:continue
		var pos:=stage.cell(id)+Vector3.UP*.145
		stage.piece(pos,Vector3(.45,.07,.45),"ffffff",1)
		stage.piece(pos+Vector3.UP*.05,Vector3(.32,.075,.32),trail[id],1)
	stage.finish(stage.guidance)

func _begin(replay:bool):
	if replay and _replay.is_empty():return
	var start:=_replay.duplicate(true) if replay else _snapshot()
	var running:=MissionSim.new()
	running.start(start)
	running.dispatch.read_only=replay
	if running.units.is_empty():
		host.toast("请先在岸边放置泡泡塔")
		return
	if running.mode!=Modes.Id.DEFENSE and not running.units.any(func(u):return u.team==0 and u.kind!=2 and u.speed>.01 and not u.path.is_empty()):
		host.toast("请在蓝色阵地里放一辆车、一个队员或机器人")
		return
	if not replay:
		_replay=start
		host.earn("battle")
	_close_popup()
	panning=false
	_run_sim(running,replay)
	_recenter()

func _sim_title()->String:
	return board.name

func _sim_hud():
	_orders.clear()
	super._sim_hud()
	weapon_hud.position.y=463
	desk=DispatchPanel.new()
	hud.add_child(desk)
	desk.setup(self)
	_dispatch_button=_act(hud,"battle",desk.open,"指挥调度","primary",56)
	UI.place(_dispatch_button,18,237,244,56)
	_dispatch_button.add_theme_font_override("font",UI.BOLD)
	_skills=_make_panel(hud,18,306,262,450,12)
	var col:=UI.vbox(6)
	_skills.add_child(col)
	_status=_label(col,"",18,UI.NAVY,true)
	var buttons:=_strip(col)
	for key in 2:
		var button:=_button(buttons,sim.order_name(key),_issue.bind(key),"orange" if key==0 else "primary",0,52,18)
		_orders.append(button)
	_label(col,"二选一    ·    持续 6 秒",16,"5c7291")
	_update_score()

func _commanding()->bool:
	return is_instance_valid(desk) and desk.visible

func _follow_nearest(p:Vector2):
	if _commanding():desk.tap(p)
	else:super._follow_nearest(p)

func _focus(i:int):
	if _commanding():desk.dismiss()
	super._focus(i)

func _toggle_closeup():
	if _commanding():desk.dismiss()
	super._toggle_closeup()

func _history():
	super._history()
	if _commanding():desk.refresh()

func _toggle_pause():
	if _commanding() and not desk.picking.is_empty():return
	super._toggle_pause()
	if _commanding():desk.refresh()

func _single_step():
	if _commanding() and not desk.picking.is_empty():return
	super._single_step()

func _issue(key:int):
	if replaying or sim==null or not sim.issue(key):return
	_update_score()

func _update_score():
	super._update_score()
	study.practice.refresh(self)
	if sim.mode==Modes.Id.DEFENSE:
		red_label.text="漏过 %d 只"%sim.score[1]
		time_label.text="第 %d / %d 波    %s"%[sim.waves_sent,sim.goal,_format_time(sim.remaining())]
	elif sim.mode==Modes.Id.CRYSTAL:
		time_label.text="%s   /   %d %s"%[_format_time(sim.remaining()),sim.goal,"袋粮" if chapter==1 else "壶水"]
	if _orders.is_empty():return
	if sim.finished():desk.hide()
	var normal:=not _commanding()
	info_panel.visible=normal
	_skills.visible=normal
	_dispatch_button.visible=normal
	_dispatch_button.disabled=replaying or sim.finished()
	_dispatch_button.text="回放中 · 只读" if replaying else "指挥调度"
	if is_instance_valid(integrity_hud):integrity_hud.card.visible=normal
	if not normal:weapon_hud.hide()
	elif weapon_hud.visible:
		var id:=weapon_hud.unit_id
		weapon_hud.show_priority(sim.units[id],sim.dispatch.priority_name(id))
	desk.refresh()
	if normal and focus_i<0 and not sim.finished() and sim.snap.has("dispatches"):
		var waiting:=0
		var pending:=0
		for u in sim.units:
			if u.team!=0:continue
			if u.get("standby",false) and not u.hold:waiting+=1
			if not sim.dispatch.pending(u.id,false).is_empty() or not sim.dispatch.pending(u.id,true).is_empty():pending+=1
		if pending>0:unit_label.text="%d 个单位已接令\n点继续或单步执行"%pending
		elif waiting>0 and not replaying:unit_label.text="%d 个单位待命中\n到指挥调度继续任务"%waiting
	for button in _orders:
		button.disabled=replaying or sim.order_used() or sim.finished()
	if sim.active_ticks()>0:
		_status.text="%s  %.1f 秒"%[sim.order_name(sim.current_order()),sim.active_ticks()*.1]
	elif sim.order_used():_status.text="本局战法已用完"
	else:_status.text="回放中" if replaying else "临场战法   ·   1 次"

func _remember_best(star_count:int):
	var records:Dictionary=host.progress("campaign")
	var key:=Rules.record_key(chapter,field_size)
	var best:Dictionary=records.get(key,{})
	if best.is_empty() or best.stars<star_count or (best.stars==star_count and best.ticks>sim.ticks):
		records[key]={"stars":star_count,"ticks":sim.ticks}
		host.save_progress("campaign",records)

func _round_result():
	var report:=Rules.assess(sim)
	var stars:=report.stars
	var success:=stars>0
	var outcome:="蓝队过关" if success else ("双方平局" if report.draw else "再试一次")
	if success and not replaying:
		_remember_best(stars)
		host.earn("campaign")
	var title:=("回放  ·  " if replaying else "")+str(board.name)+"   ·   "+outcome
	var col:=_popup(title)
	var row:=_strip(col)
	row.add_child(Gallery.stars(stars,36))
	row.add_child(UI.spacer())
	_label(row,"用时  %.1f 秒"%(sim.ticks*.1),19,"3a658f",true)
	var score_text:="蓝队 %d    ·    红队 %d"%sim.score
	if sim.mode==Modes.Id.DEFENSE:score_text="收集 %d 只    ·    漏过 %d 只"%sim.score
	_label(col,score_text+"    ·    用去 %d / %d 点"%[report.used,mission.budget],19,UI.NAVY,true)
	if success:
		_label(col,"节省点数    "+("完成" if report.efficient else "下次少用 1 点试试"),18,"247a65")
		var extra:=report.precise
		_label(col,Rules.bonus(chapter,field_size)+"    "+("完成" if extra else "继续挑战"),18,"247a65" if extra else "b65b0f")
	else:
		_paragraph(col,Rules.objective(chapter),482,18,"ad5417")
	_paragraph(col,mission.tip,482,18)
	study.practice.report(self,col)
	var actions:=_strip(col)
	_button(actions,"再看回放",_begin.bind(true),"soft",0,53)
	_button(actions,"战后复盘",study.open.bind(self,2),"dark",0,53)
	_button(actions,"返回布阵",_stop,"soft",0,53)
	if success and chapter+1<Rules.MISSIONS.size():
		_button(actions,"下一战",_pick.bind(chapter+1),"orange",0,53)
	else:
		_button(actions,"选择战役",_gallery,"primary",0,53)

extends RefCounted
const W=preload("res://features/turns/widgets.gd")
const Roster=preload("res://features/turns/operations/roster.gd")
const Orders=Roster.Orders
const Game=Orders.Game
const Plan=Orders.Plan
const Arena=Orders.Arena
const Squad=Orders.Squad
const Goals=Game.Goals
const Field=Arena.Field
const UI=W.UI
const Records=preload("res://core/turns/records.gd")
const Crest=preload("res://features/turns/crest.gd")
const Report=preload("res://features/turns/operations/report.gd")
var p
var rail:VBoxContainer
var panel:PanelContainer
var expanded:=false
var top:HBoxContainer
var foot:HBoxContainer
var issue:PanelContainer
var step:Label
var meter:ProgressBar

func setup(page):
	p=page
	var back:=ColorRect.new()
	p.add_child(back)
	back.color=Color("ddebf4")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pair:=UI.hbox(13)
	p.add_child(pair)
	pair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pair.offset_left=14
	pair.offset_top=12
	pair.offset_right=-14
	pair.offset_bottom=-14
	var field:=UI.panel("ffffff",0,19)
	panel=UI.panel("ffffff",17,19)
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x=372
	if p.host.left_handed:
		pair.add_child(panel)
		pair.add_child(field)
	else:
		pair.add_child(field)
		pair.add_child(panel)
	rail=W.column(panel,9)
	var deck:=W.column(field,0)
	top=W.row(W.block(deck,"122e4b",10,16),9)
	deck.add_child(p.map)
	p.map.size_flags_vertical=Control.SIZE_EXPAND_FILL
	issue=W.block(deck,"edf6ff",38,12)
	issue.size_flags_vertical=Control.SIZE_EXPAND_FILL
	foot=W.row(W.block(deck,"ffffff",10,16),8)

func toggle():
	if not p.sim:return
	expanded=not expanded
	p.map.pointer.reset()
	draw()

func _quick_orders():
	match p.phase:
		p.Phase.READY:
			var saved:bool=p.entry().get("map_resume") is Dictionary
			W.button(foot,"新开一局" if saved else "开始指挥",p.start,"orange",57,19,"play",166)
		p.Phase.PLAN:
			W.button(foot,"撤销",p.command.bind("undo"),"soft",57,18,"undo",100).disabled=p.orders.undo.is_empty()
			if p.orders.tool!="":W.button(foot,"取消选点",p.command.bind("clear"),"dark",57,18,"",140)
			elif p.trial:W.button(foot,"对比原回合",p.compare,"orange",57,18,"search",166)
			else:W.button(foot,"确认回合",p.confirm,"orange",57,19,"ok",146)
		p.Phase.MOVING:
			W.button(foot,"继续" if p.paused else "暂停",p.pause,"primary",57,18,"",98)
			W.button(foot,"跳过动画",p.skip,"soft",57,18,"next",138)
		p.Phase.REVIEW:
			W.button(foot,"看小结",toggle,"primary",57,18,"",104)
			if not p.final_turn():W.button(foot,"下一回合",p.advance,"orange",57,18,"next",144)

func _banner():
	var a:Arena=p.area
	var s:Dictionary=p.shown()
	W.text(top,"  "+a.name,22,"ffdc8a",true)
	var climate:int=p.map.weather
	W.text(top," · "+Field.World.WEATHER[climate],17,"baddf1",true)
	top.add_child(UI.spacer())
	var info:String=Goals.score(a,s)
	if p.phase==p.Phase.READY:info="%d × %d   ·   最多 %d 回合"%[a.n,a.n,a.ceiling]
	W.text(top,info,19,"ffffff",true)
	top.add_child(UI.spacer())
	if p.phase==p.Phase.PLAN:
		for i in [1,2,3]:
			var layer:=W.button(top,["","全队路线","我方射程","红队射程"][i],p.layer.bind(i),"primary" if i==p.map.highlight else "dark",45,16,["","layers","eye","battle"][i],118)
			layer.accessibility_description=["","查看全部车辆的行进方向","显示所选车辆预计停车点的射程和遮挡","假设看得见的红车原地不动，显示它们的射程"][i]
			if i==2:W.caption(layer,"射程")
	for conf in [["minus","缩小",.75],["multi","全景",0.],["plus","放大",1.34]]:
		var b:=W.button(top,"",p.map.zoom.bind(conf[2]),"dark",45,20,conf[0],51)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		W.caption(b,conf[1])
	var wide:=W.button(top,"收起地图" if expanded else "展开",toggle,"primary" if expanded else "dark",45,17,"",106 if expanded else 64)
	W.caption(wide,"收起地图" if expanded else "展开地图")
	if p.phase==p.Phase.READY:
		var guide:=W.column(foot,4)
		W.text(guide,Goals.goal(a),20,W.NAVY,true)
		var hint:="点地面看地形。深色区域还没看清，红车可能从那里出现。"
		if a.expedition:hint="远征的面积是大地图的 4 倍。放大后拖小地图换战线，白框是眼前的区域。"
		W.text(guide,hint,17,W.FAINT)
		W.button(foot,p.mission_name(),p.pages.mission,"soft",60,19,"star",155)
	else:
		for id in 5:
			var label:="待命"
			if p.phase==p.Phase.PLAN:label=Plan.ACTIONS[p.orders.draft.orders[id].stance]
			elif p.phase==p.Phase.REVIEW:label=Plan.ACTIONS[p.report.orders[id].stance]
			else:label="执行"
			if s.load[id]:label="载货×"+str(s.load[id])
			if not s.life[id]:label="维修"
			var btn:=Roster.new(id,s.life[id],label,p.phase==p.Phase.PLAN and id==p.orders.selected)
			btn.pressed.connect(p.select_from_bar.bind(id))
			btn.disabled=p.phase==p.Phase.MOVING
			foot.add_child(btn)
	if expanded:_quick_orders()

func _heading(text:String)->HBoxContainer:
	var row:=W.row(rail)
	W.text(row,text,25,W.NAVY,true)
	row.add_child(UI.spacer())
	return row

func _options():
	var a:Arena=p.area
	var o:Dictionary=p.options
	var heading:=_heading("战术沙盘")
	var old:=W.button(heading,"三路练习",p.host.switch_drill.bind(true),"soft",46,17,"grid",127)
	W.caption(old,"三路练习")
	W.button(heading,"玩法",p.pages.help,"soft",46,17,"",64)
	var select:=W.button(rail,a.name+"    ▾",p.pages.choose,"primary",56,22)
	W.caption(select,"选择任务" if p.tab=="battle" else "选择战场")
	if p.tab=="battle":
		var b:=W.button(rail,"编辑地图    ·    "+str(a.board.get("name","我的地图")).left(9),p.host.go.bind("map"),"soft",52,17,"map")
		W.caption(b,"编辑地图")
	else:
		W.field_sizes(rail,o.field_size,func(n:int):p.change("field_size",n))
	var star:=Records.map_best(p.book,p.tab,a.index)
	if p.sim and a.mode!=Arena.M.FREE:
		var h:=W.column(W.block(rail,"fff5e0",12),5)
		var goal:=W.row(h)
		W.text(goal,"加星任务",18,W.GOLD,true)
		if p.tab!="battle":
			goal.add_child(UI.spacer())
			W.text(goal,"★".repeat(star)+"☆".repeat(3-star),22,"db8500",true)
		W.wrap(h,Goals.lesson(a),17,"764818")
	W.gap(rail)
	for spec in [["选择军师","军师    "+Squad.CAPTAINS[o.captain]+"   ·   "+Plan.TALENT[o.captain],"people",p.pages.captains],
			["开局部署","部署     "+Game.Staff.SHAPES[o.pattern],"layers",p.pages.shapes],
			["携带配件","配件     "+Arena.KITS[o.kit],"cube",p.pages.gear]]:
		var b:=W.button(rail,spec[1]+"    ›",spec[3],"soft",49,18,spec[2])
		W.caption(b,spec[0])
		b.disabled=p.sim==null
	var levels:=W.row(rail)
	for i in 2:
		W.button(levels,["初试","挑战"][i],p.change.bind("level",i),"dark" if o.level==i else "soft",48,18)
	var note:="红队按开局任务行动，有时会用计。"
	if a.tab=="armor":
		note="红队主力走中路。你想先去哪里？" if o.level==0 else "红队会观察信标和看得见的蓝车，调动两翼支援中路。"
	elif o.level and a.tab=="campaign" and a.index==5:
		note="最后两波会从南转到北。看下轮预告，留谁接应？"
	elif o.level and a.mode==Arena.M.CRYSTAL:
		note="红队会给运货车让路，也会追赶看得见的蓝队运货车。"
	elif o.level:
		note="红队会派车增援失守的据点，追赶看见的运货车。" if a.transport() else "红队会集中应对看见的蓝车，更常用计。"
	W.wrap(rail,note,16)
	W.gap(rail)
	var saved=p.entry().get("map_resume")
	var resume:=saved is Dictionary
	if resume:
		var label:="继续上局"
		var id:=Records.choice(saved,"index",Field.names(p.tab).size(),-1)
		if id>=0 and saved.get("log") is Array:label="继续 · %s · 第 %d 回合"%[Field.names(p.tab)[id],saved.log.size()+1]
		var play:=W.button(rail,label,p.resume,"orange",53,18,"play")
		W.caption(play,"继续上局")
	var row:=W.row(rail)
	var start:=W.button(row,"新开一局" if resume else "开始指挥",p.start,"dark" if resume else "orange",60,20,"play",177)
	start.disabled=not a.err.is_empty()
	W.button(row,"上局回放",p.play_record,"soft",60,18,"reset").disabled=not p.entry().get("map_last") is Dictionary

func _planning():
	var a:Arena=p.area
	var o:Orders=p.orders
	var s:Dictionary=o.game.state
	var id:=o.selected
	var op:Dictionary=o.draft.orders[id]
	var walk:Dictionary=o.walks[id]
	var live:bool=s.life[id]>0
	var heading:=_heading(Squad.NAMES[id])
	W.button(heading,"详情",p.pages.vehicle.bind(id),"soft",44,17,"",75)
	W.button(heading,"撤销",p.command.bind("undo"),"soft",44,17,"undo",95).disabled=o.undo.is_empty()
	var summary:=W.column(W.block(rail,"eaf4ff",12),6)
	var meta:=W.row(summary,4)
	W.text(meta,"耐久 %d / %d"%[s.life[id],Squad.HEALTH[id]],18,W.NAVY,true)
	meta.add_child(UI.spacer())
	W.text(meta,"路程 %d / %d 点"%[walk.used,walk.budget],17,W.BLUE,true)
	var loc:String=("卸货区" if walk.stop in a.bays[0] else a.title(walk.stop))+"  "+a.coord(walk.stop)
	var route:=W.row(summary,6)
	W.text(route,"本轮到  "+loc if live else "本轮在营地修理",17,W.NAVY,true)
	if a.n>=Field.World.EXPEDITION_FIELD and live:
		var rounds:=o.travel_rounds()
		if rounds:
			route.add_child(UI.spacer())
			var late:bool=rounds<0 or rounds+o.game.number()-1>a.ceiling
			var arrival:="约 %d 轮到达"%rounds if rounds>0 else "路程点不足"
			W.text(route,arrival,16,W.CORAL if late else W.SEA,true)
	W.wrap(summary,o.hint(),16,W.FAINT).custom_minimum_size.y=47
	var targets:=W.row(rail)
	for j in 3:
		var target:=W.button(targets,a.labels()[j],p.mark.bind(a.anchor(j,0)),"primary" if op.to==a.anchor(j,0) else "soft",47,17)
		W.caption(target,"前往"+a.labels()[j])
		target.disabled=not live
	var via:=W.row(rail)
	W.button(via,"途经点",p.command.bind("via"),"dark" if o.tool=="via" else "soft",47,17,"map").disabled=not live
	W.button(via,"回营",p.mark.bind(a.board.marks[0]),"soft",47,17,"home").disabled=not live
	W.button(via,"原地",p.command.bind("stay"),"soft",47,17).disabled=not live
	var posture:=W.row(rail,6)
	for j in 5:
		var b:=W.button(posture,Plan.ACTIONS[j],p.command.bind("state",j),"dark" if op.stance==j else "soft",48,17)
		b.disabled=not live or (j==4 and id==3)
	var group:=W.row(rail)
	W.button(group,"调全队",p.pages.shapes,"soft",51,18,"layers")
	var skill:=W.button(group,"用计   %d 点"%s.stock[0],p.pages.tactics,"primary",51,18,"bolt",170)
	W.caption(skill,"使用计策")
	if a.mode==Arena.M.DEFENSE:
		W.wrap(rail,Report.next_wave(p.sim),17,W.BLUE,true)
	var plan:=o.draft
	if plan.art:
		var chosen:=Plan.skill(plan.art,p.sim.captains[0])
		var text:=chosen+"   −%d 点"%Plan.COST[plan.art]
		if plan.art==3:text+="   "+Squad.SHORT[plan.driver]
		var clear:=W.button(rail,text+"    ×",p.command.bind("art",0),"soft",42,17)
		W.caption(clear,"取消计策")
	else:
		var hint:="点地面改路线。实线本轮走，虚线以后走。"
		if a.n>=Field.World.EXPEDITION_FIELD and walk.path.size()>1 and op.stance in [Plan.Stance.MOVE,Plan.Stance.GUARD]:
			hint="全程 %d 格，实线是本轮路线。估时含天气变化，遇到堵车或警戒会更慢。"%(walk.path.size()-1)
		if p.map.highlight==2:
			hint="橙色是预计射程。还需看见目标。" if op.stance not in [1,3] else "掩护或休整时停止发射。"
		elif p.map.highlight==3:hint="红色仅显示已发现红车的当前射程。"
		W.wrap(rail,hint,16)
	W.gap(rail)
	var tip:=W.column(W.block(rail,"fff6e4",12),5)
	var brief:=W.row(tip,4)
	brief.add_child(Crest.new(p.sim.captains[0],0,s.stock[0]))
	var reason:=W.column(brief,5)
	W.text(reason,"军师"+Squad.CAPTAINS[p.sim.captains[0]]+"   ·   "+("换个打法" if p.trial else "行军提醒"),17,W.GOLD,true)
	W.wrap(reason,Report.advice(p),16,"745024").custom_minimum_size.y=48
	W.gap(rail)
	if o.tool!="":
		W.button(rail,"取消选点",p.command.bind("clear"),"dark",57,19)
	elif p.trial:
		var row:=W.row(rail)
		W.button(row,"返回小结" if p.testing_live else "返回回放",p.return_to_record,"soft",57,18)
		W.button(row,"对比原回合",p.compare,"orange",57,18,"search",173)
	else:W.button(rail,"确认回合",p.confirm,"orange",60,21,"ok")

func update_clock():
	if not is_instance_valid(step):return
	meter.value=p.elapsed*100.
	step.text=["车队行进","警戒与交锋","装运与修理"][0 if p.elapsed<.55 else (1 if p.elapsed<.8 else 2)]

func _moving():
	W.gap(rail)
	W.centered(rail,"第 %d 回合"%p.report.no,27)
	step=W.centered(rail,"",20,W.BLUE)
	meter=ProgressBar.new()
	meter.custom_minimum_size.y=12
	meter.show_percentage=false
	rail.add_child(meter)
	update_clock()
	var row:=W.row(rail)
	W.button(row,"继续" if p.paused else "暂停",p.pause,"primary",51,18)
	W.button(row,"速度  %s×"%str(p.speed),p.change_speed,"soft",51,18)
	W.button(rail,"跳过动画",p.skip,"soft",51,18,"next")
	W.gap(rail)

func draw():
	rail.add_theme_constant_override("separation",6 if p.phase==p.Phase.REVIEW else 9)
	for part in [rail,top,foot,issue]:W.clear(part)
	issue.visible=p.sim==null
	if issue.visible:expanded=false
	panel.visible=not expanded
	if issue.visible:
		W.text(top,"检查营地与目标",20,"ffffff",true)
		var col:=W.column(issue)
		W.gap(col)
		W.wrap(col,p.area.err,23,W.CORAL,true)
		if p.tab=="battle":W.button(col,"去地图编辑",p.host.go.bind("map"),"primary",56,20)
		W.gap(col)
	else:_banner()
	if expanded:return
	match p.phase:
		p.Phase.READY:_options()
		p.Phase.PLAN:_planning()
		p.Phase.MOVING:_moving()
		p.Phase.REVIEW:Report.panel(p,rail)

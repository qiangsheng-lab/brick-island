extends RefCounted
## Tablet layout. Board and camera survive every order; only the command
## surface and readouts change. All actions are also available off the map.
const W=preload("res://features/turns/widgets.gd")
const UI=W.UI
const Crest=preload("res://features/turns/crest.gd")
const Records=preload("res://core/turns/records.gd")
const Match=Records.Match
const Squad=Match.Squad
const Field=Match.Field
const M=Field.Modes
var p
var score:HBoxContainer
var guide:HBoxContainer
var rail:VBoxContainer
var issue:PanelContainer

func setup(page):
	p=page
	var bg:=ColorRect.new()
	bg.color=Color("e3effc")
	p.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pair:=UI.hbox(16)
	p.add_child(pair)
	pair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pair.offset_top=16
	pair.offset_left=16
	pair.offset_right=-16
	pair.offset_bottom=-16
	var frame:=UI.panel("ffffff",0,20)
	var panel:=UI.panel("ffffff",19,20)
	panel.custom_minimum_size.x=388
	if p.host.left_handed:
		pair.add_child(panel)
		pair.add_child(frame)
	else:
		pair.add_child(frame)
		pair.add_child(panel)
	rail=W.column(panel,10)
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var stack:=W.column(frame,0)
	var head:=W.block(stack,"173154",11,17)
	score=W.row(head,13)
	stack.add_child(p.board)
	p.board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	issue=W.block(stack,"edf5ff",32)
	issue.size_flags_vertical=Control.SIZE_EXPAND_FILL
	guide=W.row(W.block(stack,"ffffff",15,17),12)

func _team(team:int):
	var turn:Dictionary=p.view
	var side:Dictionary=turn.sides[team]
	var lead:int=p.sim.captain if team==0 else p.sim.rival
	var pattern:String="自由阵" if side.form<0 else Squad.PATTERNS[side.form].name
	var tag:String="蓝队" if team==0 else "红队"
	var post:=UI.hbox(12)
	post.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	score.add_child(post)
	var points:int=turn.stock[team] if p.phase==p.Phase.REVIEW else side.before
	var art:=Crest.new(lead,team,points)
	var col:=UI.vbox(2)
	col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if team==0:
		post.add_child(art)
		post.add_child(col)
	else:
		post.add_child(UI.spacer())
		post.add_child(col)
		post.add_child(art)
	var a:=W.text(col,"%s · %s    %s"%[tag,Squad.CAPTAINS[lead],pattern],20,"ffffff",true)
	var note:String="%d 点计策"%points
	if p.phase!=p.Phase.REVIEW and side.spent:
		note+="   %s −%d"%[side.skill,side.spent]
	elif p.phase==p.Phase.PLAN and team==1:note+="   本轮不用计"
	elif p.phase==p.Phase.READY:note+="   "+Squad.MOTTO[lead]
	var b:=W.text(col,note,16,"a6ddff" if team==0 else "ffc3a9",true)
	if team==1:
		a.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		b.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func _banner():
	_team(0)
	var turn:Dictionary=p.view
	var col:=W.column(score,0)
	col.custom_minimum_size.x=244
	col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:String=p.sim.field.name
	W.centered(col,title,24,"ffdf89")
	var info:String=Field.World.WEATHER[turn.weather]
	if p.phase==p.Phase.READY:
		info+="   ·   "+str(Field.turns(p.sim.field))+" 回合"
	else:
		var current:=turn.score as Array
		if p.phase!=p.Phase.REVIEW:current=[turn.score[0]-turn.delta[0],turn.score[1]-turn.delta[1]]
		info+="   ·   "+p.sim.score_text(current)
	W.centered(col,info,17,"ffffff")
	_team(1)

func _footer():
	var f:Dictionary=p.sim.field
	var t:Dictionary=p.view
	var col:=W.column(guide,3)
	var label:=""
	var note:=""
	var title:="地形与计策"
	var action:Callable=p.pages.terrain
	match p.phase:
		p.Phase.READY:
			label="首轮预判    ·    "+Field.goal(f)
			note="点车看专长，点路看力量。红队先亮出打算，再由你指挥蓝队。"
		p.Phase.PLAN:
			var road:int=p.orders.lane()
			var info:Dictionary=t.sides[0].lines[road]
			label="%s预判    %d 车队力  +  %d 阵法  +  %d 计策  =  %d"%[Field.LANE[road],info.strength,info.formation,info.skill,info.total]
			note=Field.goal(f)
			action=p.pages.explain.bind(road)
			title="力量怎么算"
		p.Phase.MOVING:
			label="双方同时行动"
			note="蓝色和红色是两队的泡泡。金色数字是损伤，绿色数字是恢复。"
			title="跳过动画"
			action=p.skip
		p.Phase.REVIEW:
			label="第 %d 回合    ·    "%t.no
			if t.lesson and p.tab=="campaign":label+="做到了！"+Field.lesson(f)
			elif f.mode==M.Id.DEFENSE:label+="拦住 %d 朵云，漏过 %d 朵。"%t.delta
			elif f.mode==M.Id.TRANSPORT:label+="桥面增加 %d 段。"%t.delta[0]
			else:label+="本回合蓝队 +%d，红队 +%d。"%t.delta
			note="点任意一路看双方的阵法、计策和耐久变化。"
			title="回合记录"
			action=p.pages.history
	W.wrap(col,label,19,W.NAVY,true)
	W.wrap(col,note,17)
	var icon:String=["map","search","next","reset"][p.phase]
	W.button(guide,title,action,"soft",52,18,icon,155)

func _heading(title:String,help:=false):
	var row:=W.row(rail)
	W.text(row,title,25,W.NAVY,true)
	row.add_child(UI.spacer())
	if help:
		W.button(row,"战术沙盘",p.host.switch_drill.bind(false),"soft",48,17,"map",128)
		W.button(row,"玩法",p.pages.help,"soft",48,17,"",67)
	elif p.phase==p.Phase.PLAN:
		var undo:=W.button(row,"撤销",p.command.bind("undo"),"soft",48,17,"undo",100)
		undo.disabled=p.orders.undo.is_empty()

func _preparation():
	var opt:Dictionary=p.options
	var index:int=opt[Records.KEYS[p.tab]]
	_heading("三路练习",true)
	var selected:=Field.names(p.tab)[index] as String
	var pick:=W.button(rail,selected+"     ▾",p.pages.choose,"primary",59,22)
	W.caption(pick,"选择战场" if p.tab!="battle" else "选择任务")
	if p.tab=="battle":
		var edit:=W.button(rail,"编辑地图   ·   "+str(p.host.data.world.get("name","双岛争夺赛")).left(9),p.host.go.bind("map"),"soft",50,17,"map")
		edit.clip_text=true
		W.caption(edit,"编辑地图")
	else:
		var sizes:=W.row(rail)
		for n in [32,64]:
			W.button(sizes,("快速局  " if n==32 else "大地图  ")+str(n)+"×"+str(n),p.change.bind("field_size",n),"dark" if n==opt.field_size else "soft",48,17)
	if p.sim!=null:
		var star:=Records.best(p.book,p.tab,index)
		var line:=W.row(rail)
		var key:="兵法任务" if p.tab=="campaign" else "本局任务"
		var mission:=W.button(line,key,p.pages.mission,"soft",48,18,"star")
		if p.tab!="battle":W.text(line,"★".repeat(star)+"☆".repeat(3-star),23,"d88103",true)
		else:mission.text=key+"   ·   "+Field.GOALS[p.sim.field.mode]
	W.gap(rail)
	W.text(rail,"蓝队出战",18,W.FAINT,true)
	var role:=W.button(rail,"军师    %s     ·     %s    ›"%[Squad.CAPTAINS[opt.captain],Squad.SPECIALS[opt.captain][0]],p.pages.captains,"soft",53,18,"people")
	W.caption(role,"选择军师")
	var shape:=W.button(rail,"开局阵法       "+Squad.PATTERNS[opt.pattern].name+"    ›",p.pages.formations,"soft",53,18,"grid")
	W.caption(shape,"开局阵法")
	var part:=W.button(rail,"携带配件       "+Squad.KITS[opt.kit][0]+"    ›",p.pages.gear,"soft",53,18,"cube")
	W.caption(part,"携带配件")
	var row:=W.row(rail)
	for level in 2:
		W.button(row,Match.LEVELS[level],p.change.bind("level",level),"dark" if level==opt.level else "soft",48,19)
	W.text(rail,"红队轮换阵法，隔一轮才用计。" if opt.level==0 else "红队会观察上一轮的分兵，每轮都能用计。",16,W.FAINT)
	W.gap(rail)
	if not p.saved.is_empty():
		var g:Match=p.saved.game
		var resume:=W.button(rail,"继续 · %s · 第 %d 回合"%[g.field.name,g.number()],p.resume,"orange",57,18,"play")
		W.caption(resume,"继续上局")
	var buttons:=W.row(rail)
	var launch:=W.button(buttons,"开始布阵" if p.saved.is_empty() else "新开一局",p.start,"orange" if p.saved.is_empty() else "dark",60,20,"play",184)
	launch.disabled=not p.error.is_empty()
	var replay:=W.button(buttons,"上局回放",p.play_record,"soft",60,18,"reset")
	replay.disabled=p.last.is_empty()

func _planning():
	_heading("试排这一轮" if p.replay else "本轮指令")
	var id:int=p.orders.selected
	var lane:int=p.orders.lane()
	var f:Dictionary=p.sim.field
	var plan:Dictionary=p.orders.draft
	var status:Dictionary=p.view.sides[0]
	var info:=W.column(W.block(rail,"eaf4ff",13),6)
	var row:=W.row(info)
	W.text(row,Squad.NAMES[id],22,W.BLUE,true)
	row.add_child(UI.spacer())
	W.text(row,"耐久 %d/%d   力量 %d"%[p.sim.hp[0][id],Squad.HEALTH[id],status.units[id].value],17,W.NAVY,true)
	var broken:bool=p.sim.hp[0][id]==0
	var desc:String=Squad.TALENTS[id]
	if broken:desc="这一轮在营地维修，下一轮满耐久归队。"
	elif plan.orders[id]==1:desc="少 1 点力量，停止发射，给本路前车抵挡损伤。"
	elif plan.orders[id]==2:desc="本轮不出力，恢复耐久。有人休整时，队伍多回 1 点计策。"
	var description:=W.wrap(info,desc,17,W.FAINT)
	description.custom_minimum_size.y=51
	W.text(rail,"点蓝车选队员，再点一路调车",17,W.FAINT,true)
	var targets:=W.row(rail)
	var actions:=W.row(rail)
	for j in 3:
		var move:=W.button(targets,Field.LANE[j],p.command.bind("place",j),"primary" if lane==j else "soft",50)
		W.caption(move,"调往"+Field.LANE[j])
		move.disabled=broken
		var act:=W.button(actions,Squad.ACTIONS[j],p.command.bind("action",j),"dark" if not broken and j==plan.orders[id] else "soft",50)
		act.disabled=broken
	var group:=W.row(rail)
	W.button(group,"换阵",p.pages.formations,"soft",54,19,"grid")
	var skill:=W.button(group,"用计  "+str(p.sim.stock[0])+" 点",p.pages.tactics.bind(lane),"primary",54,18,"bolt",190)
	W.caption(skill,"使用计策")
	if plan.art>0:
		var clear:=W.button(rail,Field.LANE[plan.target]+"   "+status.skill+"   −%d 点    ×"%status.spent,p.command.bind("skill",0,lane),"soft",48,18)
		W.caption(clear,"取消计策")
	else:
		W.wrap(rail,"每轮最多用一计。力量不够时，可以换阵或借地形帮忙。",17)
	W.gap(rail)
	var note:=W.column(W.block(rail,"fff5df",13),4)
	W.text(note,"军师"+Squad.CAPTAINS[p.sim.captain]+"的提醒",17,W.GOLD,true)
	W.wrap(note,p.orders.advice(),17,"795020").custom_minimum_size.y=52
	W.gap(rail)
	if p.replay:
		var compare:=W.row(rail)
		W.button(compare,"返回回放",p.return_to_record,"soft",62)
		W.button(compare,"对比原回合",p.pages.compare,"orange",62,20,"search",194)
	else:W.button(rail,"确认回合",p.confirm,"orange",63,22,"ok")

func _review():
	var t:Dictionary=p.view
	var f:Dictionary=p.sim.field
	var final:bool=p.final_turn()
	var result:Dictionary=p.sim.result()
	_heading("回放 · 第 %d 回合"%t.no if p.replay else (result.title if final else "回合小结"))
	if final and f.mode!=M.Id.FREE:
		if result.won:
			W.text(rail,"★".repeat(result.stars)+"☆".repeat(3-result.stars),34,"d88103",true)
		if p.reward:W.wrap(rail,"获得配件 · "+Squad.KITS[f.index+1][0]+"，下次可以带上。",17,W.SEA,true)
	W.wrap(rail,p.sim.score_text(t.score),21,W.NAVY,true)
	for lane in 3:
		var hit:Dictionary=t.sides[0].lines[lane]
		var caption:String=Field.LANE[lane]+"   "+t.labels[lane]
		var info:="蓝队未受损"
		if hit.hit>0:info=Squad.SHORT[hit.target]+" −%d"%hit.hit
		if hit.blocked>0:info=(info+"  " if hit.hit else "")+"挡下 %d"%hit.blocked
		var b:=W.button(rail,caption+"   ·   "+info+"   ›",p.pages.explain.bind(lane),"soft",52,17)
		W.caption(b,Field.LANE[lane]+"详情")
	W.gap(rail)
	var summary:=W.column(W.block(rail,"e9f6f1" if t.lesson else "edf4fb",13),6)
	if f.mode!=M.Id.FREE:
		var met:bool=p.sim.lesson_turn>0 and p.sim.lesson_turn<=t.no
		W.text(summary,"第 %d 回合完成加星任务"%p.sim.lesson_turn if met else "加星任务",17,W.SEA if met else W.BLUE,true)
		W.wrap(summary,Field.lesson(f),18,W.NAVY,true)
	if final:
		var n:int=p.sim.breakdowns
		W.wrap(summary,"全程没有车停驶。" if n==0 else "共有 %d 次停驶。试试提前掩护或休整。"%n,17)
	else:
		var next_weather:int=Field.weather(f,t.no+1)
		var flag:int=Field.feature(f,t.no+1)
		var next:String="下轮"+Field.World.WEATHER[next_weather]
		if flag>=0:next+=(" · 双云在" if f.mode==M.Id.DEFENSE else " · 金旗在")+Field.LANE[flag]
		W.wrap(summary,next+"。蓝队有 %d 点计策。"%t.stock[0],17)
	W.gap(rail)
	if p.replay:
		var row:=W.row(rail)
		W.button(row,"上一回合",p.play_record.bind(t.no-2),"soft").disabled=t.no<=1
		if final:W.button(row,"重新回放",p.play_record,"primary")
		else:W.button(row,"下一回合",p.advance,"primary")
		var other:=W.row(rail)
		W.button(other,"退出回放",p.prepare,"dark",55)
		W.button(other,"换个打法",p.experiment,"orange",55)
	elif final:
		if result.won and f.tab!="battle" and f.index+1<Field.names(p.tab).size():
			W.button(rail,"下一关   "+Field.names(p.tab)[f.index+1],p.next_stage,"orange",57,20,"next")
		var row:=W.row(rail)
		W.button(row,"再试一次",p.retry,"primary",56)
		W.button(row,"回到准备",p.prepare,"soft",56)
	else:W.button(rail,"下一回合",p.advance,"orange",62,22,"next")

func draw():
	for node in [rail,score,guide,issue]:W.clear(node)
	issue.visible=p.view.is_empty()
	if issue.visible:
		W.text(score,"检查三路通行",22,"ffffff",true)
		var v:=W.column(issue)
		W.gap(v)
		W.wrap(v,p.error,23,W.CORAL,true)
		if p.tab=="battle":W.button(v,"去地图编辑",p.host.go.bind("map"),"primary",58,21)
		W.gap(v)
	else:
		_banner()
		_footer()
	match p.phase:
		p.Phase.READY:_preparation()
		p.Phase.PLAN:_planning()
		p.Phase.MOVING:
			W.gap(rail)
			W.centered(rail,"第 %d 回合"%p.view.no,28)
			W.centered(rail,"正在执行指令",20,W.FAINT)
			W.gap(rail)
		p.Phase.REVIEW:_review()

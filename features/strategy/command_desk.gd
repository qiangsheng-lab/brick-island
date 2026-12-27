extends RefCounted
## Keep the field free of modal menus while issuing ordinary commands.
## Context buttons are rebuilt only on a selection or tool change.
const UI=preload("res://shared/ui/ui.gd")
const S=preload("res://core/strategy/strategy_sim.gd")
const R=S.R
const M=S.Modes
const O=S.Orders
const Shop=preload("res://features/strategy/production.gd")
var p
var shop:=Shop.new()
var score:Label
var stock:Label
var pop:Label
var alert:Button
var objective:Button
var caption:Label
var status:Label
var context:HBoxContainer
var undo:Button
var classroom:Button
var assistance:Button
var _at_risk:=[]
var tactic:Button
var groups:=[]
var dock:PanelContainer
var _press:=-1
var _elapsed:=0.0
var _signature:=""
var _alert_site:=-1

func header(row:HBoxContainer):
	var summary:=UI.hbox(12)
	row.add_child(summary)
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.add_child(UI.spacer())
	score=p._label(summary,"",21,UI.NAVY,true)
	summary.add_child(UI.spacer())
	p.time_label=p._label(summary,"",21,"45698f",true)
	stock=p._label(summary,"",19,"a85909",true)
	pop=p._label(summary,"",19,UI.BLUE,true)
	summary.add_child(UI.spacer())
	p.pause_button=p._button(row,"暂停",p._toggle_pause,"primary",88,54,20)
	p.step_button=p._button(row,"单步",p._single_step,"soft",74,54)
	p.speed_button=p._button(row,"1 ×",p._cycle_speed,"soft",77,54)
	var help=p._act(row,"help",p.guide.help,"","soft",54)
	help.tooltip_text="指挥帮助"
	for b in [p.pause_button,p.step_button,p.speed_button,help]:
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(p.host._margin(4))

func draw():
	shop.p=p
	_signature=""
	_press=-1
	groups=[]
	tactic=null
	var hint=p._make_panel(p.hud,16,14,535,78,7)
	objective=p._button(hint,"",p.guide.objectives,"dark",0,50,18)
	objective.tooltip_text="查看目标"
	var notice=p._make_panel(p.hud,-494,14,-15,78,7)
	alert=p._button(notice,"",_locate_alert,"soft",0,50,17)
	alert.tooltip_text="定位最新事件"
	dock=p._make_panel(p.hud,16,94,133,493,8)
	var col:=UI.vbox(7)
	dock.add_child(col)
	p._button(col,"回基地",p.orders.home,"primary",0,53)
	if not p.replaying:
		p._button(col,"建造",shop.build,"soft",0,53)
		p._button(col,"生产",shop.produce,"soft",0,53)
		for i in 3:
			var b=p._button(col,"",Callable(),"soft",0,53)
			b.tooltip_text="长按保存 %d 队，轻点召回"%(i+1)
			b.button_down.connect(_down.bind(i))
			b.button_up.connect(_up.bind(i))
			groups.append(b)
		if p.sim.board.has("battlefield"):
			tactic=p._button(col,"战法",_tactics,"orange",0,52)
		elif p.sim.mode==M.Id.FREE:
			p._button(col,"结束演练",p._request_stop,"dark",0,52,17)
		else:p._button(col,"战报",p.guide.logbook,"dark",0,52)
	else:
		p._label(col,"观战中",17,"526d93",true)
		p._button(col,"下一辆",p._cycle_unit)
		p._button(col,"战报",p.guide.logbook)
		p._button(col,"退出回放",p._stop,"dark",0,52,17)
		dock.offset_bottom=386
	var map_panel=p._make_panel(p.hud,-201,-236,-14,-14,9)
	var map_col:=UI.vbox(6)
	map_panel.add_child(map_col)
	var map=p.Minimap.new()
	map_col.add_child(map)
	map.setup(p)
	map.custom_minimum_size=Vector2(168,168)
	p._label(map_col,"点小地图定位",16,"527092",true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var card=p._make_panel(p.hud,16,-147,-216,-14,12)
	var body:=UI.vbox(6)
	card.add_child(body)
	var top=p._strip(body)
	caption=p._label(top,"",21,UI.NAVY,true)
	status=p._label(top,"",17,"45698f")
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.clip_text=true
	assistance=p._button(top,"",_locate_damage,"orange",132,48,17)
	assistance.tooltip_text="定位需要支援的单位"
	undo=p._button(top,"撤销",p.orders.undo,"soft",116,48,17)
	p._button(top,"战况",p.guide.logbook,"soft",76,48,17).tooltip_text="事件记录"
	classroom=p._button(top,"战场课堂",p.study.open.bind(p),"dark",162,48,17)
	classroom.name="FieldClass"
	context=p._strip(body)

func _down(index:int):
	_press=index
	_elapsed=0.0

func _up(index:int):
	if _press==index:
		_press=-1
		p.orders.squad(index,false)

func step(dt:float):
	if _press<0:return
	_elapsed+=dt
	if _elapsed>=.5:
		var which:=_press
		_press=-1
		p.orders.squad(which,true)

func _locate_alert():
	if _alert_site>=0:p.locate(_alert_site)

func _locate_damage():
	if _at_risk.is_empty():return
	var current:Array=p.orders.ids()
	var last:int=_at_risk.find(current[0]) if current.size()==1 else -1
	var id:int=_at_risk[(last+1)%_at_risk.size()]
	p.orders.choose([id])
	p.locate(p.sim.grid.cell_at(p.sim.units[id].pos))

func _support(s):
	# A delivery notification can replace the last damage alert. Keep a
	# separate shortcut until the affected unit is helped or leaves play.
	_at_risk.clear()
	if not p.replaying and not s.finished():
		for u in s.units:
			if S.Economy.can_restore(u,0) and (u.offline or u.move_factor<=0 or u.hp*2<=u.max_hp):
				_at_risk.append(u.id)
	assistance.visible=not _at_risk.is_empty() and p.orders.action.is_empty()
	assistance.text="待援 %d   ›"%_at_risk.size()

func _tactics():
	var col=p.pause_dialog("选择战法   ·   每局一次")
	p._label(col,"战法持续 6 秒，可以先暂停整队，再同时出发。")
	for i in 2:
		var text:=S.Front.skill_name(p.sim.mode,i)
		var description:="蓝队移动速度提升一半" if p.sim.mode!=M.Id.DEFENSE else "防御塔射速翻倍"
		if i==1:description="红队移动速度减半"
		p._button(col,text+"     "+description,_use_skill.bind(i),"primary" if i==0 else "soft",0,60)

func _use_skill(i:int):
	if p.orders.send("skill",i):p._close_popup()

func score_text(s)->String:
	match int(s.mode):
		M.Id.DEFENSE:return "第 %d / %d 波     漏过 %d / 5"%[s.waves_sent,s.goal,s.score[1]]
		M.Id.TRANSPORT:return "建材 %d / 9     桥段 %d / 3"%[s.convoys[0],s.score[0]]
		M.Id.FREE:return "自由演练     补给站 %d / 2"%s.post_owners.count(0)
	return "蓝 %d    ·    红 %d     目标 %d"%[s.score[0],s.score[1],s.goal]

func instruction(s)->String:
	if s.finished():return s.result+"     ·    查看战报"
	if s.mode==M.Id.DEFENSE:
		if s.waves_sent==s.goal:return "最后一波，清理剩余云团"
		return "守住蓝营    ·    %d 秒后第 %d 波"%[ceili((s.next_wave-s.ticks)/10.0),s.waves_sent+1]
	if s.mode==M.Id.TRANSPORT and s.score[0]>s.post_owners.count(0):
		return "建桥等待供料    ·    再占一座补给站"
	if s.mode==M.Id.CRYSTAL and s.next_cargo[0]>s.ticks:
		return "护送运输车    ·    %d 秒后补货"%ceili((s.next_cargo[0]-s.ticks)/10.0)
	if s.board.get("armor",false):
		var lines:=[]
		for i in 3:lines.append(S.Front.AREAS[i]+" "+["蓝","红","中立"][s.owners[i]])
		return "     ".join(lines)
	return S.Front.brief(s.board)

func update():
	var s=p.sim
	var o=p.orders
	if not is_instance_valid(context) or not context.is_inside_tree():return
	dock.visible=not s.finished()
	if is_instance_valid(score):
		score.text=score_text(s)
		p.time_label.text=p._format_time(s.ticks/10 if s.mode==M.Id.FREE else s.remaining())
		var budget:Dictionary=s.economy.projection(s,0,s.logbook.pending)
		stock.text="积木 %d"%budget.bricks
		pop.text="人口 %d/%d"%[budget.population,R.MOBILES]
		p.pause_button.text="战报" if s.finished() else ("暂停" if p.playing else "继续")
		p.step_button.disabled=s.finished()
		p.speed_button.text=str(p.speed).trim_suffix(".0")+" ×"
	objective.text=instruction(s)
	classroom.text=p.study.watch.caption(s)
	classroom.tooltip_text=p.study.watch.task
	if not s.alerts.is_empty():
		var last:Dictionary=s.alerts.back()
		_alert_site=last.cell
		alert.text="%s    %s    ›"%[p._format_time(last.tick/10),last.text]
	if is_instance_valid(tactic):
		var active:int=ceili((s.front.end_tick-s.ticks)/10.0)
		tactic.disabled=s.front.used>=0 or s.logbook.pending.any(func(c):return c.action=="skill")
		tactic.text="剩 %d 秒"%active if active>0 else ("已用" if tactic.disabled else "战法")
	for i in groups.size():
		var count:int=o.group.slots[i].size()
		groups[i].text="%d 队  ·  %s"%[i+1,str(count) if count else "—"]
	var pending:int=s.logbook.pending.size()
	undo.visible=not p.replaying and (not p.playing or pending>0) and not s.finished()
	undo.disabled=pending==0
	undo.text="撤销  %d"%pending
	_support(s)
	_card(s,o)

func _card(s,o):
	var list:Array=o.ids()
	var primary:Dictionary=s.units[list[0]] if not list.is_empty() else {}
	var production:bool=primary.get("left",0)>0
	var state:=[list,o.action,o.building,o.group.form,o.group.append,o.ghost,o.problem,production,p.replaying,s.finished(),p.focus_i]
	var token:=str(state)
	caption.text="蓝队指挥"
	status.text="点选单位，长按空地拖动框选，长按队号保存分队"
	if not primary.is_empty():
		caption.text=R.NAMES[primary.design] if list.size()==1 else "已选 %d 个单位"%list.size()
		if primary.design=="custom" and list.size()==1:caption.text=s.snap.rosters[0].custom.title.left(12)
		var hp:="   %d / %d"%[primary.hp,primary.max_hp] if primary.max_hp else ""
		var task:String=primary.state
		if not primary.jobs.is_empty():task=O.CAPTIONS[primary.jobs[0].action]+" · "+task
		if primary.jobs.size()>1:task+="    %d 项指令"%primary.jobs.size()
		status.text=hp+"    "+task+"    "+primary.fault
		if primary.left>0:
			status.text="施工进度  %d%%     工程队靠近才能施工"%roundi(100.0*(1.0-float(primary.left)/R.TIME[primary.design]))
		elif not primary.queue.is_empty():
			var next:Dictionary=primary.queue.front()
			status.text+="   %s  %d 秒    队列 %d / 5"%[R.NAMES[next.design],ceili(next.left/10.0),primary.queue.size()]
		elif list.size()>1:status.text="点地面前往，点对方集火。开启排队可安排四段行动。"
	if p.replaying:
		caption.text="上局回放" if p.focus_i<0 else s.units[p.focus_i].unit_name+"   "+s.units[p.focus_i].state
		status.text="只读观察    ·    "+s.board.name+"    ·    "+p._format_time(s.ticks/10)+" / "+p._format_time(int(s.snap.end_tick)/10)
	elif s.finished():status.text=s.result
	elif o.action=="build":
		caption.text="建造"+R.NAMES[o.building]
		status.text=o.problem if not o.problem.is_empty() else ("点地面选址，虚线圈内可以建设" if o.ghost<0 else "确认后工程队会前往施工")
	elif not o.action.is_empty():status.text=o.TARGETS[o.action]
	if _signature==token:return
	_signature=token
	for child in context.get_children():
		context.remove_child(child)
		child.queue_free()
	p.closeup_button=null
	if s.finished():
		p._button(context,"查看战报",p.guide.report,"primary")
		p._button(context,"返回准备",p._stop)
		return
	if not o.action.is_empty():
		if o.action=="build":
			var send=p._button(context,"确认建造",o.confirm,"orange",180,52)
			send.disabled=o.ghost<0 or not o.problem.is_empty()
		p._button(context,"取消指令",o.cancel,"soft",165,52)
		return
	if p.replaying:
		p._button(context,"切换跟随",p._cycle_unit,"primary")
		p._button(context,"全图",p._recenter)
	elif primary.is_empty():
		p._button(context,"全选战车",_fighters,"primary")
		p._button(context,"工程队",_workers)
		p._button(context,"前往目标",p.locate.bind(s.board.marks[2]))
		for i in 2:p._button(context,["北补给站","南补给站"][i],p.locate.bind(s.board.posts[i]))
	elif o.site>=0:
		if primary.left>0:
			p._button(context,"继续施工",shop.continue_work.bind(o.site),"primary")
			p._button(context,"取消施工",o.send.bind("cancel"))
		elif primary.design in ["hq","factory"]:
			p._button(context,"生产队列",shop.line.bind(o.site),"primary")
			p._button(context,"设置集结点",o.target.bind("rally"))
		elif primary.design=="tower":p._button(context,"集火",o.target.bind("focus"),"primary")
		else:p._button(context,"查看维修范围",p.locate.bind(primary.origin))
		p._button(context,"工程队",_workers)
		if primary.design!="hq":p._button(context,"维修",o.send.bind("service"))
	else:
		if list.all(func(id):return s.units[id].design=="worker"):
			p._button(context,"采集",o.target.bind("harvest"),"primary")
			p._button(context,"建造",shop.build)
			p._button(context,"抢修",o.target.bind("repair"))
			p._button(context,"撤退",o.target.bind("retreat"))
		else:
			if s.mode in [M.Id.CRYSTAL,M.Id.TRANSPORT] and S.Duties.eligible(primary,"deliver"):
				p._button(context,"运输",o.target.bind("deliver"),"primary")
			elif list.any(func(id):return S.Duties.shooter(s.units[id])):
				p._button(context,"进攻",o.target.bind("attack_move"),"primary")
			else:p._button(context,"移动",o.target.bind("move"),"primary")
			p._button(context,"防守",o.target.bind("guard"))
			p._button(context,"撤退",o.target.bind("retreat"))
			p._button(context,"护送",o.target.bind("escort"))
		p._button(context,O.FORMS_TEXT[o.group.form],o.formation,"soft").tooltip_text="切换队形"
		p._button(context,"排队开" if o.group.append else "排队关",o.queue,"dark" if o.group.append else "soft")
		p._button(context,"更多",_more,"dark")
	if not p.replaying and not primary.is_empty():
		p._button(context,"跟随" if p.focus_i!=primary.id else "停止跟随",_follow.bind(primary.id))
		p._button(context,"取消选择",o.choose.bind([]))
	if p.replaying or (not primary.is_empty() and primary.kind==0):
		p.closeup_button=p._button(context,"轮履特写" if p._prior_camera.is_empty() else "退出特写",p._toggle_closeup)

func _follow(id:int):
	if id!=p.focus_i:p._focus(id)
	else:
		p.focus_i=-1
		p._update_score()

func _fighters():
	var list:=[]
	for u in p.sim.units:
		if u.team==0 and u.kind==0 and u.active and S.Duties.shooter(u):list.append(u.id)
	if list.is_empty():p.host.toast("暂时没有带武器的蓝队战车")
	else:p.orders.choose(list)

func _workers():
	var list:=[]
	for u in p.sim.units:
		if u.team==0 and u.design=="worker" and u.active:list.append(u.id)
	p.orders.choose(list)

func _more():
	var col=p.pause_dialog("小队任务")
	var grid=p._grid(col,2)
	for verb in ["move","attack_move","focus","guard","harvest","deliver","repair","service"]:
		var b=p._button(grid,O.CAPTIONS[verb],_extra.bind(verb),"soft",195,58)
		if verb=="deliver":b.disabled=p.sim.mode not in [M.Id.CRYSTAL,M.Id.TRANSPORT]
		if verb=="service":
			b.disabled=not p.orders.ids().any(func(id):return S.Economy.can_restore(p.sim.units[id],0))
			b.text="原地维修 / 休息"
		if verb=="attack_move":b.disabled=not p.orders.ids().any(func(id):return S.Duties.shooter(p.sim.units[id]))
		if verb in ["focus","harvest","repair","deliver"]:
			b.disabled=b.disabled or not p.orders.ids().any(func(id):return S.Duties.eligible(p.sim.units[id],verb))
	p._label(col,"抢修需要工程队员到场。原地维修时，单位暂停行动 2 秒。",17)

func _extra(verb:String):
	p._close_popup()
	if verb=="service":
		var count:=0
		for id in p.orders.ids():
			if S.Economy.can_restore(p.sim.units[id],0) and p.orders.send("service",-1,"",[id]):count+=1
		if count==0:p.host.toast("当前小队无需维修")
	else:p.orders.target(verb)

func _quick_orders()->Array:
	var s=p.sim
	var o=p.orders
	if o.site>=0:
		var site:Dictionary=s.units[o.site]
		if site.left>0:return ["resume","scrap"]
		var options:=["build","workers"]
		if site.design in ["factory","hq"]:options=["train","rally","workers","build"]
		elif site.design=="tower":options.push_front("focus")
		if S.Economy.can_restore(site,0):options.append("service")
		return options
	var cargo:bool=s.mode in [M.Id.CRYSTAL,M.Id.TRANSPORT]
	if o.group.ids.all(func(id):return s.units[id].design=="worker"):
		return ["build","repair","harvest","retreat","deliver" if cargo else "guard","move"]
	var options:=["move","escort","retreat","guard"]
	if o.group.ids.any(func(id):return S.Duties.shooter(s.units[id])):
		options.push_front("focus")
		options.push_front("attack_move")
	if cargo and o.group.ids.any(func(id):return S.Duties.eligible(s.units[id],"deliver")):
		if options.size()==6:options.erase("move")
		options.push_front("deliver")
	return options

func wheel(at:Vector2)->Control:
	var wheel:=Control.new()
	p.hud.add_child(wheel)
	wheel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var center:=at.clamp(Vector2(174,154),p.hud.size-Vector2(174,154))
	UI.place(wheel,center.x-160,center.y-140,320,280)
	var options:=_quick_orders()
	var extra:={"workers":"工程队","resume":"继续施工","scrap":"取消施工"}
	for i in options.size():
		var angle:float=TAU*i/options.size()-PI*.5
		var verb:String=options[i]
		var b=p._button(wheel,O.CAPTIONS.get(verb,extra.get(verb)),_wheel_order.bind(verb),"dark",98,54)
		UI.place(b,111+120*cos(angle),113+104*sin(angle),98,54)
	var close=p._button(wheel,"取消",p.orders.cancel,"orange",86,54)
	UI.place(close,117,113,86,54)
	return wheel

func _wheel_order(verb:String):
	p.orders.cancel()
	match verb:
		"build":shop.build()
		"train":shop.line(p.orders.site)
		"resume":shop.continue_work(p.orders.site)
		"scrap":p.orders.send("cancel")
		"workers":_workers()
		"service":_extra(verb)
		_:p.orders.target(verb)

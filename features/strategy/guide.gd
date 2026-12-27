extends RefCounted
## The coach watches successful actions. Dismissing it never issues commands,
## spends a resource, unlocks a prize, or changes a replay.
const UI=preload("res://shared/ui/ui.gd")
const S=preload("res://core/strategy/strategy_sim.gd")
const M=S.Modes
const TIPS=[
	["收集积木","两名工程队员已在采集。看他们把积木送回基地，库存就会上涨。"],
	["建车辆工厂","点左边的建造，选择工厂。点蓝营附近的空地，确认建造。"],
	["增派队员","点生产，进入指挥部或完工的工厂，挑选单位，再点完成安排。"],
	["组建小队","长按空地再拖动，框选蓝队。长按左边的 1 队保存，轻点可以召回。"],
	["占领补给站","选中战车，点小地图切到绿色圆点，再点站旁地面。留在圈里直到它变蓝。"],
	["照顾队友","受损后可撤退或在更多里原地维修。工程队能抢修，维修站也能自动修车。"]]
var p
var _coach:PanelContainer
var _title:Label
var _text:Label
var _next:Button
var _index:=0

func reset():
	if is_instance_valid(_coach):
		_coach.hide()
		_coach.queue_free()
	_coach=null

func begin(force:=false):
	if p.replaying or p.sim==null or p.sim.finished():return
	if not force and p.host.progress("strategy").get("trained")==true:return
	reset()
	_index=0
	_coach=p._make_panel(p.hud,-466,92,-96,299,14)
	var col:=UI.vbox(8)
	_coach.add_child(col)
	_title=p._label(col,"",20,UI.BLUE,true)
	_text=p._label(col,"",17)
	_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size=Vector2(312,77)
	var row=p._strip(col)
	p._button(row,"跳过引导",_leave,"soft",0,48,17)
	_next=p._button(row,"下一步",_advance,"primary",0,48,17)
	_explain()

func _leave():
	reset()
	var config:Dictionary=p.host.progress("strategy")
	config.trained=true
	p.host.save_progress("strategy",config)

func _explain():
	_title.text="%d / %d     %s"%[_index+1,TIPS.size(),TIPS[_index][0]]
	_text.text=TIPS[_index][1]
	_next.text="完成" if _index==TIPS.size()-1 else "下一步"

func _advance():
	_index+=1
	if _index==TIPS.size():_leave()
	else:_explain()

func update():
	if not is_instance_valid(_coach) or p.sim==null:return
	var e=p.sim.economy
	if p.sim.finished():
		reset()
		return
	var done:=[e.income[0]>=10,e.built[0]>0,e.made[0]>0,p.orders.group.slots.any(func(g):return not g.is_empty()),p.sim.post_owners.has(0),e.fixed[0]>0]
	if done[_index]:_advance()

func help():
	var col=p.pause_dialog("即时战略   ·   指挥手册")
	for row in [
		["选兵","点蓝队选一个，双击选屏内同类。长按空地再拖动可框选。"],
		["调度","点地面移动，点对方集火。长按自己人打开环形菜单。"],
		["编队","长按队号保存，轻点召回。可切换纵队、横队、分散。"],
		["计划","暂停后仍能下令。打开排队可连下四段指令，执行前可撤销。"],
		["视角","单指拖地图，双指捏合与旋转。小地图只移动视角。"],
		["补给","工程队自动采集。补给站每秒供给 1 块，也可在周围建造。"],
		["受损","点更多可抢修。队员体力耗尽会回营，战车报废需重新生产。"],
		["通行","中型和重型坦克需要三格通道。山地、浅滩和泥地减速。"]]:
		var line=p._strip(col)
		p._label(line,row[0]+"    ",18,UI.BLUE,true)
		p._label(line,row[1],18)
	if p.sim!=null and not p.replaying and not p.sim.finished():
		p._button(col,"重新打开六步引导",_restart,"soft")
	p._button(col,"明白了",p._close_popup,"primary")

func _restart():
	p._close_popup()
	begin(true)

func objectives():
	var s=p.sim
	if s.finished():
		report()
		return
	var col=p.pause_dialog(s.board.name+"   ·   行动目标")
	p._label(col,S.Front.brief(s.board),20,UI.BLUE,true)
	p._label(col,p.desk.score_text(s),18)
	if s.mode==M.Id.CAPTURE:p._label(col,"蓝色表示已经守住，双方人数相同时占领进度暂停。",18)
	if s.mode==M.Id.CRYSTAL:p._label(col,"运输车会自动装货，空车到达中央后要等下一批物资。",18)
	if s.mode==M.Id.TRANSPORT:p._label(col,"派人靠近两个绿色补给站，直到圆圈变蓝。",18)
	if s.mode==M.Id.DEFENSE:p._label(col,"把塔建在道路两旁，留意金色的加强云。",18)
	if s.board.has("battlefield"):
		for text in S.Front.challenges(s.board):p._label(col,"★   "+text,17,"a35a00")
	var targets=p._strip(col)
	for i in 2:
		var owner:int=s.post_owners[i]
		p._button(targets,["北","南"][i]+"补给站  ·  "+["蓝","红","中立"][owner],_locate.bind(s.board.posts[i]))
	var row=p._strip(col)
	if s.board.flags.size()==3:
		for i in 3:p._button(row,S.Front.AREAS[i],_locate.bind(s.board.flags[i]),"primary")
	else:p._button(row,"前往目标",_locate.bind(s.board.marks[2]),"primary")

func _locate(cell:int):
	p._close_popup()
	p.locate(cell)

func _stats(col):
	var s=p.sim
	var e=s.economy
	p._label(col,"获得 %d 积木     消耗 %d     建成 %d 座     生产 %d 个"%[e.income[0],e.spent[0],e.built[0],e.made[0]],18)
	p._label(col,"占领 %d 次     补给站收入 %d     维修 %d 次     损失 %d 个"%[s.front.captures[0],e.posts[0],e.fixed[0],s.casualties[0]],18)

func logbook():
	var col=p.pause_dialog("战况记录    ·    点事件查看位置")
	_stats(col)
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(590,379)
	col.add_child(scroll)
	var list:=UI.vbox(5)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var alerts:Array=p.sim.alerts
	for i in range(alerts.size()-1,-1,-1):
		var a:Dictionary=alerts[i]
		var b=p._button(list,"%s      %s"%[p._format_time(a.tick/10),a.text],_locate.bind(a.cell),"soft",0,49,17)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT

func report():
	reset()
	var s=p.sim
	var grade:Dictionary=s.front.assessment(s)
	var col=p._popup(("上局回放   ·   " if p.replaying else "")+s.result)
	p._label(col,"%s    %s    %s"%[s.board.name,S.DIFFICULTY[s.level],p._format_time(s.ticks/10)],18,"597595")
	p._label(col,p.desk.score_text(s),23,UI.BLUE,true)
	_stats(col)
	if s.board.has("battlefield"):
		p._label(col,"★".repeat(grade.stars)+"☆".repeat(3-grade.stars),29,"ef961b",true)
		var extra:=S.Front.challenges(s.board)
		for j in 2:p._label(col,("完成    " if [grade.secondary,grade.efficient][j] else "未完成    ")+extra[j],17)
	p._label(col,s.front.advice(s),18,UI.NAVY,true)
	var row=p._strip(col)
	p._button(row,"返回准备",p._stop,"soft")
	p._button(row,"事件记录",logbook,"soft")
	if not p.prep.last.is_empty():p._button(row,"从头回放",p._begin.bind(true),"primary")
	if not p.replaying:p._button(row,"再试一次",p._begin.bind(false),"orange")

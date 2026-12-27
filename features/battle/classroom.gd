extends RefCounted
## Optional, shared between the preparation screen, classic and strategy
## rounds, replays and reports. Buttons here never dispatch game commands.
const UI=preload("res://shared/ui/ui.gd")
const Study=preload("res://core/strategy/field_study.gd")
const Reader=preload("res://core/strategy/terrain_reader.gd")
const Board=preload("res://features/battle/study_map.gd")
const Graph=preload("res://features/battle/study_graph.gd")
const Practice=preload("res://features/battle/campaign_practice.gd")
const Cards=preload("res://features/battle/campaign_cards.gd")
const TEAL:="13735e"
const OCHRE:="a65308"
var watch:=Study.new()
var practice:=Practice.new()
var reader:=Reader.new()
var map:Board
var _page
var _tabs:={}
var _detail:VBoxContainer
var _tile:Label
var _section:=0
var _preview:=false
var _study:Study
var _caption:Label
var _check:Button
var _preview_game
var _next:Button
var _return:Button
var _campaign_cards:Cards

func entry(p, parent:Control, index:int, rts:bool) -> Button:
	var b:Button=p._button(parent,Practice.entry(p.host,index,rts),open.bind(p,Practice.READING),"primary",198,48,18)
	b.name="CampaignLesson"
	b.tooltip_text="兵法小课"
	return b

func _game():
	return _preview_game if _preview else _page.sim

func open(page,section:=-1):
	if is_instance_valid(page._modal) and (page._modal.name=="BattleClassroom" or page.sim==null or not page.sim.finished()):return
	_page=page
	_preview=page.sim==null
	_preview_game=null
	if _preview:
		_preview_game=page.lesson_preview() if page.has_method("lesson_preview") else page.prep.preview
	var s=_game()
	if s==null:return
	_study=watch
	if _preview:
		_study=Study.new()
		_study.begin(s)
	var experiment:=_study.experiment
	if experiment.started<0:experiment.prepare(s)
	if section<0:
		section=3 if experiment.started>=0 and not experiment.report_seen else 0
	reader.setup(s)
	var nested:=is_instance_valid(page._modal)
	if nested:
		page._below_lesson=page._modal
		page._modal.hide()
		page._modal=null
	var title:="战场课堂   ·   "+str(s.board.name).left(25)
	var root:VBoxContainer=page.pause_dialog(title) if _study.rts else page._popup(title)
	page._modal.name="BattleClassroom"
	if page.host.has_method("lock_round_header"):page.host.lock_round_header(page._modal)
	if _study.rts and not _preview:
		page._modal.tree_exited.connect(_update_badge,CONNECT_ONE_SHOT)
	if not _study.rts and not _preview and not s.finished():
		page._resume_on_close=page.playing
		page.playing=false
		page.pause_button.text="继续"
		page.sounds.reset()
	var tabs:=page._strip(root) as HBoxContainer
	var titles:=["战略与战术","读懂地形","战后复盘" if s.finished() else "战况分析"]
	if experiment.available() and (not s.finished() or experiment.started>=0):
		titles.append("实验结果" if experiment.stop>=0 else "30 秒实验")
	_tabs={}
	for i in (2 if _preview else titles.size()):
		_tabs[i]=page._button(tabs,titles[i],switch_to.bind(i),"soft",0,49,19)
	if page.tab=="campaign" and _study.challenge.index>=0:
		_tabs[Practice.READING]=page._button(tabs,"兵法小课",switch_to.bind(Practice.READING),"soft",0,49,19)
		var progress:="" if _preview else " %d/2"%_study.challenge.times.size()
		_tabs[Practice.MISSION]=page._button(tabs,"实战任务"+progress,switch_to.bind(Practice.MISSION),"soft",0,49,19)
		_tabs[Practice.MISSION].tooltip_text="实战任务"
	var body:=UI.hbox(22)
	root.add_child(body)
	var left:=UI.vbox(7)
	body.add_child(left)
	map=Board.new()
	left.add_child(map)
	map.setup(s,reader)
	map.inspected.connect(_inspect)
	_caption=page._label(left,"",16,"45698f",true)
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_detail=UI.vbox(9)
	_detail.name="LessonDetails"
	_detail.custom_minimum_size=Vector2(620,414)
	body.add_child(_detail)
	var bottom:=page._strip(root) as HBoxContainer
	var state:="战前观察" if _preview else ("战报" if s.finished() else ("回放" if page.replaying else "推演"))
	page._label(bottom,state+"   ·   "+Study.clock(s.ticks)+"   ·   "+Reader.World.WEATHER[s.weather],18,"45698f",true)
	bottom.add_child(UI.spacer())
	if not nested and not _preview:page._button(bottom,"去地图看这里",_visit,"soft",168,52,18)
	var back:="返回准备" if _preview else ("返回战报" if nested else ("回到回放" if page.replaying else "回到战场"))
	_return=page._button(bottom,back,page._close_popup,"soft",146,52,19)
	_next=page._button(bottom,"",_proceed,"primary",176,52,19)
	switch_to(section)

func _update_badge():
	if is_instance_valid(_page) and _page.sim!=null and is_instance_valid(_page.desk.classroom):
		_page.desk.classroom.text=watch.caption(_page.sim)

func _proceed():
	if _section==Practice.READING:
		switch_to(Practice.MISSION)
	elif _preview:
		_start(_section==Practice.MISSION)
	elif _section==Practice.MISSION:
		_page._close_popup()
		if _page.sim.finished():
			if _page.replaying:return
			# Only this path guarantees identical map, formation and difficulty.
			var prior:=watch.campaign_reading(_page.sim)
			_start(true)
			practice.prior_reading=prior
		else:practice.toggle(_page,false)

func _start(follow:=false):
	var answer:=_study.answer
	var choice:=_study.challenge.answer
	_page._begin(false)
	if _page.sim==null:return
	watch.answer=answer
	watch.challenge.answer=choice
	if follow:practice.toggle(_page,true)

func _visit():
	var cell:=map.focus_cell() if map.lesson>=0 else map.selected
	_page._close_popup()
	_page.locate(cell)

func switch_to(section:int):
	_section=section if _tabs.has(section) else 0
	for i in _tabs:UI.skin(_tabs[i],"primary" if i==_section else "soft",19)
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	map.show_paths=_section==1
	map.lesson=_study.challenge.index if _section in [Practice.READING,Practice.MISSION] else -1
	map.finding=_preview and _section==Practice.MISSION
	map.queue_redraw()
	_caption.text="上方是北   ·   点地图查看任意一格"
	_next.visible=_preview
	_next.text="带着目标开局"
	match _section:
		0:_lesson()
		1:_terrain()
		2:_analysis()
		3:_experiment()
		Practice.READING, Practice.MISSION:_campaign()
	UI.skin(_return,"soft" if _next.visible else "primary",19)

func _campaign():
	var cards:=Cards.new()
	_campaign_cards=cards
	cards.name="CampaignCards"
	cards.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_detail.add_child(cards)
	var q:=_study.challenge
	_caption.text=map.focus_hint()
	if _section==Practice.READING:
		cards.reading(q)
		_next.visible=true
		_next.text="去看实战任务"
	else:
		cards.mission(_page,q,_preview,practice.active(),map)
		if not q.needs.is_empty():
			_next.visible=false
		elif _preview:
			_next.text="开始跟练"
		elif _game().finished():
			_next.visible=not _page.replaying
			_next.text="再练一局"
		else:
			_next.visible=not _page.replaying and (practice.active() or not q.complete() and q.missed.is_empty())
			_next.text="关闭跟练" if practice.active() else "开启跟练"

func _words(parent:Control,words:String,ink:=UI.NAVY,sz:=19,heavy:=false)->Label:
	var l:Label=_page._label(parent,words,sz,ink,heavy)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return l

func _note(title:String,words:String,ink:String,bg:String):
	var panel:=UI.panel(bg,12,15)
	_detail.add_child(panel)
	var v:=UI.vbox(3)
	panel.add_child(v)
	_page._label(v,title,18,ink,true)
	_words(v,words)

func _lesson():
	var card:=_study.card
	_note("战略  ·  "+card.get("topic","先定目标"),card.plan,UI.BLUE,"edf4ff")
	_note("战术  ·  这一步具体怎么做",card.move,TEAL,"e3f8f1")
	_words(_detail,"想一想   "+card.ask,UI.NAVY,20,true)
	var row=_page._strip(_detail)
	for i in 2:
		var style:="soft"
		if _study.answer==i:style="primary" if i==card.correct else "orange"
		_page._button(row,card.options[i],_answer.bind(i),style,0,50,18)
	if _study.answer<0:
		_words(_detail,"先选一个答案，看看理由。答完可以再试。","547192",17)
	else:
		var right:bool=_study.answer==card.correct
		_words(_detail,("想对了！" if right else "再想一想。")+card.why,TEAL if right else OCHRE,18,true)
	_detail.add_child(UI.spacer())
	var goal:="试一试   "+_study.task
	if not _preview:goal+="    %d / %d"%[_study.progress,_study.goal]
	if _study.reached>=0:goal="已完成   "+_study.task
	_words(_detail,goal,TEAL if _study.reached>=0 else UI.BLUE,18,true)

func _answer(choice:int):
	_study.answer=choice
	switch_to(0)

func _inspect(cell:int):
	if map.finding:
		map.guess=cell
		map.queue_redraw()
		_campaign_cards.feedback(map)
		return
	map.selected=cell
	map.queue_redraw()
	if _section!=1:switch_to(1)
	_tile.text=reader.inspect(_game(),cell)
	if is_instance_valid(_check):_check.disabled=cell==reader.end

func _trace(cell:int):
	reader.trace(_game(),cell)
	map.selected=cell
	switch_to(1)

func _compare_here():
	_trace(map.selected)

func _terrain():
	var s=_game()
	_words(_detail,Study.Lessons.terrain(s.board),UI.NAVY,19,true)
	if reader.rts or reader.armor:
		var row=_page._strip(_detail)
		for target in reader.targets:
			_page._button(row,target[0],_trace.bind(target[1]),"primary" if reader.end==target[1] else "soft",0,48,17)
		if reader.rts:
			_check=_page._button(row,"比较到这格",_compare_here,"dark",153,48,17)
			_check.disabled=map.selected==reader.end
	if not reader.routes.is_empty():
		var road:=UI.panel("edf4ff",11,15)
		_detail.add_child(road)
		var lines:=UI.vbox(5)
		road.add_child(lines)
		for i in reader.routes.size():
			var row=_page._strip(lines)
			var mark:=UI.panel("128ca8" if i==0 else "ec711a",0,4)
			mark.custom_minimum_size=Vector2(32,8)
			mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			row.add_child(mark)
			_page._label(row,reader.routes[i].text,19,UI.NAVY,true)
		if reader.rts:_words(lines,"从「起」出发，按当前天气估算。未计等候、交战和加速。","526c8b",16)
	_words(_detail,reader.reasoning(s),UI.NAVY,18)
	_detail.add_child(UI.spacer())
	_tile=_words(_detail,reader.inspect(s,map.selected),TEAL,18,true)
	_tile.name="TileInfo"
	_caption.text="白框是选中格   ·   拖动手指查看地形"

func _analysis():
	var s=_game()
	var row=_page._strip(_detail)
	var names:=_study.labels(s)
	_page._label(row,"● "+names[0],18,"165bd1",true)
	if not names[1].is_empty():_page._label(row,"    ● "+names[1],18,"c64131",true)
	row.add_child(UI.spacer())
	_page._label(row,"最近 10 分钟" if s.ticks>6000 else "开局至今  ·  每 5 秒记一次",16,"547192")
	var graph:=Graph.new()
	_detail.add_child(graph)
	graph.setup(_study,s)
	_words(_detail,_study.trend(s),UI.NAVY,19,true)
	_words(_detail,_study.facts(s),"45698f",18)
	_words(_detail,_study.moment(s),TEAL,18,true)
	var comparison:=_study.compare(s)
	if not comparison.is_empty():_words(_detail,comparison,UI.BLUE,18,true)
	_detail.add_child(UI.spacer())
	_note("根据这局想一想" if s.finished() else "看完数字，下一步呢？",_study.analysis(s),UI.BLUE,"edf4ff")
	if s.finished():_words(_detail,"下局实验   "+_study.card.retry,OCHRE,18,true)
	elif _study.experiment.started<0 and _tabs.has(3):
		_words(_detail,"试试「30 秒实验」，先猜一猜，再回到场上观察。",TEAL,17,true)

func _experiment():
	var s=_game()
	var e:=_study.experiment
	_note("预测  ·  接下来的 30 秒",e.question,UI.BLUE,"edf4ff")
	_note("找线索  ·  先看看地图",e.hint,TEAL,"e3f8f1")
	if e.started<0:
		_words(_detail,"先说说你的理由，再选一个预测。预测不影响得分。")
		var row=_page._strip(_detail)
		_page._button(row,"我猜能做到",_predict.bind(true),"primary",0,52,19)
		_page._button(row,"可能来不及",_predict.bind(false),"soft",0,52,19)
		return
	var text:="你的预测    "+("能做到" if e.answer==1 else "可能来不及")
	text+="     ·     "+Study.clock(e.started)+" — "+Study.clock(s.ticks if e.stop<0 else e.stop)
	_words(_detail,text,UI.NAVY,19,true)
	_words(_detail,e.measure+"    %d / %d"%[e.amount,e.goal],UI.BLUE,20,true)
	if e.stop<0:
		_words(_detail,"还剩 %d 秒。回到场上观察，实验结束时点「看结果」。暂停时实验也会停。"%e.left(s),"45698f")
		return
	e.report_seen=true
	_words(_detail,e.verdict(),TEAL,19,true)
	if not s.finished():
		_detail.add_child(UI.spacer())
		_page._button(_detail,"重新预测 30 秒",_again,"soft",0,48,18)

func _predict(yes:bool):
	_study.experiment.predict(_game(),yes)
	switch_to(3)

func _again():
	_study.experiment.prepare(_game())
	_tabs[3].text="30 秒实验"
	switch_to(3)

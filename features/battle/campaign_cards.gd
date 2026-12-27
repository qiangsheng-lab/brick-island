extends VBoxContainer
## Two pages of one field notebook. Reading and retrying a question are
## independent of the two in-game actions and the profile's earned seals.
const UI = preload("res://shared/ui/ui.gd")
const Practice = preload("res://features/battle/campaign_practice.gd")
const Seal = preload("res://shared/ui/strategy_seal.gd")
const Challenge = Practice.Challenge
const TEAL := "106b58"
const WARM := "99420c"
const MUTED := "476583"
var _q:Challenge
var _feedback:Label

func _words(parent:Control, words:String, size:=18, ink:=UI.NAVY, bold:=false) -> Label:
	var l := UI.label(words, size, ink, bold)
	parent.add_child(l)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l

func _box(color:String) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.pad(UI.box(color,14),12))
	add_child(frame)
	var body := UI.vbox(4)
	frame.add_child(body)
	return body

func _line(body:Control, source:String, title:String, ink:String):
	var row := UI.hbox(12)
	body.add_child(row)
	row.add_child(UI.label(source,17,ink,true))
	row.add_child(UI.label(title,21,UI.NAVY,true))

func reading(q:Challenge):
	_q = q
	add_theme_constant_override("separation",9)
	var lesson := q.card
	var sun := _box("eaf3ff")
	_line(sun, "《孙子兵法·%s篇》" % lesson.chapter, lesson.quote, "2258bf")
	_words(sun,lesson.plain)
	var trick := _box("fff3dd")
	_line(trick, "《三十六计》第 %d 计" % lesson.number, lesson.name, WARM)
	_words(trick,lesson.meaning)
	_words(self,"联系战役   " + lesson.story,18,MUTED)
	_words(self,lesson.ask,20,UI.NAVY,true)
	var row := UI.hbox(10)
	add_child(row)
	for i in 2:
		var button := UI.btn(lesson.options[i],_answer.bind(i),"soft",18)
		button.name = "Choice%d" % i
		button.custom_minimum_size.y = 50
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
	row.name = "Predictions"
	_words(self,"").name = "Reason"
	_answer(q.answer)

func _answer(choice:int):
	_q.answer = choice
	var right:bool = choice == _q.card.answer
	for i in 2:
		var selected := i == choice
		var button:Button = $Predictions.get_child(i)
		UI.skin(button,("primary" if right else "orange") if selected else "soft",18)
	var note:Label = $Reason
	if choice < 0:
		note.text = "选一个办法，说说理由。两本书各有来历，配对是游戏里的联想。"
		note.add_theme_color_override("font_color",MUTED)
	else:
		note.text = ("想对了！" if right else "再想想。") + _q.card.why
		note.add_theme_color_override("font_color",TEAL if right else WARM)

func mission(p, q:Challenge, preview:bool, following:bool, chart):
	add_theme_constant_override("separation",9)
	var finished:bool = not preview and p.sim.finished()
	var book:Dictionary = p.host.progress(Practice.STORE)
	var bar := UI.hbox(10)
	add_child(bar)
	var earned := Practice.Lessons.earned(book,q.index,q.rts)
	if earned and not p.replaying: bar.add_child(Seal.new(q.card.name))
	bar.add_child(UI.label(q.card.name + "   ·   " + q.card.title,22,UI.NAVY,true))
	bar.add_child(UI.spacer())
	var badge := "已集印" if earned else "兵法印"
	if p.replaying: badge = "回放观察"
	var total := Practice.Lessons.count(book,q.rts)
	bar.add_child(UI.label("%s    %s %d/6" % [badge,"即时战略" if q.rts else "原玩法",total],17,TEAL,true))
	if preview:_words(self,"战略   " + q.task.plan,18,MUTED)
	for i in 2: _milestone(q,i,preview,finished)
	if not q.needs.is_empty():
		_words(self,q.needs,19,WARM,true)
	elif q.complete() and not preview:
		_words(self,"做到了   " + q.task.learn,19,TEAL,true)
	elif not q.missed.is_empty() and not preview:
		_words(self,q.missed + q.task.retry,18,WARM,true)
	elif finished:
		_words(self,"下次试试   " + q.task.retry,19,WARM,true)
	else:
		_words(self,"战术   " + q.task.how,19,UI.NAVY,true)
	if preview:
		_feedback=_words(_box("fff3dd"),"",18,WARM,true)
		_feedback.name="MapFeedback"
		feedback(chart)
	if finished:
		var trial:String=p.study.watch.campaign_reading(p.sim)
		var last:String=p.study.practice.prior_reading
		if not trial.is_empty():
			var readings:=UI.vbox(2)
			readings.name="PracticeComparison"
			add_child(readings)
			if not last.is_empty(): _words(readings,"上局    "+last,17,MUTED)
			_words(readings,("回放    " if p.replaying else "本局    ")+trial,17,"245abb",true)
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(space)
	if not q.needs.is_empty():
		_words(self,"可以照常阅读和答题。跟练和战役胜负分开计算。",18,MUTED)
	elif finished or (not preview and (q.complete() or not q.missed.is_empty())):
		_words(self,"回家想一想   " + q.card.reflect,18,MUTED)
	elif p.replaying:
		_words(self,"只观察当时的操作。回放不发印，也不会自动暂停。",18,MUTED)
	else:
		var tip := "跟练会在关键时刻暂停。完成两步就能集印，不影响星星。"
		if following: tip = "跟练中   暂停时也能下令，准备好再点「继续」。"
		_words(self,tip,18,MUTED)

func feedback(chart):
	_feedback.text=("" if chart.found() else "找一找   ") + chart.find_feedback()
	_feedback.add_theme_color_override("font_color",TEAL if chart.found() else WARM)

func _milestone(q:Challenge, i:int, preview:bool, finished:bool):
	var done := not preview and q.times.size() > i
	var body := _box("e1f7ef" if done else "edf4ff")
	var row := UI.hbox(12)
	body.add_child(row)
	var ink := TEAL if done else "2258bf"
	row.add_child(UI.label("完成" if done else "第 %d 步" % (i+1),18,ink,true))
	_words(row,q.task.steps[i],19,UI.NAVY,true)
	if done:
		var moment := "首次达成  %.1f 秒" % (q.times[i] * 0.1)
		_words(body,moment + "    ·    " + q.evidence[i],17,TEAL)
	elif not preview and not finished and i == q.times.size() and q.missed.is_empty() and q.needs.is_empty():
		_words(body,"看这里   " + q.hint,17,MUTED)

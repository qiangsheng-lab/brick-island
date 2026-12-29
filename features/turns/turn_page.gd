extends Control
## The same turn desk serves existing custom, campaign and armour routes.
## Only the live branch below writes a draft, a replay or an award.
const Orders=preload("res://core/turns/orders.gd")
const Records=preload("res://core/turns/records.gd")
const Match=Orders.Match
const Squad=Orders.Squad
const Field=Orders.Field
const Board=preload("res://features/turns/board.gd")
const Desk=preload("res://features/turns/desk.gd")
const Pages=preload("res://features/turns/pages.gd")
const UI=preload("res://shared/ui/ui.gd")
enum Phase { READY, PLAN, MOVING, REVIEW }
var host
var tab:String
var options:Dictionary
var field:Dictionary
var book:Dictionary
var saved:Dictionary
var last:Dictionary
var board:=Board.new()
var desk:=Desk.new()
var pages:=Pages.new()
var sim:Match
var orders:Orders
var view:Dictionary
var phase:=Phase.READY
var replay:=false
var reward:=false
var counter:Label
var clock:=0.
var error:=""

func setup(controller,section:String,state:Dictionary={},continue_turn:=false):
	host=controller
	tab=section
	book=host.progress("turns")
	var fallback:=Records.choice(host.data.world,"mode",Field.Modes.TITLES.size())
	options=Records.options(book,tab,state,fallback)
	desk.setup(self)
	pages.p=self
	board.picked.connect(_pick)
	board.assigned.connect(_assign)
	prepare(continue_turn)

func nav_state()->Dictionary:
	return options.duplicate()

func round_active()->bool:
	return phase!=Phase.READY

func turn_header(row:HBoxContainer):
	row.add_child(UI.spacer())
	counter=UI.label("",23,UI.BLUE,true)
	row.add_child(counter)
	row.add_child(UI.spacer())
	var study_button:=UI.action("star",pages.mission,"兵法任务" if tab=="campaign" else "本局任务","soft")
	study_button.custom_minimum_size=Vector2(150,55)
	study_button.size_flags_vertical=SIZE_SHRINK_CENTER
	row.add_child(study_button)
	var help:=UI.action("help",pages.help,"玩法","soft")
	help.custom_minimum_size=Vector2(109,55)
	help.size_flags_vertical=SIZE_SHRINK_CENTER
	row.add_child(help)
	var end:=Control.new()
	end.custom_minimum_size.x=11
	row.add_child(end)

func _write():
	host.save_progress("turns",book)

func _prefs():
	var entry:=Records.section(book,tab)
	entry.options=options.duplicate()
	entry.enabled=true
	book[tab]=entry
	_write()

func change(key:String,value:int):
	host.close_dialog()
	options[key]=value
	_prefs()
	if key in [Records.KEYS[tab],"field_size"]:prepare()
	else:_ready_match()

func prepare(continue_turn:=false):
	host.close_dialog()
	var entry:=Records.section(book,tab)
	saved=Records.restore(entry.get("resume"),tab,false)
	if continue_turn:
		if not saved.is_empty():
			resume()
			return
		host.toast("三路练习记录无法读取。可以开新局，战术沙盘不受影响。")
	last=Records.restore(entry.get("last"),tab,true)
	var index:int=options[Records.KEYS[tab]]
	var source:=Field.source(tab,index,options.field_size,host.data.world)
	field=Field.read(tab,index,source)
	error=field.get("error","")
	_ready_match()

func _ready_match():
	phase=Phase.READY
	replay=false
	reward=false
	if error.is_empty():
		sim=Match.new(field,options.captain,options.kit,options.level)
		orders=Orders.new(sim,sim.start_plan(options.pattern))
		view=orders.view
	else:
		sim=null
		orders=null
		view={}
	_render(true)

func _render(instant:=false):
	var visible_turn:=not view.is_empty()
	board.visible=visible_turn
	if visible_turn:
		board.animate(clock if phase==Phase.MOVING else -1.)
		board.show_turn(sim.field,view,orders.selected if phase==Phase.PLAN else -1,phase==Phase.REVIEW,instant)
	host.refresh_header()
	if round_active() and is_instance_valid(counter):
		var mode:="回合布阵"
		if replay:mode="换个打法" if phase==Phase.PLAN else "回放"
		counter.text=("%s    ·    %s    ·    第 %d / %d 回合"%[
			mode,Match.LEVELS[sim.level],view.no,Field.turns(sim.field)])
	desk.draw()

func start():
	if phase!=Phase.READY or not error.is_empty():return
	if not saved.is_empty():
		var box=host.popup("重新开局？")
		box.add_child(UI.label("将替换「%s」的回合进度。上局回放和星星会保留。"%saved.game.field.name,18))
		box.add_child(UI.btn("保留进度",host.close_dialog,"primary"))
		box.add_child(UI.btn("确认重新开始",_launch,"soft"))
	else:_launch()

func _launch():
	host.close_dialog()
	_prefs()
	phase=Phase.PLAN
	_cache()
	_render()

func resume():
	if phase!=Phase.READY or saved.is_empty():return
	sim=saved.game
	orders=Orders.new(sim,saved.draft)
	view=orders.view
	phase=Phase.PLAN
	_focus_options()
	_render(true)

func _focus_options():
	options[Records.KEYS[tab]]=sim.field.index
	if tab!="battle":options.field_size=sim.field.n
	options.kit=sim.kit if Records.unlocked(book,sim.kit) else 0
	options.captain=sim.captain
	options.level=sim.level
	_prefs()

func _cache():
	if phase!=Phase.PLAN or replay:return
	book[tab].resume=Records.pack(sim,orders.draft)
	_write()

func _pick(side:int,id:int):
	if phase==Phase.MOVING:return
	if side==0 and phase==Phase.PLAN:
		orders.selected=id
		_render()
	else:pages.unit(side,id)

func _assign(lane:int):
	if phase==Phase.MOVING:return
	if phase==Phase.PLAN and lane!=orders.lane():command("place",lane)
	else:pages.explain(lane)

func command(kind:String,value:=0,target:=0):
	if phase!=Phase.PLAN:return
	host.close_dialog()
	var changed:=false
	orders.notice=""
	match kind:
		"place":changed=orders.place(value)
		"action":changed=orders.order(value)
		"form":changed=orders.form(value)
		"skill":changed=orders.use(value,target)
		"undo":changed=orders.reverse()
	if changed:
		view=orders.view
		_cache()
		_render()
	if not orders.notice.is_empty():host.toast(orders.notice)

func confirm():
	if phase!=Phase.PLAN or replay or not sim.advance(orders.draft):return
	view=sim.history.back()
	if sim.finished():
		reward=Records.settle(book,sim)
		if sim.result().won:host.earn(tab)
	else:book[tab].resume=Records.pack(sim,sim.start_plan())
	_write()
	_play()

func _play():
	clock=0
	phase=Phase.MOVING
	_render()

func _process(dt:float):
	if phase!=Phase.MOVING or is_instance_valid(host.dialog):return
	var was:=clock
	clock=minf(1.,clock+dt/1.40)
	if was<.19 and clock>=.19:host.click(.72)
	if was<.56 and clock>=.56:host.click(.49)
	board.animate(clock)
	if clock>=1.:skip()

func skip():
	if phase!=Phase.MOVING:return
	phase=Phase.REVIEW
	_render()
	if view.lesson and not replay:host.click(1.32)

func final_turn()->bool:
	return phase==Phase.REVIEW and sim.finished() and view.no==sim.history.size()

func advance():
	if phase!=Phase.REVIEW or final_turn():return
	if replay:
		play_record(view.no)
		return
	phase=Phase.PLAN
	orders=Orders.new(sim,sim.start_plan())
	view=orders.view
	_render()

func play_record(index:=0):
	if phase==Phase.READY:
		if last.is_empty():return
		sim=last.game
		replay=true
	if not replay or phase==Phase.PLAN or index<0 or index>=sim.history.size():return
	view=sim.history[index]
	_play()

func experiment():
	if not replay or phase!=Phase.REVIEW:return
	var original:=view
	var practice:=Records.before_turn(sim,view.no)
	if practice==null:return
	sim=practice
	orders=Orders.new(sim,original.plans[0])
	view=orders.view
	phase=Phase.PLAN
	_render(true)

func return_to_record():
	if not replay or phase!=Phase.PLAN:return
	host.close_dialog()
	sim=last.game
	view=sim.history[view.no-1]
	orders=null
	phase=Phase.REVIEW
	_render(true)

func next_stage():
	if not final_turn() or replay or not sim.result().won or tab=="battle":return
	var id:int=sim.field.index
	if id+1>=Field.names(tab).size():return
	change(Records.KEYS[tab],id+1)

func retry():
	if not final_turn() or replay:return
	var first:Dictionary=sim.history[0].plans[0]
	sim=Match.new(sim.field,sim.captain,sim.kit,sim.level)
	orders=Orders.new(sim,first)
	view=orders.view
	reward=false
	phase=Phase.PLAN
	_cache()
	_render(true)

func cancel_tool()->bool:
	if phase==Phase.READY:return false
	if phase==Phase.MOVING:skip()
	elif replay and phase==Phase.PLAN:return_to_record()
	elif replay or final_turn():prepare()
	else:
		var col=host.popup("先回战前准备？")
		col.add_child(UI.label("保留已结算的回合和本轮安排，下次可以继续。",19))
		var row:=UI.hbox(12)
		col.add_child(row)
		for b in [UI.btn("暂存并返回",prepare,"soft"),UI.btn("继续布阵",host.close_dialog,"primary")]:
			b.custom_minimum_size.y=56
			b.size_flags_horizontal=SIZE_EXPAND_FILL
			row.add_child(b)
	return true

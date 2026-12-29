extends Control
## The map and the compact drill share the existing Turns entry. Changing
## presentation carries only field and size. Each has an independent log.
const Journal=preload("res://core/turns/operations/journal.gd")
const Orders=preload("res://core/turns/operations/orders.gd")
const Chart=preload("res://features/turns/operations/map.gd")
const Desk=preload("res://features/turns/operations/desk.gd")
const Pages=preload("res://features/turns/operations/pages.gd")
const W=preload("res://features/turns/widgets.gd")
const UI=W.UI
const Game=Journal.Game
const Goals=Game.Goals
const Arena=Game.Arena
const Field=Arena.Field
const Records=Journal.Records
enum Phase { READY, PLAN, MOVING, REVIEW }
var host
var tab:String
var book:Dictionary
var options:Dictionary
var area:Arena
var sim:Game
var orders:Orders
var sound:=preload("res://shared/audio/turn_audio.gd").new()
var map:=Chart.new()
var desk:=Desk.new()
var pages:=Pages.new()
var phase:=Phase.READY
var report:Dictionary
var log_game:Game
var replay:=false
var trial:=false
var testing_live:=false
var reward:=false
var elapsed:=0.
var paused:=false
var speed:=1.
var counter:Label

func setup(controller,section:String,state:Dictionary={},continue_turn:=false):
	host=controller
	tab=section
	book=host.progress("turns")
	options=Journal.options(book,tab,state,Records.choice(host.data.world,"mode",Field.Modes.TITLES.size()))
	add_child(sound)
	pages.setup(self)
	desk.setup(self)
	map.unit.connect(pick)
	map.cell.connect(mark)
	map.inspect.connect(pages.ground)
	if continue_turn:
		resume()
		if round_active():return
	prepare()

func nav_state()->Dictionary:
	return options.duplicate()

func release_input():
	map.pointer.reset()

func round_active()->bool:
	return phase!=Phase.READY

func turn_header(row:HBoxContainer):
	row.add_child(UI.spacer())
	counter=W.text(row,"",23,W.BLUE,true)
	row.add_child(UI.spacer())
	for choice in [[mission_name(),pages.mission,"star",151],["玩法",pages.help,"help",105]]:
		var b:=UI.action(choice[2],choice[1],choice[0],"soft")
		b.custom_minimum_size=Vector2(choice[3],53)
		b.size_flags_vertical=SIZE_SHRINK_CENTER
		row.add_child(b)
	var end:=Control.new()
	end.custom_minimum_size.x=10
	row.add_child(end)

func mission_name()->String:
	return "兵法任务" if tab=="campaign" else "本局任务"

func _save():
	host.save_progress("turns",book)

func _prefs():
	var entry:=Records.section(book,tab)
	entry.map_options=options.duplicate()
	entry.enabled=true
	entry.drill=false
	book[tab]=entry
	_save()

func change(key:String,value:int):
	if phase!=Phase.READY:return
	host.close_dialog()
	options[key]=value
	_prefs()
	if key in [Records.KEYS[tab],"field_size"]:prepare()
	else:_preview()

func prepare():
	desk.expanded=false
	host.close_dialog()
	sound.reset()
	phase=Phase.READY
	paused=false
	replay=false
	reward=false
	trial=false
	report={}
	log_game=null
	var index:int=options[Records.KEYS[tab]]
	var board:=Field.source(tab,index,options.field_size,host.data.world)
	if tab=="battle":board=Journal.terrain(board)
	area=Arena.new(tab,index,board)
	map.lens.home()
	_preview()

func _preview():
	sim=null
	orders=null
	if area.err.is_empty():
		sim=Game.new(area,options.captain,options.kit,options.level,options.pattern)
		orders=Orders.new(sim,sim.start_plan())
	_render()

func shown()->Dictionary:
	if phase==Phase.REVIEW:return report.after
	if phase==Phase.MOVING:return report.before
	return sim.state

func _render():
	map.visible=sim!=null
	host.refresh_header()
	if sim:
		var weather:int=report.weather if phase in [Phase.MOVING,Phase.REVIEW] else sim.weather()
		map.forecast(sim,phase in [Phase.PLAN,Phase.READY])
		map.display(area,shown(),weather,orders if phase==Phase.PLAN else null,report,elapsed if phase==Phase.MOVING else -1.)
		if round_active() and is_instance_valid(counter):
			var title:="战术沙盘"
			if replay:title="换个打法" if trial else "战局回放"
			var n:int=sim.number() if phase==Phase.PLAN else report.no
			counter.text="%s     %s     第 %d / %d 回合"%[area.name,title,n,area.ceiling]
	desk.draw()

func entry()->Dictionary:
	return Records.section(book,tab)

func start():
	if phase!=Phase.READY or not sim:return
	if entry().get("map_resume") is Dictionary:
		var col:VBoxContainer=host.popup("重新开始这张地图？")
		W.wrap(col,"会替换沙盘中尚未完成的对局。上局回放、星星和三路练习都会保留。")
		W.button(col,"保留进度",host.close_dialog,"primary")
		W.button(col,"确认重新开始",_launch,"soft")
		return
	_launch()

func _launch():
	host.close_dialog()
	_prefs()
	phase=Phase.PLAN
	_cache()
	_render()
	map.opening()

func resume():
	if phase!=Phase.READY:return
	var saved:=Journal.restore(entry().get("map_resume"),tab,false)
	if saved.is_empty():
		host.toast("原沙盘记录无法读取。可以开新局，三路练习不受影响。")
		return
	sim=saved.game
	area=sim.area
	orders=Orders.new(sim,saved.draft)
	options[Records.KEYS[tab]]=area.index
	if tab!="battle":options.field_size=area.n
	options.captain=sim.captains[0]
	options.kit=sim.kit if Records.unlocked(book,sim.kit) else 0
	options.level=sim.level
	options.pattern=sim.shape
	_prefs()
	phase=Phase.PLAN
	_render()

func _cache():
	if phase!=Phase.PLAN or replay:return
	book[tab].map_resume=Journal.pack(sim,orders.draft)
	_save()

func select_from_bar(id:int):
	if phase==Phase.PLAN and map.lens.close>1.06 and id in map.lens.active:
		map.pan_to(Vector2(area.grid.xy(sim.state.cells[id])))
	pick(id)

func pick(id:int):
	if phase==Phase.MOVING:return
	if phase==Phase.PLAN and id<5:
		orders.select(id)
		_render()
	else:pages.vehicle(id)

func mark(cell:int):
	if cell<0 or phase==Phase.MOVING:return
	if phase!=Phase.PLAN:
		pages.ground(cell)
		return
	command("tap",cell)

func command(kind:String,value:=0):
	if phase!=Phase.PLAN:return
	host.close_dialog()
	var changed:=orders.tap(value) if kind=="tap" else orders.issue(kind,value)
	if changed:_cache()
	_render()
	if not orders.notice.is_empty():host.toast(orders.notice)

func layer(mode:int):
	if phase!=Phase.PLAN:return
	map.highlight=0 if map.highlight==mode else mode
	map.apply_layer()
	desk.draw()

func confirm():
	if phase!=Phase.PLAN or replay or not orders.tool.is_empty():return
	if not sim.advance(orders.draft):
		host.toast("指令有冲突，请检查目标。")
		return
	report=sim.history.back()
	if sim.finished():
		reward=Journal.settle(book,sim)
		if sim.result().won:host.earn(tab)
	else:book[tab].map_resume=Journal.pack(sim,sim.start_plan())
	_save()
	_play()

func _play():
	phase=Phase.MOVING
	elapsed=0.
	paused=false
	_render()

func _process(dt:float):
	if phase!=Phase.MOVING or paused:return
	if is_instance_valid(host.dialog):
		sound.reset()
		return
	var was:=elapsed
	elapsed=minf(1.,elapsed+dt*speed/3.35)
	if host.sound_enabled():sound.sync(area,report,was,elapsed,speed)
	else:sound.reset()
	map.progress(elapsed)
	desk.update_clock()
	if elapsed>=1.:skip()

func pause():
	paused=not paused
	if paused:sound.reset()
	desk.draw()

func change_speed():
	speed=2. if speed==1. else (.5 if speed==2. else 1.)
	desk.draw()

func skip():
	if phase!=Phase.MOVING:return
	sound.reset()
	phase=Phase.REVIEW
	paused=false
	_render()

func final_turn()->bool:
	return phase==Phase.REVIEW and sim.finished() and report.no==sim.history.size()

func advance():
	if phase!=Phase.REVIEW or final_turn():return
	if replay:
		play_record(report.no)
		return
	report={}
	phase=Phase.PLAN
	orders=Orders.new(sim,sim.start_plan())
	_render()

func play_record(index:=0):
	host.close_dialog()
	if phase==Phase.READY:
		var saved:=Journal.restore(entry().get("map_last"),tab,true)
		if saved.is_empty():
			host.toast("没有可用的战局回放。")
			return
		log_game=saved.game
		sim=log_game
		area=sim.area
		replay=true
	if not replay or trial or index<0 or index>=sim.history.size():return
	report=sim.history[index]
	_play()

func rewatch():
	if phase==Phase.REVIEW:_play()

func try_record(index:int):
	if phase!=Phase.REVIEW or not replay or trial or index<0 or index>=sim.history.size():return
	host.close_dialog()
	report=sim.history[index]
	experiment()

func experiment():
	if phase!=Phase.REVIEW:return
	testing_live=not replay
	if testing_live:
		log_game=sim
		replay=true
	sim=Journal.before(log_game,report.no-1)
	area=sim.area
	orders=Orders.new(sim,report.plans[0])
	trial=true
	phase=Phase.PLAN
	report={}
	_render()

func compare():
	if not replay or not trial or phase!=Phase.PLAN:return
	# Rebuild for every comparison. Repeated attempts must never advance
	# either the original match or the experimentally edited draft.
	var index:=sim.number()-1
	var attempt:=Journal.before(log_game,index)
	if attempt.advance(orders.draft):pages.compare(log_game.history[index],attempt.history.back())

func project():
	if not replay or not trial or testing_live or phase!=Phase.PLAN or not orders.tool.is_empty():return
	var index:=sim.number()-1
	var cases:=Journal.project(log_game,index,orders.draft)
	if cases.is_empty():
		host.toast("请先检查这一轮的指令。")
		return
	Pages.Outlook.show_pair(self,cases,index)

func return_to_record():
	if not trial:return
	host.close_dialog()
	report=log_game.history[sim.number()-1]
	trial=false
	sim=log_game
	if testing_live:
		replay=false
		testing_live=false
		log_game=null
	area=sim.area
	orders=null
	phase=Phase.REVIEW
	_render()

func retry():
	if not final_turn() or replay:return
	sim=Game.new(area,sim.captains[0],sim.kit,sim.level,sim.shape)
	orders=Orders.new(sim,sim.start_plan())
	reward=false
	report={}
	phase=Phase.PLAN
	_cache()
	_render()

func next_stage():
	if not final_turn() or replay or not sim.result().won or tab=="battle":return
	if area.index+1>=Field.names(tab).size():return
	options[Records.KEYS[tab]]=area.index+1
	_prefs()
	prepare()

func cancel_tool()->bool:
	if desk.expanded:
		desk.toggle()
		return true
	if phase==Phase.READY:return false
	if phase==Phase.MOVING:skip()
	elif phase==Phase.PLAN and not orders.tool.is_empty():command("clear")
	elif trial:return_to_record()
	elif replay or final_turn():prepare()
	else:
		var col:VBoxContainer=host.popup("返回战前准备？")
		W.wrap(col,"已走过的路线和本轮的安排都会保留，下一次可以接着玩。")
		var row:=W.row(col)
		W.button(row,"暂存并返回",prepare,"soft",56)
		W.button(row,"继续指挥",host.close_dialog,"primary",56)
	return true

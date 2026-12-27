extends "res://features/battle/battle_page.gd"
## One controller for custom matches, campaigns and armored engagements.
## It owns no profile data. Preparation, gestures and replay controls are
## discarded at navigation boundaries, as on the original deployment pages.
const Game=preload("res://core/strategy/strategy_sim.gd")
const Records=preload("res://core/strategy/records.gd")
const Prep=preload("res://features/strategy/preparation.gd")
const Pointer=preload("res://features/strategy/command_input.gd")
const Commander=preload("res://features/strategy/commander.gd")
const Desk=preload("res://features/strategy/command_desk.gd")
const Guide=preload("res://features/strategy/guide.gd")
const Markers=preload("res://features/strategy/markers.gd")
var prep:=Prep.new()
var pointer:=Pointer.new()
var orders:=Commander.new()
var desk:=Desk.new()
var guide:=Guide.new()
var marks:Markers

func setup(controller,section:String,state:Dictionary={}):
	host=controller
	tab=section
	if tab=="campaign":
		stage.history_props=Stage.CampaignProps.new()
		stage.add_child(stage.history_props)
	prep.setup(self,state)
	desk.p=self
	guide.p=self
	orders.p=self
	pointer.tapped.connect(orders.tap)
	pointer.pressed_long.connect(orders.hold)
	pointer.boxed.connect(orders.box)
	pointer.panned.connect(_move_drag)
	pointer.pinched.connect(_pinch)
	_setup_stage()

func nav_state()->Dictionary:
	return prep.nav_state()

func _art()->Dictionary:
	return {}

func _resize():
	canvas.offset_left=0 if sim!=null else 410
	_viewport_changed.call_deferred()

func _draw_hud():
	for child in hud.get_children():
		hud.remove_child(child)
		child.queue_free()
	marks=Markers.new()
	hud.add_child(marks)
	marks.setup(self)
	if sim==null:prep.draw()
	else:_sim_hud()

func camera_tools():
	var panel:=_make_panel(hud,-78,108,-14,280,6)
	var col:=UI.vbox(6)
	panel.add_child(col)
	for row in [["plus",_zoom.bind(1.28),"放大"],["minus",_zoom.bind(.78),"缩小"],["reset",_recenter,"全图"]]:
		_act(col,row[0],row[1],"","soft",52).tooltip_text=row[2]

func combat_header(row:HBoxContainer):
	desk.header(row)
	_update_score()

func _sim_hud():
	desk.draw()
	camera_tools()
	_update_score()

func _update_score():
	if sim==null:return
	orders.prune()
	desk.update()
	guide.update()
	if is_instance_valid(marks):marks.queue_redraw()

func _begin(replay:bool):
	if replay and prep.last.is_empty():return
	if not replay and not prep.error.is_empty():return
	_resume_on_close=false
	_close_popup()
	guide.reset()
	orders.reset()
	pointer.reset()
	var match_sim:=Game.new()
	match_sim.start(prep.last if replay else Game.snapshot(board,prep.level,prep.personal),replay)
	_run_sim(match_sim,replay)
	stage.yaw=.10
	stage.pitch=1.0
	if replay:_recenter()
	else:
		orders.home()
		guide.begin()
	_update_score()

func _recenter():
	focus_i=-1
	stage.recenter()
	stage.yaw=.10
	stage.pitch=1.0
	# Keep the whole board between the orders tray and objective strip.
	stage.zoom=.9 if sim!=null else 1.02
	if sim!=null:stage.focus.z+=stage.n*.055
	stage.update_camera()
	_update_score()

func _round_result():
	if not replaying and sim.ticks>0:
		Records.save(host,tab,sim)
		prep.last=sim.snap.duplicate(true)
		prep.last.end_tick=sim.ticks
		if sim.front.assessment(sim).won:host.earn(tab)
	guide.report()

func _request_stop():
	if sim.finished() or replaying and not playing:
		_stop()
		return
	var col:=pause_dialog("退出回放？" if replaying else "结束本局？")
	_label(col,"不会保存回放的播放位置。" if replaying else "保留本局回放与战报。结束后不能继续下令。",18)
	var actions:=_strip(col)
	_button(actions,"退出回放" if replaying else "结束并看战报",_finish_round,"dark",170,54)
	_button(actions,"继续观察" if replaying else "继续指挥",_close_popup,"primary",170,54)

func _finish_round():
	_resume_on_close=false
	_close_popup()
	if replaying:
		_stop()
		return
	sim.end_practice()
	playing=false
	_update_score()
	_round_result()

func _stop():
	orders.reset()
	pointer.reset()
	guide.reset()
	super._stop()

func pause_dialog(title:String)->VBoxContainer:
	var col:=_popup(title)
	if sim!=null and not sim.finished():
		_resume_on_close=playing
		playing=false
		pause_button.text="继续"
		sounds.reset()
	pointer.reset()
	return col

func _toggle_pause():
	if sim.finished():guide.report()
	else:super._toggle_pause()
	_update_score()

func cancel_tool()->bool:
	if is_instance_valid(_modal):return super.cancel_tool()
	if orders.cancel():return true
	return super.cancel_tool()

func _interact(e:InputEvent):
	if is_instance_valid(_modal) or is_instance_valid(host.get("dialog")):return
	if e is InputEventMouseMotion:orders.hover(e.position)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
		orders.cancel()
		return
	pointer.handle(e)

func _pinch(at:Vector2,offset:Vector2,ratio:float,angle:float):
	if not _prior_camera.is_empty():_leave_closeup(false)
	focus_i=-1
	var pivot:Vector3=stage.on_plane(at)
	stage.yaw=wrapf(stage.yaw-angle,-PI,PI)
	_zoom(ratio)
	stage.focus+=pivot-stage.on_plane(at+offset)
	stage.focus.x=clampf(stage.focus.x,0,stage.n-1)
	stage.focus.z=clampf(stage.focus.z,0,stage.n-1)
	stage.update_camera()

func _process(dt:float):
	if not is_inside_tree() or host==null:return
	if not is_instance_valid(_modal) and not is_instance_valid(host.get("dialog")):
		pointer.step(dt)
		if sim!=null:desk.step(dt)
	super._process(dt)

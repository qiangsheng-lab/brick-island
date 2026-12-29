@abstract
extends Control
## Common battlefield viewport, camera, audio and playback controls.
const Modes = preload("res://core/simulation/game_modes.gd")
const Clock = preload("res://core/simulation/battle_clock.gd")
const UI = preload("res://shared/ui/ui.gd")
const IntegrityHud=preload("res://shared/ui/integrity_hud.gd")
const Sim = preload("res://core/simulation/world_sim.gd")
const Stage = preload("res://shared/rendering/world/world_stage.gd")
const Minimap = preload("res://features/battle/field_minimap.gd")
const RoundInfo = preload("res://features/battle/round_info.gd")

var host
var tab := ""
var board:Dictionary
var stage = Stage.new()
var view := SubViewport.new()
var canvas := SubViewportContainer.new()
var hud := Control.new()
var sounds:=preload("res://shared/audio/world_audio.gd").new()
var painting := false
var panning := false
var dragged := false
var start_pos := Vector2.ZERO
var sim

var _clock:=Clock.new()
var playing:bool:
	get: return _clock.playing
	set(value): _clock.playing=value
var replaying:bool:
	get: return _clock.replaying
	set(value): _clock.replaying=value
var speed:float:
	get: return _clock.speed
	set(value): _clock.speed=value

var closeup_button:Button
var _prior_camera:Dictionary={}
var focus_i := -1:
	set(value):
		if value!=focus_i and not _prior_camera.is_empty():_leave_closeup()
		focus_i=value
		if sim!=null and stage.is_inside_tree(): stage.show_guidance(sim,value)
var integrity_hud:IntegrityHud
var pause_button:Button
var step_button:Button
var speed_button:Button
var blue_label:Label
var red_label:Label
var time_label:Label
var hint_label:Label
var unit_label:Label
var _modal:Control
var _below_lesson:Control
# Resolve this optional panel at page creation, outside the static render
# dependency graph. Classic pages share the same observer as strategy play.
var study=load("res://features/battle/classroom.gd").new()
var _resume_on_close:=false
var _touches := {}
var _multi := false

@abstract func _art()->Dictionary
@abstract func _draw_hud()
@abstract func _begin(replay:bool)
@abstract func _round_result()
@abstract func _sim_hud()
@abstract func _update_score()

func _setup_stage():
	add_child(sounds)
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.stretch=true
	canvas.add_child(view)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	view.msaa_3d=Viewport.MSAA_2X
	view.add_child(stage)
	stage.frame_requested.connect(_request_frame)
	canvas.visibility_changed.connect(_request_frame)
	stage.init(host)
	canvas.gui_input.connect(_interact)
	canvas.resized.connect(_viewport_changed)
	if not board.is_empty():
		stage.load_world(board)
		stage.deploy(_art())
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(_resize)
	_resize()
	_draw_hud()
	_viewport_changed.call_deferred()

# Keep 2D controls responsive while the 3D surface is at rest. Moving pawns
# request frames from between(), even when no simulation tick was due.
# Only precipitation runs on a separate GPU clock.
func _request_frame():
	var mode:=SubViewport.UPDATE_DISABLED
	if canvas.is_visible_in_tree():
		mode=SubViewport.UPDATE_ALWAYS if stage.animated_weather() else SubViewport.UPDATE_ONCE
	# Godot consumes ONCE in the rendering server. The node can still report
	# ONCE, so writing it again is necessary even if the property is unchanged.
	view.render_target_update_mode=mode

func _viewport_changed():
	if is_instance_valid(stage) and stage.is_inside_tree() and stage.n>0:
		stage.update_camera()

func _resize():
	canvas.offset_left=0 if sim!=null else 269
	_viewport_changed.call_deferred()

func _make_panel(parent:Control,x:float,y:float,right:float,bottom:float,pad:int=12) -> PanelContainer:
	var p := UI.panel("ffffff",pad,18)
	parent.add_child(p)
	p.anchor_left=1.0 if x<0 else 0.0
	p.anchor_top=1.0 if y<0 else 0.0
	p.anchor_right=1.0 if right<=0 else 0.0
	p.anchor_bottom=1.0 if bottom<=0 else 0.0
	p.offset_left=x
	p.offset_top=y
	p.offset_right=right
	p.offset_bottom=bottom
	return p

func _label(parent:Control,text:String,sz:int=18,ink:String="213453",heavy:bool=false) -> Label:
	var l := UI.label(text,sz,ink)
	if heavy: l.add_theme_font_override("font",UI.BOLD)
	parent.add_child(l)
	return l

func _button(parent:Control,text:String,cb:Callable,style:String="soft",width:int=0,height:int=45,sz:int=18) -> Button:
	var b := UI.btn(text,cb,style,sz)
	b.custom_minimum_size=Vector2(width,maxi(48,height))
	if width==0: b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

func _act(parent:Control,icon:String,cb:Callable,text:String="",style:String="flat",dim:int=47) -> Button:
	var b := UI.action(icon,cb,text,style,23,18)
	b.custom_minimum_size=Vector2.ONE*maxi(48,dim)
	parent.add_child(b)
	return b

func _strip(parent:Control) -> HBoxContainer:
	var bar := UI.hbox(7)
	parent.add_child(bar)
	return bar

func _expand(parent:Control):
	var space := UI.spacer()
	space.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(space)

func _grid(parent:Control,n:int) -> GridContainer:
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation",5)
	g.add_theme_constant_override("v_separation",5)
	g.columns=n
	parent.add_child(g)
	return g

func _popup(title:String,opaque:bool=false) -> VBoxContainer:
	_close_popup()
	var shade:=ColorRect.new()
	shade.color=Color("e2eff9") if opaque else Color("12335f70")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal=shade
	var center:=CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=UI.panel("ffffff",24,23)
	center.add_child(panel)
	panel.custom_minimum_size.x=473
	var col:=UI.vbox(14)
	panel.add_child(col)
	var bar:=_strip(col)
	_label(bar,title,25,"213453",true)
	bar.add_child(UI.spacer())
	if not opaque: _act(bar,"close",_close_popup)
	return col

func _close_popup():
	if is_instance_valid(_modal):
		remove_child(_modal)
		_modal.queue_free()
		_modal=null
		if is_instance_valid(_below_lesson):
			_modal=_below_lesson
			_below_lesson=null
			_modal.show()
			return
	if _resume_on_close:
		_resume_on_close=false
		if sim!=null and not sim.finished():
			playing=true
			pause_button.text="暂停"

func _zoom(factor:float):
	stage.zoom=clampf(stage.zoom*factor,0.72,minf(stage.n/3.3,28.0))
	stage.update_camera()

func _recenter():
	focus_i=-1
	stage.recenter()
	if sim!=null:_update_score()

func _minimap():
	if stage.n<Sim.DEFAULT_FIELD or tab=="map":return
	var bottom:=102 if sim!=null or tab=="battle" else 18
	var panel:=_make_panel(hud,-180,-bottom-190,-16,-bottom,8)
	var col:=UI.vbox(4)
	panel.add_child(col)
	var title:=_strip(col)
	_label(title,"点图定位",16,UI.NAVY,true)
	title.add_child(UI.spacer())
	_label(title,"%d×%d"%[stage.n,stage.n],15,"527092")
	var map:=Minimap.new()
	col.add_child(map)
	map.setup(self)

func locate(cell:int):
	if is_instance_valid(_modal) or cell<0 or cell>=stage.board.tiles.size():return
	if focus_i>=0:
		focus_i=-1
		_update_score()
	stage.focus=stage.cell(cell)
	stage.zoom=maxf(stage.zoom,stage.n/24.0)
	stage.update_camera()

func _move_drag(from:Vector2,to:Vector2):
	# Keep the zoom and orientation chosen by the player when panning out.
	if not _prior_camera.is_empty():_leave_closeup(false)
	if focus_i>=0:
		focus_i=-1
		_update_score()
	stage.focus+=stage.on_plane(from)-stage.on_plane(to)
	stage.focus.x=clampf(stage.focus.x,0,stage.n-1)
	stage.focus.z=clampf(stage.focus.z,0,stage.n-1)
	stage.update_camera()

# A page may handle gestures on the idle board. During a round all
# gestures use the common follow, pan and zoom controls.
func _start_stroke():
	pass

func _finish_stroke():
	pass

func _tap_board(_index:int):
	pass

func _hover_board(_index:int):
	pass

func _brush_drag(_index:int)->bool:
	return false

func release_input():
	if painting:_finish_stroke()
	painting=false
	dragged=false
	_multi=false
	_touches.clear()

func _interact(e:InputEvent):
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.canceled:
		release_input()
		return
	if is_instance_valid(_modal): return
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index]=e.position
			if _touches.size()>=2:
				_multi=true
				_finish_stroke()
				painting=false
		if not _multi:
			var touch := InputEventMouseButton.new()
			touch.position=e.position
			touch.device=0
			touch.button_index=MOUSE_BUTTON_LEFT
			touch.pressed=e.pressed
			_interact(touch)
		if not e.pressed:
			_touches.erase(e.index)
			if _touches.is_empty():
				_multi=false
				painting=false
		return
	if e is InputEventScreenDrag and _touches.has(e.index):
		if _touches.size()==2:
			var values:Array=_touches.values()
			var old:float=values[0].distance_to(values[1])
			_touches[e.index]=e.position
			values=_touches.values()
			if old>10: _zoom(values[0].distance_to(values[1])/old)
			_move_drag(e.position-e.relative*0.5,e.position)
		else:
			_touches[e.index]=e.position
			if not _multi:
				var drag:=InputEventMouseMotion.new()
				drag.position=e.position
				drag.relative=e.relative
				drag.device=0
				drag.button_mask=MOUSE_BUTTON_MASK_LEFT
				_interact(drag)
		return
	if _multi: return
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: _zoom(1.16)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: _zoom(1/1.16)
		if e.button_index!=MOUSE_BUTTON_LEFT and e.button_index!=MOUSE_BUTTON_RIGHT: return
		if e.pressed:
			if sim==null:stage.select(-1)
			painting=true
			start_pos=e.position
			dragged=false
			_start_stroke()
		elif painting:
			painting=false
			if not dragged and not panning:
				var i:int=stage.pick(e.position)
				if sim!=null: _follow_nearest(e.position)
				elif i>=0: _tap_board(i)
			_finish_stroke()
	if e is InputEventMouseMotion:
		var index:int=stage.pick(e.position)
		if sim==null and not panning:
			_hover_board(index)
		if not painting: return
		if e.position.distance_to(start_pos)>6: dragged=true
		if not dragged: return
		if (e.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0:
			stage.yaw-=e.relative.x*0.009
			stage.pitch=clampf(stage.pitch+e.relative.y*0.008,0.38,1.565)
			stage.update_camera()
		elif sim!=null or panning or not _brush_drag(index):
			_move_drag(e.position-e.relative,e.position)

func _run_sim(running,replay:bool):
	var entering:=not round_active()
	sounds.reset()
	sim=running
	_clock.start(replay)
	study.practice.reset()
	study.watch.begin(sim,prep_record())
	focus_i=-1
	_resize()
	stage.load_world(sim.board,true)
	stage.remove_pawns()
	stage.apply_sim(sim)
	_draw_hud()
	if entering:_refresh_header()

func prep_record()->Dictionary:
	return {}

func round_active()->bool:
	return sim!=null

func _refresh_header():
	if host.has_method("refresh_header"):host.refresh_header()

func classic_header(row:HBoxContainer):
	var status:=RoundInfo.new()
	row.add_child(status)
	status.setup(self)

func cancel_tool()->bool:
	if is_instance_valid(_modal):_close_popup()
	elif not _prior_camera.is_empty():_toggle_closeup()
	elif round_active():_request_stop()
	else:return false
	return true

func _replay_note()->String:
	return "在本次布阵页可以从头看回放，不能接着玩。"

func _request_stop():
	if sim.finished():
		_stop()
		return
	var col:=_popup("退出回放？" if replaying else "返回布阵？")
	_resume_on_close=playing
	playing=false
	pause_button.text="继续"
	sounds.reset()
	stage.weather_clock(0.0)
	var status:="回放已暂停。返回后不会保存播放位置。" if replaying else "对局已暂停。返回后保留布阵，本局进度会丢失。"
	_label(col,status,19,UI.NAVY,true)
	_label(col,_replay_note(),18,"527092")
	var actions:=_strip(col)
	_button(actions,"确认返回布阵",_stop,"soft",0,55,19)
	_button(actions,"继续回放" if replaying else "继续对局",_resume_round,"primary",0,55,19)

func _resume_round():
	_resume_on_close=true
	_close_popup()

func _stop():
	study.practice.reset()
	var leaving:=round_active()
	sounds.reset()
	_resume_on_close=false
	_close_popup()
	sim=null
	playing=false
	replaying=false
	focus_i=-1
	_resize()
	stage.load_world(board)
	stage.deploy(_art())
	_draw_hud()
	if leaving:_refresh_header()

func _playback_bar():
	var bar_panel:=_make_panel(hud,0,-90,0,-17,9)
	bar_panel.anchor_left=0.5
	bar_panel.anchor_right=0.5
	var with_drive:=_vehicle_index()>=0
	var width:=454 if with_drive else 400
	bar_panel.offset_left=-width
	bar_panel.offset_right=width
	var row:=_strip(bar_panel)
	_act(row,"back",cancel_tool,"返回布阵","soft")
	pause_button=_button(row,"暂停",_toggle_pause,"orange",107,54,20)
	step_button=_button(row,"单步",_single_step,"soft",96,54)
	speed_button=_button(row,"1 ×",_cycle_speed,"dark",92,54)
	_act(row,"reset",func(): _begin(true),"重播","soft")
	_act(row,"eye",_cycle_unit,"跟随","soft")
	if with_drive:
		closeup_button=_act(row,"search",_toggle_closeup,"轮履特写","soft")
		closeup_button.custom_minimum_size.x=131
	_act(row,"layers",_history,"记录","soft")

func _history():
	playing=false
	sounds.reset()
	pause_button.text="继续"
	var col:=_popup("推演记录")
	RoundInfo.history(self,col)
	_button(col,"返回推演",_close_popup,"primary")

func _inspect_event(cell:int):
	_close_popup()
	locate(cell)

func _toggle_pause():
	if sim.finished():
		_begin(true)
		return
	playing=not playing
	stage.weather_clock(speed if playing else 0.0)
	if not playing:sounds.reset()
	pause_button.text="暂停" if playing else "继续"

func _single_step():
	if playing: _toggle_pause()
	_clock.single_step(_advance)

func _cycle_speed():
	_clock.cycle_speed()
	speed_button.text=str(speed).trim_suffix(".0")+" ×"

func _cycle_unit():
	for step in sim.units.size():
		var j:int=(focus_i+1+step)%sim.units.size()
		if sim.units[j].active and stage.pawns[j].root.visible:
			_focus(j)
			return
	host.toast("当前没有活动单位")

func _vehicle_index()->int:
	# Prefer the selected vehicle, then the first moving-capable model.
	for j in stage.pawns.size():
		var i:int=(maxi(0,focus_i)+j)%stage.pawns.size()
		var pawn:Dictionary=stage.pawns[i]
		if pawn.has("drive") and pawn.root.visible and pawn.drive.has_wheels():return i
	return -1

func _leave_closeup(restore:=true):
	if restore:
		stage.zoom=_prior_camera.zoom
		stage.pitch=_prior_camera.pitch
		stage.yaw=_prior_camera.yaw
		stage.focus=_prior_camera.focus
	_prior_camera.clear()
	if is_instance_valid(closeup_button):
		closeup_button.text="轮履特写"
		UI.skin(closeup_button,"soft",18)
	stage.update_camera()

func _toggle_closeup():
	if not _prior_camera.is_empty():
		var old:int=_prior_camera.unit
		_leave_closeup()
		focus_i=old
		if old>=0:stage.follow(old)
	else:
		var i:=_vehicle_index()
		if i<0:return
		var previous:={"unit":focus_i,"zoom":stage.zoom,"yaw":stage.yaw,"pitch":stage.pitch,"focus":stage.focus}
		focus_i=i
		_prior_camera=previous
		# Keep the map stable through turns. A mild diagonal shows both axes
		# while the lower camera clears the chassis above the track.
		stage.yaw=.51
		stage.pitch=.45
		stage.zoom=float(stage.n)/5.7
		stage.follow(i)
		closeup_button.text="退出特写"
		UI.skin(closeup_button,"primary",18)
	_update_score()

func _focus(i:int):
	if not _prior_camera.is_empty():_leave_closeup()
	focus_i=i
	stage.zoom=maxf(2.2,float(stage.n)/14)
	stage.follow(i)
	_update_score()

func _follow_nearest(p:Vector2):
	if is_instance_valid(integrity_hud):
		var picked:int=integrity_hud.pick(p)
		if picked>=0:
			_focus(picked)
			return
	var best:=68.0
	var index:=-1
	for i in sim.units.size():
		if not stage.pawns[i].root.visible: continue
		var screen:Vector2=stage.cam.unproject_position(stage.pawns[i].root.position+Vector3.UP)
		var d:=screen.distance_to(p)
		if d<best:
			best=d
			index=i
	if index>=0: _focus(index)
	else:_recenter()

func _format_time(t:int)->String:
	return "%02d:%02d"%[floori(float(t)/60),t%60]

func _process(dt:float):
	if sim==null:return
	if not playing or is_instance_valid(_modal) or is_instance_valid(host.get("dialog")):
		stage.weather_clock(0.0)
		sounds.sync(sim,stage.pawns,focus_i,speed,false)
		return
	stage.weather_clock(speed)
	var fraction:=_clock.advance(dt,_advance)
	if playing:
		stage.between(sim,fraction)
		if focus_i>=0: stage.follow(focus_i)
	sounds.sync(sim,stage.pawns,focus_i,speed,playing and host.sound_enabled())

func _advance(interpolate:=false):
	if sim.finished(): return
	sim.step()
	study.watch.observe(sim)
	study.practice.after_step(self)
	# Fast-forward can run several ticks per render. Only draw the final
	# interpolated pose, except when single-stepping or ending the game.
	stage.apply_sim(sim,not interpolate or sim.finished() or (not playing and study.practice.active()))
	if focus_i>=0:
		stage.show_guidance(sim,focus_i)
		stage.follow(focus_i)
	_update_score()
	if sim.finished():
		playing=false
		pause_button.text="回放"
		_round_result()

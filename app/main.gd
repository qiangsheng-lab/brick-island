extends Control

const UI=preload("res://shared/ui/ui.gd")
const Catalog=preload("res://shared/ui/catalog.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const Bricks=preload("res://core/building/model_presets.gd")
const Updates=preload("res://app/updates.gd")
const Storage=preload("res://core/storage/storage.gd")
const Nav=preload("res://app/navigation/navigation.gd")
const Family=preload("res://app/family_center.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const ArmorFields=preload("res://core/maps/armor_fields.gd")
const Fields=preload("res://core/maps/world_battlefields.gd")
const TurnJournal=preload("res://core/turns/operations/journal.gd")
const TurnRecords=TurnJournal.Records
const STRATEGY_TABS=["battle","campaign","armor"]
const MARK=preload("res://assets/mark.png")
var app_name:String=ProjectSettings.get_setting("application/config/name")
var data:Dictionary
var vault:=Storage.new()
var words:=preload("res://locales/menu_text.gd").new()
var updates:Updates
var update_box:VBoxContainer
var update_dot:Panel
var page:Control
var _launch:Control
var _guard:Control
var body:Control
var bar:PanelContainer
var current:=""
var family_center:=Family.new(self)
var dialog_back:Callable
var _history:Array[Dictionary]=[]
var _editors:Dictionary={}
var _portrait:Control
var _trial_car:=""
var _header_page:Control
var _in_round:=false
var dialog:ColorRect
var snackbar:Control
var star_notice:Control
var notice_timer:Timer
var saver:Timer
var save_error:=false
var chime:AudioStreamPlayer
var left_handed:bool:
	get: return vault.store.mirror

func _ready():
	theme=Theme.new()
	theme.default_font=preload("res://assets/sans.otf")
	# Detached controls measure their first labels before inheriting this
	# page's theme. Install the same font at runtime, after the first editor
	# import has produced the FontFile, to avoid repeated fallback shaping.
	ThemeDB.get_default_theme().default_font=theme.default_font
	theme.default_font_size=19
	for style in ["normal","focus","read_only"]:
		theme.set_stylebox(style,"LineEdit",UI.pad(UI.box("f1f6fb",12,"d0e1f4" if style!="focus" else UI.BLUE,2),9))
	for key in ["font_color","caret_color","font_selected_color"]:
		theme.set_color(key,"LineEdit",Color(UI.NAVY))
	theme.set_color("font_placeholder_color","LineEdit",Color("8695ac"))
	theme.set_stylebox("panel","TooltipPanel",UI.pad(UI.box("233658",12),10))
	theme.set_color("font_color","TooltipLabel",Color.WHITE)
	theme.set_font_size("font_size","TooltipLabel",16)
	vault.open()
	words.select(vault.store.get("menu_locale"))
	data=vault.profile().work
	saver=Timer.new()
	saver.one_shot=true
	saver.timeout.connect(flush)
	add_child(saver)
	notice_timer=Timer.new()
	notice_timer.one_shot=true
	notice_timer.timeout.connect(_hide_notice)
	add_child(notice_timer)
	_sound_setup()
	body=Control.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.offset_top=88
	body.clip_contents=true
	bar=UI.panel("ffffff",0,0)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.offset_bottom=88
	if updates==null: updates=Updates.new()
	add_child(updates)
	updates.checked.connect(_update_result)
	go("studio")
	_startup_check()
	if vault.read_only:
		var notice := popup(words.text("save.protect"))
		var reason := words.text("save.newer") if vault.state == Storage.LoadState.NEWER else words.text("save.damaged")
		notice.add_child(UI.label(reason, 20, UI.NAVY))
		notice.add_child(UI.label(words.text("save.temporary"), 18, UI.NAVY))
		notice.add_child(UI.btn(words.text("save.continue"), close_dialog, "primary"))
	elif vault.recovered: toast(words.text("save.recovered"))
	if OS.has_feature("editor") or OS.has_feature("debug"):
		for opt in OS.get_cmdline_user_args():
			if opt in Nav.TITLES: go(opt)
	# Only on a normal launch. Never obscure recovery notices or a direct route.
	if get_tree().current_scene==self and current=="studio" and not vault.read_only and not vault.recovered:
		_launch=preload("res://app/launch_screen.gd").new(words.locale)
		add_child(_launch)

func _sound_setup():
	chime=AudioStreamPlayer.new()
	add_child(chime)
	var w:=AudioStreamWAV.new()
	w.format=AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate=22050
	var samples:=PackedByteArray()
	samples.resize(3600)
	for i in 1800:
		var t:=i/22050.0
		var y:float=(sin(TAU*(820-1200*t)*t)+.32*sin(TAU*1640*t))*exp(-70*t)*minf(1,t*2000)
		samples.encode_s16(i*2,int(7400*y))
	w.data=samples
	chime.stream=w
	get_tree().node_added.connect(_listen)

func _listen(n:Node):
	if n is BaseButton and not n.pressed.is_connected(click): n.pressed.connect(click)

func click(pitch:=1.0):
	if vault.store.sound:
		chime.pitch_scale=pitch
		chime.play()

func _top_button(row:HBoxContainer,b:Button,title:String,width:int):
	b.tooltip_text=title
	b.accessibility_name=title
	b.custom_minimum_size=Vector2(width,56)
	b.size_flags_vertical=SIZE_SHRINK_CENTER
	b.add_theme_font_override("font",UI.BOLD)
	b.add_theme_constant_override("h_separation",9)
	row.add_child(b)

func refresh_header():
	# Pages can change phase without changing route, for example on the first turn.
	var active:bool=page.has_method("round_active") and page.round_active()
	if _header_page!=page or active!=_in_round:
		_header()

func lock_round_header(panel:Control):
	# A field lesson freezes the current snapshot. The top bar lives outside
	# the page's modal, so keep only its Back button available until closing.
	var buttons:=bar.find_children("*","Button",true,false)
	for b in buttons.slice(1):
		if b.disabled:continue
		b.disabled=true
		panel.tree_exited.connect(b.set_disabled.bind(false),CONNECT_ONE_SHOT)

func _header():
	_clear(bar)
	update_dot=null
	_header_page=page
	_in_round=page.has_method("round_active") and page.round_active()
	var row:=UI.hbox(15)
	bar.add_child(row)
	row.add_child(_margin(30))
	var brand:=words.text("brand") if words.locale=="en" else app_name
	if current=="studio":
		var logo:=UI.btn(brand,Callable(),"flat",28)
		logo.icon=MARK
		logo.mouse_filter=MOUSE_FILTER_IGNORE
		logo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo.add_theme_color_override("icon_normal_color",Color.WHITE)
		logo.add_theme_constant_override("icon_max_width",56)
		_top_button(row,logo,brand,220)
	else:
		_top_button(row,UI.action("back",_back,words.text("back"),"soft",26,20),words.text("back"),111)
		if not _in_round:
			_top_button(row,UI.action("home",home,words.text("home"),"soft",23,20),words.text("home"),111)
		row.add_child(_margin(4))
		row.add_child(UI.label(brand if Nav.GROUPS.has(current) else words.title(current),25,"193b62",true))
	if _in_round:
		if page.has_method("turn_header"):page.turn_header(row)
		elif page.has_method("combat_header"):page.combat_header(row)
		elif page.has_method("classic_header"):page.classic_header(row)
		return
	row.add_child(UI.spacer())
	if current in STRATEGY_TABS:
		var active:=2 if page.has_method("turn_header") else int(page.has_method("combat_header"))
		var choices:=UI.hbox(4)
		row.add_child(choices)
		var titles:=["Classic","Strategy","Turns"] if words.locale=="en" else ["原玩法","即时战略","回合布阵"]
		for index in titles.size():
			var title:String=titles[index]
			var mode:=UI.btn(title,_switch_battle.bind(index),"primary" if index==active else "soft",19)
			_top_button(choices,mode,title,114)
		row.add_child(UI.spacer())
	if current=="studio":
		var switch_label:=words.text("language")
		_top_button(row,UI.btn(switch_label,_toggle_language,"soft",18),switch_label,178)
	_top_button(row,UI.action("folder",show_library,words.text("library"),"soft",25,20),words.text("library"),138)
	var profile:=UI.action("down",show_family,vault.profile().name,"flat",21,19)
	profile.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_top_button(row,profile,words.text("family.open"),203)
	for key in ["normal","hover","pressed"]:
		var bg:=UI.box("fff4dc" if key=="normal" else "ffe8b9",18)
		bg.content_margin_left=68
		bg.content_margin_right=15
		profile.add_theme_stylebox_override(key,bg)
		profile.add_theme_color_override("font_"+("color" if key=="normal" else key+"_color"),Color("874608"))
		profile.add_theme_color_override("icon_"+key+"_color",Color("874608"))
	_portrait=Family.avatar(data.actor)
	profile.add_child(_portrait)
	UI.place(_portrait,6,1,58,54)
	if updates.supported():
		update_dot=Panel.new()
		update_dot.mouse_filter=MOUSE_FILTER_IGNORE
		update_dot.add_theme_stylebox_override("panel",UI.box("ff7428",9,"ffffff",2))
		profile.add_child(update_dot)
		update_dot.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		update_dot.offset_left=-15
		update_dot.offset_right=3
		update_dot.offset_top=-3
		update_dot.offset_bottom=15
		update_dot.visible=not updates.available.is_empty()
	row.add_child(_margin(30))

func _margin(width:int)->Control:
	var node:=Control.new()
	node.custom_minimum_size.x=width
	return node

func _frame()->Dictionary:
	# Never keep a viewport, running simulation or control alive on the stack.
	var state:Dictionary=page.nav_state() if page.has_method("nav_state") else {}
	if current in Nav.GROUPS.create: _editors[current]=state
	return {"tab":current,"car":_trial_car,"state":state}

func go(tab:String,trial_car:=""):
	if tab=="range":
		open_range()
		return
	var task:int=Nav.Modes.ROUTES.get(tab,-1)
	var courses:=tab=="trialmap"
	if courses: tab="map"
	if task>=0: tab="battle"
	if not Nav.GROUPS.has(tab) and not Nav.SCRIPTS.has(tab): return
	if tab=="studio":
		_history.clear()
	elif tab!=current:
		# Returning to a section, or to the vehicle being tested, unwinds the
		# existing route instead of creating a loop between two screens.
		for i in range(_history.size()-1,-1,-1):
			if _history[i].tab==tab and (Nav.GROUPS.has(tab) or (tab=="build" and current=="lab")):
				_history.resize(i+1)
				return_page()
				return
		_history.append(_frame())
		if _history.size()>12: _history.remove_at(1)
	var state:Dictionary={}
	if tab=="code" and current in ["people","map","battle"]:
		state.category=2 if current=="people" else 7
	_open(tab,trial_car,state,task)
	if courses: page.open_courses()

func _turns_enabled(tab:String)->bool:
	return tab in STRATEGY_TABS and TurnRecords.enabled(vault.profile().get("turns"),tab)

func _strategy_enabled(tab:String)->bool:
	if tab not in STRATEGY_TABS or _turns_enabled(tab):return false
	var preference=progress("strategy").get(tab)
	return preference is Dictionary and preference.get("enabled")==true

func _switch_strategy(enabled:bool):
	_switch_battle(int(enabled))

func switch_drill(enabled:bool):
	if current not in STRATEGY_TABS or _in_round or not _turns_enabled(current):return
	var book:=progress("turns")
	var entry:=TurnRecords.section(book,current)
	if TurnRecords.drill(book,current)==enabled:return
	entry.drill=enabled
	book[current]=entry
	save_progress("turns",book)
	_open(current,"",TurnRecords.shared_choices(current,page.nav_state()))

func _switch_battle(index:int):
	if current not in STRATEGY_TABS or _in_round or index not in [0,1,2]:return
	var was_turns:=_turns_enabled(current)
	if index==(2 if was_turns else int(_strategy_enabled(current))):return
	var state:Dictionary=page.nav_state()
	if was_turns or index==2:
		# Difficulty, equipment and team choices belong to one rule set.
		# Only the battlefield and its size have the same meaning across modes.
		state=TurnRecords.shared_choices(current,state)
		var book:=progress("turns")
		var entry:=TurnRecords.section(book,current)
		entry.enabled=index==2
		book[current]=entry
		save_progress("turns",book)
	if index==2:
		_open(current,"",state)
		return
	var settings:=progress("strategy")
	var options=settings.get(current,{})
	if not options is Dictionary:options={}
	options.enabled=index==1
	settings[current]=options
	save_progress("strategy",settings)
	# Viewport history is not save data. Only carry over compatible choices.
	var task:=int(state.mode) if current=="battle" and was_turns and index==0 else -1
	if current=="battle":state={"mode":state.mode} if index==1 else {}
	_open(current,"",state,task)

func _open(tab:String,car:="",state:Dictionary={},task:=-1,continue_turn:=false):
	close_dialog()
	_hide_notice()
	_hide_star()
	if is_instance_valid(page):
		# Keep one in-memory edit position per tool, including a trip via Home.
		if current in Nav.GROUPS.create and not _editors.has(current):
			_editors[current]=page.nav_state()
		_update_recent()
		body.remove_child(page)
		page.queue_free()
	if _editors.has(tab):
		# A separate visit (e.g. deployment → refit) must not inherit the
		# pending gesture or mutate an earlier editor's stack of undo steps.
		var nested:=_history.any(func(frame): return frame.tab==tab)
		if not nested:
			if state.is_empty():
				state=_editors[tab]
			elif tab=="code" and not state.has("tab"):
				state.merge(_editors[tab])
				state.palette_y=0
		_editors.erase(tab)
	current=tab
	_trial_car=car
	var strategy:=_strategy_enabled(tab)
	var turns:=_turns_enabled(tab)
	if task>=0 and not strategy and not turns:
		if not data.world.has("tiles"): data.world=Sim.create_map(Sim.DEFAULT_FIELD)
		data.world.mode=task
	var script_path:String=Nav.SCRIPTS.get(tab,"res://app/navigation/island_menu.gd")
	if strategy:script_path="res://features/strategy/strategy_page.gd"
	if turns:
		script_path="res://features/turns/turn_page.gd" if TurnRecords.drill(progress("turns"),tab) else "res://features/turns/operations/field_page.gd"
	var screen=load(script_path)
	page=screen.new()
	page.name=tab.capitalize()
	body.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if strategy or turns:
		if task>=0:state={"mode":task}
		if turns:page.setup(self,tab,state,continue_turn)
		else:page.setup(self,tab,state)
	elif Nav.GROUPS.has(tab) or tab in ["map","battle"]: page.setup(self,tab)
	elif tab=="lab": page.setup(self,car)
	else: page.setup(self)
	if not strategy and not turns and not state.is_empty() and page.has_method("restore_nav"): page.restore_nav(state)
	refresh_header()
	if not Nav.GROUPS.has(tab):
		vault.profile().recent={"tab":tab}
		_update_recent()
	save()

func return_page():
	if _history.is_empty():
		_open(Nav.parent(current))
		return
	var frame:Dictionary=_history.pop_back()
	_open(frame.tab,frame.car,frame.state)

func _update_recent():
	var recent=vault.profile().get("recent",{})
	if current.is_empty() or not recent is Dictionary or recent.get("tab","")!=current: return
	# Only store preparation choices. A replay is never a resumable round.
	match current:
		"battle": recent.mode=page.nav_state().mode if page.has_method("combat_header") or page.has_method("turn_header") else int(data.world.mode)
		"lab": recent.car=_trial_car
		"armor","campaign":
			if page.has_method("nav_state"): recent.options=page.nav_state()

func recent_card()->Dictionary:
	var recent:=Nav.last_activity(vault.profile())
	if recent.is_empty():
		return {"tab":"build","picture":"lab","title":words.title("build"),"caption":words.text("recent.start")%data.title,"action":words.text("recent.build")}
	var tab:String=recent.tab
	var edit:bool=tab in Nav.GROUPS.create
	var detail:String=data.title if edit else ""
	match tab:
		"lab": detail=recent.get("car","") if recent.get("car","")!="" else data.title
		"battle":
			var mode:=int(recent.get("mode",-1))
			if mode>=0 and mode<Sim.MODES.size(): detail=words.title("task%d"%mode)
		"armor":
			var options:Dictionary=recent.get("options",{})
			var count:=6+3*clampi(int(options.get("force",1)),0,2)
			var field:=clampi(int(options.get("field",0)),0,ArmorFields.NAMES.size()-1)
			detail=words.text("field.%d"%field)+words.text("recent.versus")%[count,count]
			if _strategy_enabled(tab) or _turns_enabled(tab):detail=words.text("field.%d"%field)
		"campaign":
			var chapter:=int(recent.get("options",{}).get("chapter",-1))
			if chapter>=0 and chapter<Fields.NAMES.size(): detail=words.text("chapter.%d"%chapter)
	var caption:=words.text("recent.edit") if edit else words.text("recent.play")
	if detail!="": caption+="   ·   "+detail
	if _strategy_enabled(tab):caption+="   ·   "+("Strategy" if words.locale=="en" else "即时战略")
	if _turns_enabled(tab):caption+="   ·   "+("Turns" if words.locale=="en" else "回合布阵")
	return {"tab":tab,"title":words.title(tab),"caption":caption,"action":words.text("recent.resume") if edit else words.text("recent.replay")}

func saved_turn(tab:String)->String:
	if not _turns_enabled(tab):return ""
	var book:Dictionary=vault.profile().turns
	var entry:=TurnRecords.section(book,tab)
	var hint:=TurnRecords.hint(entry.get("resume"),tab) if TurnRecords.drill(book,tab) else TurnJournal.hint(entry.get("map_resume"),tab)
	if hint.is_empty():return ""
	var name_key:String={"campaign":"chapter.","armor":"field.","battle":"task"}[tab]+str(hint.index)
	var field_name:String=words.title(name_key) if tab=="battle" else words.text(name_key)
	return words.text("recent.turn")%[field_name,hint.turn]

func open_recent(continue_turn:=false):
	var recent:=Nav.last_activity(vault.profile())
	var tab:String=recent.get("tab","build")
	var car:String=recent.get("car","") if tab=="lab" else ""
	var task:=int(recent.get("mode",-1)) if tab=="battle" else -1
	if tab=="battle" and (task<0 or task>=Sim.MODES.size() or (not data.world.has("tiles") and not _turns_enabled(tab))):
		go("custom")
	elif tab=="lab" and car!="" and not Bricks.presets().has(car):
		go("experiments")
	elif tab=="range":
		open_range(recent.get("weapon",""))
	else:
		_history.append(_frame())
		_open(tab,car,recent.get("options",{}) if tab in ["armor","campaign"] else {},task,continue_turn)

func open_range(weapon:=""):
	var gallery=load("res://features/weapon_range/weapon_range.gd").new()
	if current in ["studio","experiments"]:
		gallery.chosen.connect(_remember_weapon)
	gallery.open(self,data.parts,weapon)

func _remember_weapon(weapon:String):
	vault.profile().recent={"tab":"range","weapon":weapon}
	save()

func stats(parts=null)->Dictionary:
	return preload("res://core/physics/vehicle_physics.gd").analyze(data.parts if parts==null else parts)

func rules(program=null)->Dictionary:
	return preload("res://core/programming/code_vm.gd").evaluate(data.program if program==null else program)

func vehicle(parts=null)->Node3D:
	return Assembly.make(data.parts if parts==null else parts)

func person(actor=null)->Node3D:
	return load("res://features/characters/people.gd").make(data.actor if actor==null else actor)

# Gameplay pages only see the active profile's published works and their
# own progress. Scheduling and write protection stay in one place.
func sound_enabled() -> bool:
	return vault.store.get("sound", false)

func saved_versions() -> Array:
	return vault.profile().versions

func progress(section:String) -> Dictionary:
	var value = vault.profile().get(section)
	return value.duplicate(true) if value is Dictionary else {}

func save_progress(section:String, value:Dictionary) -> void:
	assert(section in ["bridges", "seek_map", "campaign","campaign_seals","strategy","strategy_battle","strategy_campaign","strategy_armor","turns"])
	vault.profile()[section] = value.duplicate(true)
	save()

func save():
	if current=="people" and is_instance_valid(_portrait):
		_portrait.profile=data.actor
		_portrait.queue_redraw()
	if not vault.read_only: saver.start(.3)

func flush():
	saver.stop()
	if vault.read_only: return
	_update_recent()
	if not vault.write():
		if not save_error: toast(words.text("save.failed"))
		save_error=true
	else: save_error=false

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_suspend()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_instance_valid(saver) and not saver.is_stopped():
		flush()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not is_instance_valid(_guard): _back()

func _suspend():
	if not is_inside_tree() or not is_instance_valid(page) or is_instance_valid(_guard):return
	# Settle only ongoing gestures, before flushing a half-painted map.
	page.propagate_call(&"release_input")
	var active:bool=page.has_method("round_active") and page.round_active()
	if page.has_method("needs_resume"):active=page.needs_resume()
	if not active or get_tree().paused:return
	chime.stop()
	_guard=preload("res://app/return_guard.gd").new()
	add_child(_guard)
	_guard.continued.connect(func():_guard=null)
	_guard.show_pause(words,words.title(current))

func _exit_tree():
	if is_instance_valid(_guard):get_tree().paused=false

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_cancel"): _back()

func _back():
	if is_instance_valid(_launch):
		_launch.queue_free()
		return
	if is_instance_valid(dialog):
		var parent:=dialog_back
		close_dialog()
		if parent.is_valid(): parent.call()
	elif current=="studio":
		if OS.get_name()=="Android": _save_quit()
	elif page.has_method("cancel_tool") and page.cancel_tool(): pass
	else: return_page()

func _save_quit():
	flush()
	if not save_error: get_tree().quit()

func _clear(parent:Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func toast(s:String):
	_hide_notice()
	snackbar=UI.panel("213453f4",14,18)
	snackbar.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(snackbar)
	snackbar.add_child(UI.label("  "+s+"  ",19,"ffffff",true))
	snackbar.set_anchors_and_offsets_preset(PRESET_CENTER_TOP,PRESET_MODE_MINSIZE)
	snackbar.grow_horizontal=GROW_DIRECTION_BOTH
	snackbar.offset_top=103
	snackbar.offset_bottom=163
	notice_timer.start(2.85)

func _hide_notice():
	if is_instance_valid(snackbar):
		snackbar.visible=false
		snackbar.queue_free()
		snackbar=null

func close_dialog():
	dialog_back=Callable()
	if is_instance_valid(dialog):
		remove_child(dialog)
		dialog.queue_free()
		dialog=null

func popup(title:String,width:int=620)->VBoxContainer:
	close_dialog()
	dialog=ColorRect.new()
	dialog.color=Color("11274483")
	add_child(dialog)
	dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.mouse_filter=MOUSE_FILTER_IGNORE
	dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dialog.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index==1: _back())
	var p:=UI.panel("ffffff",28,26)
	p.mouse_filter=MOUSE_FILTER_STOP
	center.add_child(p)
	p.custom_minimum_size.x=width
	var v:=UI.vbox(16)
	p.add_child(v)
	var h:=UI.hbox()
	v.add_child(h)
	h.add_child(UI.label(title,27,UI.NAVY,true))
	h.add_child(UI.spacer())
	var x:=UI.action("close",_back,"","soft")
	x.tooltip_text=words.text("close")
	x.custom_minimum_size=Vector2(50,50)
	h.add_child(x)
	return v

func home():
	go("studio")

func earn(tab:String):
	if vault.store.is_empty(): return
	var profile:=vault.profile()
	if not profile.get("badges") is Dictionary: profile.badges={}
	var done=profile.badges.get(tab)
	if done is bool and done: return
	profile.badges[tab]=true
	save()
	var progress:=Nav.stars(profile)
	if progress.earned.has(tab):_show_star(tab,progress.score,Nav.ALL_QUESTS.size())

func _hide_star():
	if is_instance_valid(star_notice):
		star_notice.hide()
		star_notice.queue_free()
		star_notice=null

func _show_star(key:String,score:int,total:int):
	_hide_star()
	var card:=UI.panel("fff5d9",13,20)
	star_notice=card
	card.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	add_child(card)
	var row:=UI.hbox(10)
	card.add_child(row)
	var star:=TextureRect.new()
	star.texture=UI.icon("star",28,true)
	star.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	star.modulate=Color("eb8606")
	row.add_child(star)
	var caption:String=words.text("guide.award")%[words.text("quest."+key),score,total]
	row.add_child(UI.label(caption,20,"73420b",true))
	card.accessibility_name=caption
	card.set_anchors_and_offsets_preset(PRESET_CENTER_TOP,PRESET_MODE_MINSIZE)
	card.grow_horizontal=GROW_DIRECTION_BOTH
	card.position.y=190 if current in STRATEGY_TABS else 15
	card.modulate.a=0
	var reveal:=card.create_tween()
	reveal.tween_property(card,"modulate:a",1.,.14)
	reveal.tween_interval(2.2)
	reveal.tween_property(card,"modulate:a",0.,.24)
	reveal.tween_callback(card.queue_free)

func text_prompt(title:String,initial:String,callback:Callable,limit:=16):
	var v:=popup(title,540)
	var edit:=LineEdit.new()
	edit.text=initial
	edit.max_length=limit
	edit.custom_minimum_size.y=58
	v.add_child(edit)
	var act:=func():
		var text:=edit.text.strip_edges()
		if text.is_empty(): toast(words.text("name.empty"));return
		close_dialog()
		callback.call(text)
	var b:=UI.btn(words.text("confirm"),act,"primary")
	b.custom_minimum_size.y=52
	v.add_child(b)
	edit.text_submitted.connect(func(_x): act.call())
	edit.grab_focus()
	edit.select_all()

func show_family():
	family_center.family()

func _toggle_language():
	var settings_open:=is_instance_valid(dialog)
	words.select("zh_CN" if words.locale=="en" else "en")
	vault.store.menu_locale=words.locale
	if current in Nav.GROUPS:
		_open(current)
	else:
		# Preserve the running game and editor undo stacks.
		_header()
		save()
	if settings_open: show_settings()
	elif words.locale=="en": toast(words.text("preview"))

func show_settings():
	var v:=popup(words.text("settings"),650)
	dialog_back=show_family
	var h:=UI.hbox()
	v.add_child(h)
	var left:=UI.btn(words.text("settings.right") if left_handed else words.text("settings.left"),func():
		vault.store.mirror=not left_handed
		if current in ["build","lab"]: _open(current,_trial_car,_frame().state)
		save()
		show_settings(),"soft")
	left.custom_minimum_size=Vector2(291,60)
	h.add_child(left)
	var sound_label:=words.text("settings.sound_on") if vault.store.sound else words.text("settings.sound_off")
	var sound:=UI.action("sound",func():
		vault.store.sound=not vault.store.sound
		save()
		show_settings(),sound_label,"soft")
	sound.size_flags_horizontal=SIZE_EXPAND_FILL
	h.add_child(sound)
	v.add_child(UI.btn(words.text("language"),_toggle_language,"soft",18))
	v.add_child(UI.label(words.text("preview"),16,"607790"))
	var row:=UI.hbox(10)
	v.add_child(row)
	row.add_child(UI.label(words.text("settings.version")%Updates.version(),18,"526e8a",true))
	row.add_child(UI.spacer())
	if updates.supported():
		var auto:=UI.action("ok" if Updates.enabled(vault.store) else "minus",_toggle_updates,
			words.text("updates.on") if Updates.enabled(vault.store) else words.text("updates.off"),"soft",20,17)
		auto.custom_minimum_size=Vector2(150,50)
		row.add_child(auto)
		var button:=UI.action("rotate",check_update,words.text("updates.check") if updates.available.is_empty() else words.text("updates.view"),"primary",22,18)
		button.custom_minimum_size=Vector2(150,50)
		row.add_child(button)
		v.add_child(UI.label(words.text("updates.hint"),16,"607790"))
	else:
		row.add_child(UI.label(words.text("settings.local"),17,"527092"))
	v.add_child(UI.btn(words.text("settings.credits"),credits,"flat",18))
	if not OS.has_feature("web"):
		var leave:=UI.btn(words.text("settings.quit"),_save_quit,"soft")
		leave.custom_minimum_size.y=54
		v.add_child(leave)

func _toggle_updates():
	if not updates.supported(): return
	vault.store.auto_update=not Updates.enabled(vault.store)
	if not vault.store.auto_update: updates.cancel()
	save()
	show_settings()

func _startup_check():
	if not updates.supported(): return
	var today:=Time.get_date_string_from_system()
	if Updates.due(vault.store,today):
		vault.store.last_check=today
		save()
		updates.check()

func check_update():
	if not updates.supported(): return
	var v:=popup(words.text("updates.check"),660)
	dialog_back=show_settings
	var row:=UI.hbox(12)
	v.add_child(row)
	var logo:=TextureRect.new()
	logo.texture=MARK
	logo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.custom_minimum_size=Vector2(64,64)
	row.add_child(logo)
	var title:=UI.vbox(2)
	row.add_child(title)
	title.add_child(UI.label(app_name,22,UI.NAVY,true))
	title.add_child(UI.label(words.text("settings.version")%Updates.version(),17,"58728c"))
	update_box=UI.vbox(18)
	v.add_child(update_box)
	dialog.tree_exiting.connect(_dismiss_update)
	if not updates.available.is_empty():
		_update_result(updates.available,"")
		return
	_start_check()

func _dismiss_update():
	update_box=null
	updates.cancel()

func _start_check():
	if not updates.supported(): return
	_clear(update_box)
	update_box.add_child(UI.label(words.text("updates.checking"),20,UI.BLUE,true))
	var progress:=ProgressBar.new()
	progress.indeterminate=true
	progress.show_percentage=false
	progress.custom_minimum_size.y=8
	progress.add_theme_stylebox_override("background",UI.box("e7effc",4))
	progress.add_theme_stylebox_override("fill",UI.box(UI.BLUE,4))
	update_box.add_child(progress)
	var cancel:=UI.btn(words.text("cancel"),show_settings,"soft")
	cancel.custom_minimum_size.y=52
	update_box.add_child(cancel)
	updates.check()

func _update_result(release:Dictionary,problem:String):
	if not updates.supported(): return
	var newer:=Updates.is_newer(release,Updates.version_code())
	if is_instance_valid(update_dot): update_dot.visible=not updates.available.is_empty()
	if not is_instance_valid(update_box):
		if newer and not is_instance_valid(dialog) and current=="studio":
			toast(words.text("updates.new")%release.versionName)
		return
	_clear(update_box)
	var card:=UI.panel("fff4e6" if not problem.is_empty() else "edf5ff",18,16)
	update_box.add_child(card)
	var info:=UI.vbox(8)
	card.add_child(info)
	var buttons:=UI.hbox(12)
	update_box.add_child(buttons)
	if not problem.is_empty():
		info.add_child(UI.label(words.text("updates.failed"),23,"a34c11",true))
		info.add_child(UI.label(words.text("updates.offline")%problem,18))
		buttons.add_child(UI.btn(words.text("updates.back"),show_settings,"soft"))
		buttons.add_child(UI.action("rotate",_start_check,words.text("updates.retry"),"primary"))
	elif newer:
		info.add_child(UI.label(words.text("updates.available")%release.versionName,24,UI.BLUE,true))
		var notes:=UI.label(release.notes,19)
		notes.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		notes.custom_minimum_size.x=540
		info.add_child(notes)
		info.add_child(UI.label(words.text("updates.size")%(release["size"]/1000000.0),16,"58728c"))
		var guide:=UI.label(words.text("updates.help"),18)
		update_box.add_child(guide)
		update_box.move_child(buttons,-1)
		buttons.add_child(UI.btn(words.text("updates.later"),close_dialog,"soft"))
		buttons.add_child(UI.btn(words.text("updates.retry"),_start_check,"flat",18))
		buttons.add_child(UI.btn(words.text("updates.download"),_download_update,"primary"))
	else:
		if release.versionCode==Updates.version_code():
			info.add_child(UI.label(words.text("updates.latest"),23,"14755f",true))
		else:
			info.add_child(UI.label(words.text("updates.ahead"),23,"14755f",true))
		info.add_child(UI.label(words.text("updates.done"),18))
		buttons.add_child(UI.btn(words.text("updates.back"),show_settings,"soft"))
		buttons.add_child(UI.btn(words.text("updates.continue"),close_dialog,"primary"))
	for b in buttons.get_children():
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.custom_minimum_size.y=54

func _download_update():
	var url:=updates.download_url()
	if url.is_empty(): return
	flush()
	if save_error: return
	if OS.shell_open(url)!=OK:
		toast(words.text("updates.browser"))
	else:
		close_dialog()

func credits():
	var v:=popup(words.text("settings.credits"),870)
	dialog_back=show_settings
	var selector:=OptionButton.new()
	UI.skin(selector,"soft",20)
	selector.add_theme_color_override("arrow_color",Color(UI.BLUE))
	selector.custom_minimum_size.y=56
	v.add_child(selector)
	var label:=TextEdit.new()
	label.editable=false
	label.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	label.custom_minimum_size=Vector2(804,500)
	for state in ["normal","read_only","focus"]:
		label.add_theme_stylebox_override(state,UI.pad(UI.box("f2f6fb",14),17))
	for key in ["font_color","font_readonly_color"]:
		label.add_theme_color_override(key,Color(UI.NAVY))
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_constant_override("line_spacing",4)
	v.add_child(label)
	var pages:=preload("res://app/credits.gd")
	for title in pages.TOPICS: selector.add_item(title)
	selector.item_selected.connect(func(index:int):
		label.text=pages.read(index)
		label.scroll_vertical=0)
	label.text=pages.read(0)

func _profile(index:int):
	if int(vault.store.active)==index: close_dialog();return
	flush()
	if save_error: return
	vault.store.active=index
	data=vault.profile().work
	current=""
	_editors.clear()
	home()
	toast(words.text("profile.hello")%vault.profile().name)

func show_library(trash:=false):
	family_center.library(trash)

func _open_work():
	current=""
	_editors.clear()
	_history.clear()
	_history.append({"tab":"studio","car":"","state":{}})
	_open("build")

func restore(i:int):
	vault.recover(i)
	data=vault.profile().work
	_open_work()
	toast(words.text("library.copied"))

func checkpoint(done:=Callable()):
	text_prompt(words.text("library.save_title"),data.title,func(s):
		data.title=s
		vault.checkpoint()
		flush()
		if current=="build": page.refresh_title()
		if current=="studio": go("studio")
		if not save_error:
			if done.is_valid(): done.call()
			toast(words.text("save.export") if vault.read_only else words.text("library.saved")))

func templates():
	var v:=popup(words.text("library.new"))
	var h:=v.get_child(0)
	var blank:=UI.action("plus",new_work.bind("空白底板",[]),words.text("library.blank"),"primary")
	h.add_child(blank)
	h.move_child(blank,-2)
	v.add_child(UI.label(words.text("library.models"),18,"526e8a"))
	Catalog.models(v,new_work)

func new_work(title:String,parts:Array):
	vault.checkpoint("新建前")
	data.parts=parts.duplicate(true)
	data.title="我的新作品" if parts.is_empty() else title
	_open_work()

func backup():
	flush()
	var filename:="BrickCommander-%d.json"%int(Time.get_unix_time_from_system())
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(vault.archive().to_utf8_buffer(),filename,"application/json")
		return
	var fd:=FileDialog.new()
	fd.use_native_dialog=true
	fd.title=words.text("backup.export")
	fd.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	fd.access=FileDialog.ACCESS_FILESYSTEM
	if not OS.has_feature("android"): fd.filters=PackedStringArray(["*.json"])
	add_child(fd)
	fd.current_file=filename
	fd.file_selected.connect(func(path):
		var out:=FileAccess.open(path,FileAccess.WRITE)
		if out:
			out.store_string(vault.archive())
			out.close()
			toast(words.text("backup.done"))
		else: toast(words.text("backup.write_failed"))
		fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(.8)

func import_work():
	var fd:=FileDialog.new()
	fd.access=FileDialog.ACCESS_FILESYSTEM
	fd.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	fd.use_native_dialog=true
	fd.title=words.text("backup.pick")
	if not OS.has_feature("android"): fd.filters=PackedStringArray(["*.json"])
	add_child(fd)
	fd.file_selected.connect(func(path):
		fd.queue_free()
		var file:=FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length()>128*1024*1024: toast(words.text("backup.open_failed")); return
		var family:=Storage.read_family(file.get_as_text())
		if family.is_empty(): toast(words.text("backup.invalid"));return
		family_center.import_choices(family))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(.8)

func _import_family(family:Dictionary):
	if not vault.import_family(family):
		toast(words.text("backup.failed"))
		return
	data=vault.profile().work
	current=""
	_editors.clear()
	home()
	toast(words.text("backup.moved"))

func _copy_work(work:Dictionary):
	vault.checkpoint("导入前")
	vault.profile().work=work.duplicate(true)
	data=vault.profile().work
	_open_work()
	toast(words.text("backup.imported"))

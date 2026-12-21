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
const MARK=preload("res://assets/mark.svg")
var app_name:String=ProjectSettings.get_setting("application/config/name")
var data:Dictionary
var vault:=Storage.new()
var updates:Updates
var update_box:VBoxContainer
var update_dot:Panel
var page:Control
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
var notice_timer:Timer
var saver:Timer
var save_error:=false
var chime:AudioStreamPlayer
var left_handed:bool:
	get: return vault.store.mirror

func _ready():
	theme=Theme.new()
	theme.default_font=preload("res://assets/sans.otf")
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
		var notice := popup("存档保护")
		var reason := "存档来自更高版本，请用对应版本打开。" if vault.state == Storage.LoadState.NEWER else "存档和备份无法读取，请保留原文件。"
		notice.add_child(UI.label(reason, 20, UI.NAVY))
		notice.add_child(UI.label("本次仅可临时游玩，退出前请手动导出新作品。", 18, UI.NAVY))
		notice.add_child(UI.btn("临时游玩", close_dialog, "primary"))
	elif vault.recovered: toast("已从上一份完整存档恢复")
	if OS.has_feature("editor") or OS.has_feature("debug"):
		for opt in OS.get_cmdline_user_args():
			if opt in Nav.TITLES: go(opt)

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

func _header():
	_clear(bar)
	update_dot=null
	_header_page=page
	_in_round=page.has_method("round_active") and page.round_active()
	var row:=UI.hbox(15)
	bar.add_child(row)
	row.add_child(_margin(30))
	if current=="studio":
		var logo:=UI.btn(app_name,Callable(),"flat",28)
		logo.icon=MARK
		logo.mouse_filter=MOUSE_FILTER_IGNORE
		logo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo.add_theme_color_override("icon_normal_color",Color.WHITE)
		logo.add_theme_constant_override("icon_max_width",56)
		_top_button(row,logo,app_name,220)
	else:
		_top_button(row,UI.action("back",_back,"返回","soft",26,20),"返回",111)
		if not _in_round:
			_top_button(row,UI.action("home",home,"首页","soft",23,20),"首页",111)
		row.add_child(_margin(4))
		row.add_child(UI.label(app_name if Nav.GROUPS.has(current) else Nav.TITLES[current],25,"193b62",true))
	if _in_round: return
	row.add_child(UI.spacer())
	_top_button(row,UI.action("folder",show_library,"作品库","soft",25,20),"作品库",138)
	var profile:=UI.action("down",show_family,vault.profile().name,"flat",21,19)
	profile.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_top_button(row,profile,"家庭档案与设置",203)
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

func _open(tab:String,car:="",state:Dictionary={},task:=-1):
	close_dialog()
	_hide_notice()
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
	if task>=0:
		if not data.world.has("tiles"): data.world=Sim.create_map()
		data.world.mode=task
	var screen=load(Nav.SCRIPTS.get(tab,"res://app/navigation/island_menu.gd"))
	page=screen.new()
	page.name=tab.capitalize()
	body.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if Nav.GROUPS.has(tab) or tab in ["map","battle"]: page.setup(self,tab)
	elif tab=="lab": page.setup(self,car)
	else: page.setup(self)
	if not state.is_empty() and page.has_method("restore_nav"): page.restore_nav(state)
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
		"battle": recent.mode=int(data.world.mode)
		"lab": recent.car=_trial_car
		"armor","campaign":
			if page.has_method("nav_state"): recent.options=page.nav_state()

func recent_card()->Dictionary:
	var recent:=Nav.last_activity(vault.profile())
	if recent.is_empty():
		return {"tab":"build","picture":"lab","title":Nav.TITLES.build,"caption":"新手推荐   ·   "+data.title,"action":"开始拼装"}
	var tab:String=recent.tab
	var edit:bool=tab in Nav.GROUPS.create
	var detail:String=data.title if edit else ""
	match tab:
		"lab": detail=recent.get("car","") if recent.get("car","")!="" else data.title
		"battle":
			var mode:=int(recent.get("mode",-1))
			if mode>=0 and mode<Sim.MODES.size(): detail=Sim.MODES[mode]
		"armor":
			var options:Dictionary=recent.get("options",{})
			var count:=6+3*clampi(int(options.get("force",1)),0,2)
			detail=ArmorFields.NAMES[clampi(int(options.get("field",0)),0,ArmorFields.NAMES.size()-1)]+"  ·  %d 对 %d"%[count,count]
		"campaign":
			var chapter:=int(recent.get("options",{}).get("chapter",-1))
			if chapter>=0 and chapter<Fields.NAMES.size(): detail=Fields.NAMES[chapter]
	var caption:="上次在做" if edit else "上次在玩"
	if detail!="": caption+="   ·   "+detail
	return {"tab":tab,"title":Nav.TITLES[tab],"caption":caption,"action":"继续编辑" if edit else "再玩一次"}

func open_recent():
	var recent:=Nav.last_activity(vault.profile())
	var tab:String=recent.get("tab","build")
	var car:String=recent.get("car","") if tab=="lab" else ""
	var task:=int(recent.get("mode",-1)) if tab=="battle" else -1
	if tab=="battle" and (task<0 or task>=Sim.MODES.size() or not data.world.has("tiles")):
		go("custom")
	elif tab=="lab" and car!="" and not Bricks.presets().has(car):
		go("experiments")
	elif tab=="range":
		open_range(recent.get("weapon",""))
	else:
		_history.append(_frame())
		_open(tab,car,recent.get("options",{}) if tab in ["armor","campaign"] else {},task)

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
	assert(section in ["bridges", "seek_map", "campaign"])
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
		if not save_error: toast("存档未写入，请检查设备剩余空间")
		save_error=true
	else: save_error=false

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_instance_valid(saver) and not saver.is_stopped():
		flush()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_cancel"): _back()

func _back():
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
	x.tooltip_text="关闭"
	x.custom_minimum_size=Vector2(50,50)
	h.add_child(x)
	return v

func home():
	go("studio")

func earn(tab:String):
	if vault.store.is_empty(): return
	var profile:=vault.profile()
	if not profile.has("badges"): profile.badges={}
	if profile.badges.get(tab,false): return
	profile.badges[tab]=true
	save()

func text_prompt(title:String,initial:String,callback:Callable,limit:=16):
	var v:=popup(title,540)
	var edit:=LineEdit.new()
	edit.text=initial
	edit.max_length=limit
	edit.custom_minimum_size.y=58
	v.add_child(edit)
	var act:=func():
		var text:=edit.text.strip_edges()
		if text.is_empty(): toast("先写个名字吧");return
		close_dialog()
		callback.call(text)
	var b:=UI.btn("确定",act,"primary")
	b.custom_minimum_size.y=52
	v.add_child(b)
	edit.text_submitted.connect(func(_x): act.call())
	edit.grab_focus()
	edit.select_all()

func show_family():
	family_center.family()

func show_settings():
	var v:=popup("家长设置",650)
	dialog_back=show_family
	var h:=UI.hbox()
	v.add_child(h)
	var left:=UI.btn("工坊零件栏在"+("右侧" if left_handed else "左侧"),func():
		vault.store.mirror=not left_handed
		if current in ["build","lab"]: _open(current,_trial_car,_frame().state)
		save()
		show_settings(),"soft")
	left.custom_minimum_size=Vector2(291,60)
	h.add_child(left)
	var sound:=UI.action("sound",func(): vault.store.sound=not vault.store.sound;save();show_settings(),"音效"+("开" if vault.store.sound else "关"),"soft")
	sound.size_flags_horizontal=SIZE_EXPAND_FILL
	h.add_child(sound)
	var row:=UI.hbox(10)
	v.add_child(row)
	row.add_child(UI.label("当前版本  "+Updates.version(),18,"526e8a",true))
	row.add_child(UI.spacer())
	if updates.supported():
		var auto:=UI.action("ok" if Updates.enabled(vault.store) else "minus",_toggle_updates,
			"自动检查已开" if Updates.enabled(vault.store) else "自动检查已关","soft",20,17)
		auto.custom_minimum_size=Vector2(150,50)
		row.add_child(auto)
		var button:=UI.action("rotate",check_update,"检查更新" if updates.available.is_empty() else "查看新版","primary",22,18)
		button.custom_minimum_size=Vector2(150,50)
		row.add_child(button)
		v.add_child(UI.label("开启后每天首次启动时检查一次。作品和档案只保存在本机。",16,"607790"))
	else:
		row.add_child(UI.label("离线运行  ·  作品和档案只保存在本机",17,"527092"))
	v.add_child(UI.btn("开源许可与署名",credits,"flat",18))
	if not OS.has_feature("web"):
		var leave:=UI.btn("保存并退出",_save_quit,"soft")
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
	var v:=popup("检查更新",660)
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
	title.add_child(UI.label("当前版本  "+Updates.version(),17,"58728c"))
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
	update_box.add_child(UI.label("正在检查新版本…",20,UI.BLUE,true))
	var progress:=ProgressBar.new()
	progress.indeterminate=true
	progress.show_percentage=false
	progress.custom_minimum_size.y=8
	progress.add_theme_stylebox_override("background",UI.box("e7effc",4))
	progress.add_theme_stylebox_override("fill",UI.box(UI.BLUE,4))
	update_box.add_child(progress)
	var cancel:=UI.btn("取消",show_settings,"soft")
	cancel.custom_minimum_size.y=52
	update_box.add_child(cancel)
	updates.check()

func _update_result(release:Dictionary,problem:String):
	if not updates.supported(): return
	var newer:=Updates.is_newer(release,Updates.version_code())
	if is_instance_valid(update_dot): update_dot.visible=not updates.available.is_empty()
	if not is_instance_valid(update_box):
		if newer and not is_instance_valid(dialog) and current=="studio":
			toast("发现新版本 "+release.versionName+"，请点右上角头像进入家长设置")
		return
	_clear(update_box)
	var card:=UI.panel("fff4e6" if not problem.is_empty() else "edf5ff",18,16)
	update_box.add_child(card)
	var info:=UI.vbox(8)
	card.add_child(info)
	var buttons:=UI.hbox(12)
	update_box.add_child(buttons)
	if not problem.is_empty():
		info.add_child(UI.label("暂时无法检查更新",23,"a34c11",true))
		info.add_child(UI.label(problem+"  仍可离线玩。",18))
		buttons.add_child(UI.btn("返回设置",show_settings,"soft"))
		buttons.add_child(UI.action("rotate",_start_check,"重新检查","primary"))
	elif newer:
		info.add_child(UI.label("发现新版本  "+release.versionName,24,UI.BLUE,true))
		var notes:=UI.label(release.notes,19)
		notes.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		notes.custom_minimum_size.x=540
		info.add_child(notes)
		info.add_child(UI.label("已验证发布签名   ·   安卓安装包  %.1f MB"%(release["size"]/1000000.0),16,"58728c"))
		var guide:=UI.label("请家长在浏览器中下载并打开安装包，按提示选择「更新」。\n保留旧版直接安装，以免丢失作品。",18)
		update_box.add_child(guide)
		update_box.move_child(buttons,-1)
		buttons.add_child(UI.btn("稍后再说",close_dialog,"soft"))
		buttons.add_child(UI.btn("重新检查",_start_check,"flat",18))
		buttons.add_child(UI.btn("在浏览器中下载",_download_update,"primary"))
	else:
		if release.versionCode==Updates.version_code():
			info.add_child(UI.label("已是最新版本",23,"14755f",true))
		else:
			info.add_child(UI.label("当前版本比已发布的版本更新",23,"14755f",true))
		info.add_child(UI.label("已检查更新，无需下载。",18))
		buttons.add_child(UI.btn("返回设置",show_settings,"soft"))
		buttons.add_child(UI.btn("继续玩",close_dialog,"primary"))
	for b in buttons.get_children():
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.custom_minimum_size.y=54

func _download_update():
	var url:=updates.download_url()
	if url.is_empty(): return
	flush()
	if save_error: return
	if OS.shell_open(url)!=OK:
		toast("无法打开浏览器，请检查平板的浏览器设置")
	else:
		close_dialog()

func credits():
	var v:=popup("开源许可与署名",870)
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
	toast("你好，"+vault.profile().name)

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
	toast("副本已打开，之前的进度也已存入作品库")

func checkpoint(done:=Callable()):
	text_prompt("保存作品和地图",data.title,func(s):
		data.title=s
		vault.checkpoint()
		flush()
		if current=="build": page.refresh_title()
		if current=="studio": go("studio")
		if not save_error:
			if done.is_valid(): done.call()
			toast("仅本次可用，请导出备份" if vault.read_only else "已保存到作品库"))

func templates():
	var v:=popup("新建作品")
	var h:=v.get_child(0)
	var blank:=UI.action("plus",new_work.bind("空白底板",[]),"空白底板","primary")
	h.add_child(blank)
	h.move_child(blank,-2)
	v.add_child(UI.label("点选模型开始改装，原作品会自动存入作品库。前两排的车辆都能开动。",18,"526e8a"))
	Catalog.models(v,new_work)

func new_work(title:String,parts:Array):
	vault.checkpoint("新建前")
	data.parts=parts.duplicate(true)
	data.title="我的新作品" if parts.is_empty() else title
	_open_work()

func backup():
	flush()
	var filename:="BrickIslandCommunity-%d.json"%int(Time.get_unix_time_from_system())
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(vault.archive().to_utf8_buffer(),filename,"application/json")
		return
	var fd:=FileDialog.new()
	fd.use_native_dialog=true
	fd.title="导出全部家庭档案"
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
			toast("已导出全部家庭档案")
		else: toast("这个位置无法保存，请换一个文件夹")
		fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(.8)

func import_work():
	var fd:=FileDialog.new()
	fd.access=FileDialog.ACCESS_FILESYSTEM
	fd.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	fd.use_native_dialog=true
	fd.title="从家庭备份复制作品"
	if not OS.has_feature("android"): fd.filters=PackedStringArray(["*.json"])
	add_child(fd)
	fd.file_selected.connect(func(path):
		fd.queue_free()
		var file:=FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length()>128*1024*1024: toast("文件无法打开或过大"); return
		var options:=Storage.unpack(file.get_as_text())
		if options.is_empty(): toast("备份文件损坏或版本不兼容");return
		_import_choices(options))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(.8)

func _import_choices(options:Array):
	var v:=popup("从备份复制一个作品",790)
	dialog_back=family_center.manage
	v.add_child(UI.label("选择作品后会先保存当前进度，其他家庭档案保持原样。",18,"527092"))
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(730,400)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list:=UI.vbox(8)
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	for entry in options:
		var choose:=UI.btn(entry.label,_copy_work.bind(entry.work),"soft",18)
		choose.clip_text=true
		choose.custom_minimum_size.y=55
		list.add_child(choose)

func _copy_work(work:Dictionary):
	vault.checkpoint("导入前")
	vault.profile().work=work.duplicate(true)
	data=vault.profile().work
	_open_work()
	toast("已导入副本，之前的进度在作品库里")

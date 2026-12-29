extends Control
## In-game Chinese block editor, a bounded VM, and a step-by-step rehearsal.
const UI = preload("res://shared/ui/ui.gd")
const VM = preload("res://core/programming/code_vm.gd")
const Weapons = preload("res://core/weapons/weapons.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const Tile = preload("res://features/programming/code_tile.gd")
const Stage = preload("res://features/programming/code_stage.gd")
const MUTED = "607590"
const HINTS = [
	"点一下白色参数就能改数值。\n负数让小车后退或向左转。",
	"左右电机可以分别调速。\n武器模式和瞄准顺序用于推演。",
	"先在人物工坊编好动作，\n再选「自定义」就能播放。",
	"把积木拖进缩进处。条件\n不满足时会执行「否则」。",
	"距离按小车朝向计算。\n蓝、白、黄三色地面可感应。",
	"A 和 B 是两个变量。\n列表按最后加入的顺序取出。",
	"广播会运行同名消息页。\n调用模块时可以传一个数。",
	"秒数从开局算起，总分为双方\n分数之和。进入推演看效果。"
]
const TAB_NAMES = ["主程序","消息 A","消息 B","模块 1","模块 2"]
const DESCRIPTIONS = ["小车走一圈正方形，记录转弯次数。","广播消息，让人物走路、跳跃和跳舞。","小车靠近边界时自动停下。","给模块传入不同边长，拼出长方形。","设置水晶目标、时长、路线和间隔。","启用装好的武器，推演时优先瞄准领跑者。","开局 5 秒下雨，双方总分到 1 时蓝队增援。","从空白的「当游戏开始」搭起。"]

var host
var program:Dictionary
var tab := 0
var category := 0
var selected := -1
var history := []
var future := []
var library_grid:GridContainer
var library:VBoxContainer
var help_text:Label
var library_scroll:ScrollContainer
var center_scroll:ScrollContainer
var canvas:VBoxContainer
var insert_marker:Panel
var slot_buttons := []
var track_buttons := []
var tiles := []
var undo:Button
var redo:Button
var delete_btn:Button
var copy_btn:Button
var edit_btn:Button
var pick_label:Label
var stage:Stage
var monitor:Array = []
var equipped:Array[String] = []
var has_weapon_blocks := false
var state_label:Label
var status:Label
var play_btn:Button
var example_btn:Button

var pending_tile:Tile
var start_at:Vector2
var on_parameter := false
var ghost:Tile
var insert_at := -1
var scroll_palette := false
var origin_scroll := 0
var marker_y := 0.0

var frames := []
var index := -1
var playing := false
var repeated_action:=false
var timer := 0.0
var start_tab := 0
var finished := false

static func rules(raw:Dictionary)->Dictionary:
	return VM.evaluate(raw)

func setup(parent_host) -> void:
	host = parent_host
	program = VM.normalize(host.data.program)
	equipped = Weapons.equipped(host.data.parts)
	var edge := MarginContainer.new()
	add_child(edge)
	edge.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		edge.add_theme_constant_override("margin_"+side, 20 if side!="top" else 10)
	var panels := UI.hbox(16)
	edge.add_child(panels)
	_build_palette(panels)
	_build_center(panels)
	_build_player(panels)
	_set_category(0)
	_paint_script()
	_refresh_info()
	insert_marker = Panel.new()
	insert_marker.add_theme_stylebox_override("panel",UI.box("FF6B22",4))
	insert_marker.mouse_filter = MOUSE_FILTER_IGNORE
	insert_marker.hide()
	add_child(insert_marker)

func _pane(root:Container, w:int, pad:int=16)->VBoxContainer:
	var panel := UI.panel("FFFFFF",pad)
	if w==0: panel.size_flags_horizontal = SIZE_EXPAND_FILL
	else: panel.custom_minimum_size.x = w
	root.add_child(panel)
	var inner := UI.vbox(12)
	panel.add_child(inner)
	return inner

func _heading(t:String, icon_name:String) -> HBoxContainer:
	var row := UI.hbox(9)
	var ic := TextureRect.new()
	ic.texture = UI.icon(icon_name,25)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.modulate = Color("2867F6")
	row.add_child(ic)
	row.add_child(UI.label(t,23,"213453",true))
	row.add_child(UI.spacer())
	row.custom_minimum_size.y = 44
	return row

func _card(color:String, radius:int=13, pad:int=10)->PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UI.pad(UI.box(color,radius),pad))
	return panel

func _scroll()->ScrollContainer:
	var c := ScrollContainer.new()
	c.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.scroll_deadzone = 12
	return c

func _build_palette(panels:Container):
	var col := _pane(panels,320)
	var heading := _heading("指令库","layers")
	heading.add_child(UI.label("点击或拖入",16,MUTED))
	col.add_child(heading)
	library_grid = GridContainer.new()
	library_grid.columns = 4
	library_grid.add_theme_constant_override("h_separation",6)
	library_grid.add_theme_constant_override("v_separation",7)
	col.add_child(library_grid)
	for i in VM.CATEGORIES.size():
		var b := UI.btn(VM.CATEGORIES[i],_set_category.bind(i),"flat",18)
		b.custom_minimum_size = Vector2(65,44)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		library_grid.add_child(b)
		slot_buttons.append(b)
	library_scroll = _scroll()
	col.add_child(library_scroll)
	library = UI.vbox(10)
	library.size_flags_horizontal = SIZE_EXPAND_FILL
	library_scroll.add_child(library)
	var tip := _card("EDF5FF",14,13)
	col.add_child(tip)
	help_text = UI.label("",17,"42628D")
	tip.add_child(help_text)

func _build_center(panels:Container):
	var col := _pane(panels,0,16)
	var title := _heading("编程板","code")
	col.add_child(title)
	example_btn = UI.action("folder",_templates,"范例与收藏","soft",19,17)
	title.add_child(example_btn)
	undo = UI.action("undo",_restore.bind(false))
	redo = UI.action("redo",_restore.bind(true))
	for button in [undo,redo]:
		button.custom_minimum_size = Vector2(45,44)
		title.add_child(button)
	var bar := UI.hbox(5)
	col.add_child(bar)
	for i in TAB_NAMES.size():
		var button := UI.btn(TAB_NAMES[i],_switch.bind(i),"flat",18)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 44
		bar.add_child(button)
		track_buttons.append(button)
	var well := _card("F0F5FC",16,0)
	well.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(well)
	var dot_field := Control.new()
	dot_field.mouse_filter = MOUSE_FILTER_IGNORE
	well.add_child(dot_field)
	dot_field.draw.connect(_dots.bind(dot_field))
	center_scroll = _scroll()
	well.add_child(center_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:
		pad.add_theme_constant_override("margin_"+side,18 if side!="left" else 28)
	center_scroll.add_child(pad)
	canvas = UI.vbox(0)
	canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_child(canvas)
	var tools := UI.hbox(6)
	col.add_child(tools)
	pick_label = UI.label("",16,MUTED)
	pick_label.clip_text = true
	pick_label.size_flags_horizontal = SIZE_EXPAND_FILL
	tools.add_child(pick_label)
	edit_btn = UI.action("pencil",_parameter,"参数","soft",19,17)
	copy_btn = UI.action("copy",_copy_selection,"复制","soft",19,17)
	delete_btn = UI.action("delete",_remove_selection,"删除","soft",19,17)
	for button in [edit_btn,copy_btn,delete_btn]:
		button.custom_minimum_size.y = 46
		tools.add_child(button)

func _dots(field:Control):
	for x in range(14,int(field.size.x)-7,22):
		for y in range(14,int(field.size.y)-7,22):
			field.draw_circle(Vector2(x,y),1.4,Color("CCDBEE"))

func _build_player(panels:Container):
	var col := _pane(panels,404)
	var title := _heading("运行预览","eye")
	state_label = UI.label("准备就绪",16,"258870",true)
	title.add_child(state_label)
	col.add_child(title)
	var stage_card := _card("D5EEFA",16,6)
	stage_card.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(stage_card)
	stage = Stage.new()
	stage_card.add_child(stage)
	stage.setup(host)
	var camera_btn := UI.action("search",Callable(),"全景","white",18,16)
	camera_btn.tooltip_text = "切换全景、小车、人物镜头"
	camera_btn.size_flags_horizontal=SIZE_SHRINK_BEGIN
	camera_btn.size_flags_vertical=SIZE_SHRINK_BEGIN
	camera_btn.custom_minimum_size.y=40
	camera_btn.pressed.connect(func(): camera_btn.text = stage.cycle_view())
	stage_card.add_child(camera_btn)
	var controls := UI.hbox(9)
	col.add_child(controls)
	play_btn = UI.action("play",_play,"运行","orange",20,20)
	play_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	var step := UI.action("next",_step,"单步","soft",20,18)
	var reset := UI.action("rotate",_reset,"复位","soft",20,18)
	for b in [play_btn,step,reset]:
		b.custom_minimum_size.y = 49
		controls.add_child(b)
	status = UI.label("",17,"415571")
	status.clip_text = true
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(status)
	var info := _card("F0F5FC",14,13)
	col.add_child(info)
	var grid := UI.vbox(8)
	info.add_child(grid)
	for i in 6:
		var line := UI.hbox()
		grid.add_child(line)
		line.add_child(UI.label(["变量","电机","感知","动作","关卡","武器"][i],17,"57708E"))
		line.add_child(UI.spacer())
		var data := UI.label("",17,"213453",true)
		line.add_child(data)
		monitor.append(data)
	var links := UI.hbox(10)
	col.add_child(links)
	for pair in [["lab","去试车"],["battle","去推演"]]:
		var b := UI.action(pair[0],_go.bind(pair[0]),pair[1],"soft",21,18)
		b.custom_minimum_size.y=46
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		links.add_child(b)

func _go(destination:String):
	var issue = rules(program).error
	if issue!="":
		host.toast(issue)
		return
	host.go("custom" if destination=="battle" else destination)

func nav_state()->Dictionary:
	return {"category":category,"script_hash":hash(program),"tab":tab,"selected":selected,"undo":history,"redo":future,
		"palette_y":library_scroll.scroll_vertical,"script_y":center_scroll.scroll_vertical}

func restore_nav(state:Dictionary):
	_set_category(int(state.category))
	if not state.has("tab") or state.script_hash!=hash(program): return
	tab=state.tab
	selected=clampi(state.selected,-2,_current().size()-1)
	history=state.undo
	future=state.redo
	_paint_script()
	library_scroll.set_deferred("scroll_vertical",state.palette_y)
	center_scroll.set_deferred("scroll_vertical",state.script_y)

func cancel_tool()->bool:
	if is_instance_valid(pending_tile):
		pending_tile=null
		if is_instance_valid(ghost):
			ghost.queue_free()
			ghost=null
		insert_marker.hide()
		return true
	if playing:
		_play()
		return true
	return false

func _clear(c:Node):
	for item in c.get_children():
		c.remove_child(item)
		item.queue_free()

func _set_category(i:int):
	category = i
	_clear(library)
	library_scroll.scroll_vertical = 0
	help_text.text = HINTS[i]
	for j in slot_buttons.size():
		var button:Button = slot_buttons[j]
		var ink := Color(VM.COLORS[j])
		var bg := ink if i==j else ink.lightened(0.89)
		for prop in ["normal","pressed","hover"]:
			button.add_theme_stylebox_override(prop,UI.box((bg if prop=="normal" else bg.darkened(0.06)).to_html(),12))
		for prop in ["font_color","font_hover_color","font_pressed_color"]:
			button.add_theme_color_override(prop,Color.WHITE if i==j else ink.darkened(0.1))
	for key in VM.BLOCKS:
		if VM.BLOCKS[key][0] != i or key in ["else","end"]: continue
		library.add_child(Tile.new().prepare(self,VM.block(key),-1,252))

func _current() -> Array:
	return program[VM.SCRIPTS[tab]]

func _paint_script():
	_clear(canvas)
	tiles.clear()
	for i in track_buttons.size():
		UI.skin(track_buttons[i],"primary" if tab==i else "flat",17)
	var head:Tile = Tile.new().prepare(self,["header",VM.HEADERS[tab]],-2,304)
	head.size_flags_horizontal = SIZE_SHRINK_BEGIN
	canvas.add_child(head)
	var indentation := 0
	var rows := _current()
	for i in rows.size():
		var op:String = rows[i][0]
		if op in ["else","end"]: indentation = maxi(0,indentation-1)
		var tile:Tile = Tile.new().prepare(self,rows[i],i,337,mini(indentation,7))
		tile.custom_minimum_size.x += tile.indent*23
		tile.size_flags_horizontal = SIZE_SHRINK_BEGIN
		canvas.add_child(tile)
		tiles.append(tile)
		if VM.opens(op) or op=="else": indentation += 1
	var space := Control.new()
	space.custom_minimum_size.y = 13
	space.mouse_filter = MOUSE_FILTER_IGNORE
	canvas.add_child(space)
	var append := UI.action("plus",_pick.bind(-1),"在末尾添加指令","flat",18,17)
	append.size_flags_horizontal = SIZE_SHRINK_BEGIN
	append.custom_minimum_size.y = 42
	canvas.add_child(append)
	_indicate()

func _pick(n:int):
	if playing or index>=0:
		_reset(false)
	selected = n
	_indicate()
	if n == -1: host.toast("点一下左边的积木，添加到末尾")

func _switch(i:int):
	_reset(false)
	tab = i
	selected = -1
	center_scroll.scroll_vertical = 0
	_paint_script()

func _indicate():
	var line = frames[index] if index>=0 and index<frames.size() else {}
	for t in tiles:
		t.active = not line.is_empty() and VM.SCRIPTS[tab] == line.script_name and t.source == line.index
		t.selected = t.source == selected and line.is_empty()
		t.queue_redraw()
	var has_row := selected>=0 and selected<_current().size()
	var op:String = _current()[selected][0] if has_row else ""
	var movable:bool = has_row and not op in ["end","else"]
	edit_btn.disabled = not movable or VM.BLOCKS[op].size()<3
	copy_btn.disabled = not movable
	delete_btn.disabled = not movable
	undo.disabled = history.is_empty()
	redo.disabled = future.is_empty()
	if has_row:
		pick_label.text = "将在第 %d 行之后插入" % [selected+1]
	else:
		pick_label.text = "拖动排序 · 点白色参数修改"
	if not line.is_empty():
		pick_label.text = "正在查看  %s · 第 %d 行" % [TAB_NAMES[tab],line.index+1]

# Native Android touches are delivered as emulated primary mouse gestures.
# Keep the ghost in screen space to avoid clipping at scroll boundaries.
func grab_tile(tile:Tile, point:Vector2):
	if playing: _play()
	if tile.source==-2:
		_switch(tab)
		selected = -2
		pick_label.text = "将在第一行插入"
		return
	pending_tile = tile
	start_at = tile.global_position+point
	var test := tile.field
	test.position.x += tile.indent*23
	if tile.row.size()>2: test.size.x+=145
	on_parameter = test.has_point(point) and tile.source>=0
	scroll_palette = false
	origin_scroll = library_scroll.scroll_vertical

func needs_resume()->bool:
	return playing

func release_input():
	if is_instance_valid(pending_tile):cancel_tool()

func _input(event):
	if not is_instance_valid(pending_tile): return
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.canceled:
		release_input()
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var delta:Vector2 = event.position-start_at
		if not ghost and not scroll_palette and delta.length()>10:
			if pending_tile.library and absf(delta.y)>absf(delta.x)*1.8:
				scroll_palette = true
			elif pending_tile.row[0] not in ["end","else"]:
				ghost = Tile.new().prepare(null,pending_tile.row,-1,279)
				ghost.mouse_filter = MOUSE_FILTER_IGNORE
				ghost.modulate.a = 0.85
				add_child(ghost)
		if scroll_palette:
			library_scroll.scroll_vertical = origin_scroll - int(delta.y)
		elif ghost:
			_show_insertion(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		var tile := pending_tile
		pending_tile = null
		if ghost:
			_show_insertion(event.position)
			ghost.queue_free()
			ghost = null
			insert_marker.hide()
			if insert_at >= 0:
				if tile.library: _add(tile.row,insert_at)
				else: _move(tile.source,insert_at)
		elif not scroll_palette and (event.position-start_at).length()<14:
			if tile.library:
				_add(tile.row,_after())
			else:
				_pick(tile.source)
				if on_parameter: _parameter()
		get_viewport().set_input_as_handled()

func _after()->int:
	if selected==-2: return 0
	return _current().size() if selected<0 else selected+1

func _show_insertion(pos:Vector2):
	ghost.global_position = pos-Vector2(124,30)
	var area := center_scroll.get_global_rect()
	insert_at = -1
	insert_marker.hide()
	if not area.has_point(pos): return
	insert_at = 0
	for tile in tiles:
		if tile.global_position.y+tile.size.y*0.5 > pos.y: break
		insert_at += 1
	marker_y = canvas.get_child(insert_at).get_global_rect().end.y-3
	if marker_y>=area.position.y-4 and marker_y<=area.end.y+4:
		insert_marker.global_position = Vector2(canvas.global_position.x,marker_y)
		insert_marker.size = Vector2(minf(canvas.size.x,460),6)
		insert_marker.show()

func _snapshot()->Array:
	return [program.duplicate(true),tab,selected]

func _before():
	_reset(false)
	history.append(_snapshot())
	if history.size()>50: history.pop_front()
	future.clear()

func _restore(forward:bool):
	_reset(false)
	var stack:Array = future if forward else history
	if stack.is_empty(): return
	(history if forward else future).append(_snapshot())
	var saved:Array = stack.pop_back()
	program = saved[0]
	tab = saved[1]
	selected = saved[2]
	_changed()

func _changed():
	if host.has_method("earn"): host.earn("code")
	host.data.program = program.duplicate(true)
	host.save()
	_paint_script()
	_refresh_info()
	if selected>=0 and selected<tiles.size():
		_reveal.call_deferred(tiles[selected])

func _reveal(node):
	if is_instance_valid(node) and node.is_inside_tree():
		center_scroll.ensure_control_visible(node)

func _room(amount:int)->bool:
	if _current().size()+amount>VM.MAX_LINES:
		host.toast("这个页面已经满了，可以把一些指令放进模块")
		return false
	return true

func _add(row:Array, into:int):
	var extra := []
	if row[0].begins_with("if_"): extra.append(["else",0])
	if VM.opens(row[0]): extra.append(["end",0])
	if not _room(1+extra.size()): return
	_before()
	var rows := _current()
	rows.insert(into,row.duplicate())
	for i in extra.size(): rows.insert(into+i+1,extra[i])
	selected = into
	_changed()

func _end_of(which:int)->int:
	var rows := _current()
	if not VM.opens(rows[which][0]): return which+1
	var level := 0
	for i in range(which,rows.size()):
		if VM.opens(rows[i][0]): level+=1
		if rows[i][0]=="end": level-=1
		if level==0: return i+1
	return rows.size()

func _move(which:int, into:int):
	var tail := _end_of(which)
	if into>=which and into<=tail: return
	_before()
	var rows := _current()
	var group := rows.slice(which,tail)
	for i in group.size(): rows.remove_at(which)
	if into>which: into -= group.size()
	for i in group.size(): rows.insert(into+i,group[i])
	selected = into
	_changed()

func _copy_selection():
	var tail := _end_of(selected)
	var rows := _current()
	var group := rows.slice(selected,tail,1,true)
	if not _room(group.size()): return
	_before()
	for i in group.size(): rows.insert(tail+i,group[i])
	selected = tail
	_changed()

func _remove_selection():
	_before()
	var rows := _current()
	var length := _end_of(selected)-selected
	for i in length: rows.remove_at(selected)
	selected -= 1
	_changed()

func _parameter():
	if selected<0 or selected>=_current().size(): return
	var row:Array = _current()[selected]
	var op:String = row[0]
	var def:Array = VM.BLOCKS[op]
	if def.size()<3: return
	var operation:String = {"at":"开局经过的秒数","score":"双方总分达到"}.get(op,def[1])
	var v:VBoxContainer = host.popup("调整指令  /  "+operation,688 if op=="weapon" else 574)
	if VM.OPTIONS.has(op):
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		v.add_child(grid)
		for i in VM.OPTIONS[op].size():
			var b := UI.btn(VM.OPTIONS[op][i],_set_param.bind(i),"primary" if row[1]==i else "soft",20)
			b.custom_minimum_size = Vector2(165,56)
			if op=="aim":
				b.custom_minimum_size.x = 254
			elif op=="weapon":
				b.custom_minimum_size = Vector2(204,76)
				for key in Weapons.SPECS:
					if Weapons.SPECS[key].mode==i:
						b.icon = Bricks.thumb(key)
						b.expand_icon = true
						b.add_theme_constant_override("icon_max_width",72)
						for state in ["normal","hover","pressed","focus"]:
							b.add_theme_color_override("icon_"+state+"_color",Color.WHITE)
			grid.add_child(b)
		if op in ["weapon","aim"]:
			var tip := _card("EDF5FF",14,14)
			v.add_child(tip)
			var text := "推演采用最后一次设置。单选一种炮，已接通的护盾仍会工作。"
			if op=="aim":
				text = "在射程内选目标。选「最近优先」会瞄准离自己最近的对手。选「领跑优先」会瞄准跑在最前面的对手。"
			var note := UI.label(text,18,"42628D")
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tip.add_child(note)
			if op=="weapon":
				var names := PackedStringArray()
				for key in equipped: names.append(Weapons.SPECS[key].name)
				var info := "已接通  "+"、".join(names) if not names.is_empty() else "请在「积木拼装」装上武器，连通电池组。"
				var inventory := UI.label(info,17,"42628D")
				inventory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(inventory)
				for key in Weapons.SPECS:
					if Weapons.SPECS[key].mode==row[1]:
						var practice:=UI.action("battle",_practice.bind(key),"试射"+Weapons.SPECS[key].name,"soft")
						practice.custom_minimum_size.y=52
						v.add_child(practice)
		return
	var range_note := UI.label("范围 %d 到 %d %s" % [def[3],def[4],def[5]],18,MUTED)
	v.add_child(range_note)
	var adjust := UI.hbox(12)
	v.add_child(adjust)
	var slider := HSlider.new()
	slider.min_value=def[3]
	slider.max_value=def[4]
	slider.value=row[1]
	slider.step=1
	slider.custom_minimum_size.y=48
	slider.add_theme_stylebox_override("slider",UI.pad(UI.box("DAE7FB",8),7))
	slider.add_theme_stylebox_override("grabber_area",UI.pad(UI.box(VM.COLORS[def[0]],8),7))
	slider.add_theme_stylebox_override("grabber_area_highlight",UI.pad(UI.box("548AFF",8),7))
	var knob := Image.new()
	knob.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36"><circle cx="18" cy="18" r="14" fill="white" stroke="#2867f6" stroke-width="5"/></svg>',2.0)
	knob.resize(36,36,Image.INTERPOLATE_LANCZOS)
	var knob_texture := ImageTexture.create_from_image(knob)
	for name_ in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(name_,knob_texture)
	var read := UI.label("",35,VM.COLORS[def[0]],true)
	read.size_flags_horizontal = SIZE_EXPAND_FILL
	read.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sync := func(n): read.text = str(int(n))+" "+def[5]
	slider.value_changed.connect(sync)
	sync.call(row[1])
	for offset in [-10,-1,0,1,10]:
		if offset==0:
			adjust.add_child(read)
			continue
		if abs(offset)==10 and def[4]-def[3]<20: continue
		var b := UI.btn("%+d" % offset,_nudge.bind(slider,offset),"soft",21)
		b.custom_minimum_size = Vector2(70,54)
		adjust.add_child(b)
	v.add_child(slider)
	var actions := ButtonGroup.new()
	if row.size()>2:
		v.add_child(UI.label("达到条件时触发一次",18,MUTED))
		var grid := GridContainer.new()
		grid.columns=3
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		v.add_child(grid)
		for i in VM.REACTIONS.size():
			var b := UI.btn(VM.REACTIONS[i],Callable(),"soft",18)
			b.custom_minimum_size = Vector2(165,50)
			b.toggle_mode=true
			b.button_group=actions
			b.set_meta("reaction",i)
			b.toggled.connect(func(on): UI.skin(b,"primary" if on else "soft",18))
			b.button_pressed=i==row[2]
			grid.add_child(b)
	var accept := UI.btn("确认参数",func():
		var choice := actions.get_pressed_button()
		_set_param(int(slider.value),choice.get_meta("reaction") if choice else -1)
	,"primary")
	accept.custom_minimum_size.y=56
	v.add_child(accept)

func _practice(key:String):
	host.open_range(key)
	host.dialog_back=_parameter

func _nudge(slider:Range, offset:int):
	slider.value += offset

func _set_param(n:int,reaction:int=-1):
	host.close_dialog()
	_before()
	_current()[selected][1] = n
	if reaction>=0: _current()[selected][2] = reaction
	_changed()

func _templates():
	if playing: _play()
	var layout:VBoxContainer = host.popup("范例与收藏",708)
	var titles := UI.hbox()
	layout.add_child(titles)
	titles.add_child(UI.label("打开后可用撤销找回原来的程序",17,MUTED))
	titles.add_child(UI.spacer())
	titles.add_child(UI.action("star",_save_as,"收藏当前程序","primary",20,17))
	var list := _scroll()
	list.custom_minimum_size.y = 520
	layout.add_child(list)
	var body := UI.vbox(8)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_child(body)
	for item in host.data.get("code_cards",[]):
		var strip := UI.hbox(10)
		body.add_child(strip)
		var load_item := UI.action("star",_load_template.bind(item.program),item.title,"soft",21)
		load_item.size_flags_horizontal = SIZE_EXPAND_FILL
		load_item.custom_minimum_size.y = 56
		strip.add_child(load_item)
		strip.add_child(UI.action("delete",_delete_card.bind(item),"","soft"))
	var idx := 0
	for title in VM.EXAMPLES:
		var strip := UI.hbox(13)
		body.add_child(strip)
		var b := UI.btn(title,_load_template.bind(VM.EXAMPLES[title]),"soft",19)
		b.custom_minimum_size = Vector2(170,67)
		strip.add_child(b)
		strip.add_child(UI.label(DESCRIPTIONS[idx],17,"516985"))
		idx+=1

func _save_as():
	host.text_prompt("收藏为","我的程序",_favorite)

func _favorite(title:String):
	if not host.data.has("code_cards"):
		host.data.code_cards = []
	host.data.code_cards.push_front({"title":title,"program":program.duplicate(true)})
	host.save()
	host.toast("已收藏程序「"+title+"」")

func _delete_card(card:Dictionary):
	var layout:VBoxContainer = host.popup("移除收藏",500)
	layout.add_child(UI.label("要移除「"+card.title+"」吗？",19))
	layout.add_child(UI.btn("移除",func():
		host.data.code_cards.erase(card)
		host.save()
		_templates()
	,"orange"))

func _load_template(raw:Dictionary):
	host.close_dialog()
	_before()
	program = VM.normalize(raw)
	selected = -1
	tab = 0
	center_scroll.scroll_vertical = 0
	_changed()

func _refresh_info(data:Dictionary={}):
	var values := data
	var invalid := false
	if data.is_empty():
		var vm := VM.new()
		var config := rules(program)
		invalid = config.error!=""
		has_weapon_blocks = program.values().any(func(rows):
			return rows.any(func(row):return row[0] in ["weapon","aim"]))
		values = vm.state.duplicate()
		for key in VM.PREVIEW_RULES:
			values[key]=config[key]
		values.left = 1.0
		values.right = 1.0
		status.text = "点运行，或用单步跟踪每条指令" if not invalid else "程序需要调整，请点运行查看提示"
	else:
		status.text = "%s  ·  %s" % [TAB_NAMES[tab],VM.caption(_current()[data.index])]
	monitor[0].text = "A   %d     B   %d     列表   %d 项" % [values.a,values.b,values.size]
	monitor[1].text = "左 %d%%    右 %d%%    舵机 %d°" % [roundi(values.left*100),roundi(values.right*100),values.servo]
	monitor[2].text = "%s    %d°    前方 %d 格" % [VM.OPTIONS.if_color[values.color],posmod(int(values.angle),360),values.dist]
	monitor[3].text = "%s    移动速度 %d%%" % [values.action,roundi(values.pace*100)]
	monitor[4].text = "%d 颗    %d 秒    %s" % [values.goal,values.time,VM.OPTIONS.route[values.route]]
	_update_weapons(values,invalid)

func _update_weapons(values:Dictionary,invalid:bool):
	var mode:int = values.weapon
	var line:Label = monitor[5]
	line.text = Weapons.MODES[mode]
	if mode<4: line.text += "    "+Weapons.AIM[values.aim]
	if equipped.is_empty() and not has_weapon_blocks: line.text = "未装备"
	var active := equipped.filter(func(key):return Weapons.enabled(key,mode))
	var missing := active.is_empty() and mode!=5
	var shield_only := active==["shield_emitter"] and mode in [1,2,3]
	var warn := has_weapon_blocks and not invalid and (missing or shield_only)
	line.add_theme_color_override("font_color",Color("AB5717" if warn else "213453"))
	if invalid or not has_weapon_blocks: return
	if values.has("op") and values.op not in ["weapon","aim"]: return
	if missing:
		status.text = "先在积木拼装装上武器并连通电池组" if equipped.is_empty() else "所选武器未接通，换个模式试试"
	elif shield_only:
		status.text = "所选炮未接通，只有护盾工作"
	elif mode==5:
		status.text = "推演时关闭已装武器和护盾"
	else:
		var names := active.map(func(key):return Weapons.SPECS[key].short)
		status.text = "推演时启用  "+"、".join(names)

func _play():
	if playing:
		playing = false
		stage.pause(true)
		_show_state()
		return
	if index<0 or finished:
		if not _begin(): return
	playing = true
	stage.pause(false)
	if index<0 or timer<=0: _advance()
	_show_state()

func _step():
	playing = false
	if index<0 or finished:
		if not _begin(): return
	timer = 0
	_advance()
	_show_state()

func _begin()->bool:
	var vm := VM.new()
	var result := vm.run(program,true)
	if result.error!="":
		host.toast(result.error)
		return false
	if vm.trace.is_empty():
		host.toast("主程序还是空的，先添加一块指令")
		return false
	frames = vm.trace
	repeated_action=vm.repeated_action
	start_tab = tab
	stage.reset()
	selected = -1
	index = -1
	finished = false
	return true

func _advance():
	if index+1>=frames.size():
		playing = false
		finished = true
		if repeated_action and host.has_method("earn"):host.earn("loop")
		_show_state()
		return
	index += 1
	var data:Dictionary = frames[index]
	if VM.SCRIPTS[tab]!=data.script_name:
		tab = VM.SCRIPTS.find(data.script_name)
		_paint_script()
	_indicate()
	_reveal.call_deferred(tiles[data.index])
	_refresh_info(data)
	match data.op:
		"wait": timer = float(data.n)
		"act": timer = 1.0
		"move","turn","walk","face","move_arg","home": timer = 0.64/maxf(data.pace,0.25)
		"end","else": timer = 0.22
		_: timer = 0.44
	if not playing: timer = 0
	stage.show_frame(data,maxf(minf(timer*0.86,1.3),0.12))
	_show_state()

func _show_state():
	play_btn.icon = null if playing else UI.icon("play",20)
	if finished:
		state_label.text = "完成  ·  共 %d 步" % frames.size()
		play_btn.text = "再运行"
	elif index>=0:
		state_label.text = ("运行中" if playing else "暂停")+"  %d / %d" % [index+1,frames.size()]
		play_btn.text = "暂停" if playing else "继续"
	else:
		state_label.text = "准备就绪"
		play_btn.text = "运行"

func _reset(return_to_start:bool=true):
	if index<0 and not playing: return
	playing = false
	frames.clear()
	index = -1
	finished = false
	stage.reset()
	if return_to_start:
		tab = start_tab
		_paint_script()
	else:
		_indicate()
	_show_state()
	_refresh_info()

func _process(delta):
	if ghost:
		var area := center_scroll.get_global_rect()
		var pos := get_global_mouse_position()
		if area.has_point(pos):
			if pos.y < area.position.y+47: center_scroll.scroll_vertical -= ceili(310*delta)
			if pos.y > area.end.y-47: center_scroll.scroll_vertical += ceili(310*delta)
			_show_insertion(pos)
	if playing:
		timer -= delta
		if timer<=0: _advance()

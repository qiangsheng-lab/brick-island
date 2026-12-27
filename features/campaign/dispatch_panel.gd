extends PanelContainer
## Tablet command desk. The live and replay simulations own all orders.
## Temporary selection, preview and camera state are never part of a save.
const UI = preload("res://shared/ui/ui.gd")
const Sim = preload("res://core/simulation/world_sim.gd")
const Orders = preload("res://core/simulation/campaign_dispatch.gd")
const Chart = preload("res://features/campaign/dispatch_map.gd")
var page
var chart := Chart.new()
var selected: Array = []
var fire := false
var picking := ""
var target := -1
var preview := {}
var _roster := {}
var _can_move := []
var _can_fire := []
var _count: Label
var _phase: Label
var _message: Label
var _next: Button
var _march_tab: Button
var _aim_tab: Button
var _actions: VBoxContainer
var _tabs: HBoxContainer
var _confirm: Button
var _select_all: Button
var _feedback := ""
var _error := false
var _feedback_tick := -1

func setup(controller):
	page = controller
	name = "DispatchPanel"
	hide()
	page.hud.add_child(chart)
	page.hud.move_child(chart, 0)
	chart.setup(self)
	anchor_bottom = 1
	offset_left = 18
	offset_top = 18
	offset_right = 332
	offset_bottom = -104
	add_theme_stylebox_override("panel", UI.pad(UI.box("fffffffa", 20, "", 1, 9), 15))
	var col := UI.vbox(7)
	add_child(col)
	var head: HBoxContainer = page._strip(col)
	page._label(head, "指挥调度", 23, UI.NAVY, true)
	_phase = page._label(head, "", 16, "0b816e", true)
	head.add_child(UI.spacer())
	_tool(head, "help", "调度说明", _help)
	_tool(head, "close", "收起指挥", dismiss)
	var bar: HBoxContainer = page._strip(col)
	_count = page._label(bar, "", 18, UI.BLUE, true)
	bar.add_child(UI.spacer())
	_select_all = page._button(bar, "全选", _toggle_all, "soft", 99, 48, 17)
	var grid: GridContainer = page._grid(col, 2)
	for u in page.sim.units:
		if u.team != 0: continue
		if Orders.mobile(u): _can_move.append(u.id)
		if Orders.shooter(u): _can_fire.append(u.id)
		var b: Button = page._button(grid, "", select.bind(u.id), "soft", 139, 62, 16)
		b.name = "Squad%d" % (u.id + 1)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_constant_override("line_spacing", 0)
		_roster[u.id] = b
	_tabs = page._strip(col)
	_march_tab = page._button(_tabs, "行进调度", _mode.bind(false), "soft")
	_aim_tab = page._button(_tabs, "火力分配", _mode.bind(true), "soft")
	_actions = UI.vbox(6)
	col.add_child(_actions)
	_message = page._label(col, "", 17, "456080")
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(280, 52)
	page._expand(col)
	_next = page._act(col, "play", _continue, "继续战役", "orange", 54)
	_next.add_theme_font_override("font", UI.BOLD)

func _tool(row: Control, icon: String, label: String, cb: Callable):
	var b: Button = page._act(row, icon, cb, "", "soft")
	b.accessibility_name = label
	b.name = label

func _eligible() -> Array:
	return _can_fire if fire else _can_move

func open():
	if page.replaying or page.sim.finished(): return
	var focus: int = page.focus_i
	if page.playing: page._toggle_pause()
	if not page._prior_camera.is_empty(): page._leave_closeup()
	page.focus_i = -1
	overview()
	show()
	if focus in _roster:
		fire = focus not in _can_move
		selected = [focus]
	elif not _can_fire.is_empty() and Orders.enemy(page.sim, focus):
		# A target inspected in follow mode still needs explicit confirmation.
		fire = true
		selected = _can_fire.duplicate()
		picking = "focus"
		target = focus
	elif _can_move.is_empty():
		fire = true
	if selected.is_empty(): selected = _eligible().duplicate()
	_controls()
	page._update_score()

func overview():
	# North at the top, with space for the roster to the left of camp.
	page.stage.yaw = 0
	page.stage.pitch = 1.08
	page.stage.zoom = 1.31
	page.stage.focus = Vector3(page.sim.n * .40625, 0, page.sim.n * .5)
	page.stage.update_camera()

func dismiss():
	if not visible: return
	hide()
	_clear_pick()
	page.pause_button.disabled = false
	page.step_button.disabled = false
	page._update_score()

func _continue():
	dismiss()
	if not page.playing: page._toggle_pause()

func _help():
	if page.playing: page._toggle_pause()
	var col: VBoxContainer = page._popup("怎么指挥蓝队")
	page._paragraph(col, "打开指挥会暂停。点蓝队或左侧编号选人，再点其他编号组成小队。点「全选」一起行动。", 510, 19, UI.NAVY)
	if not _can_move.is_empty():
		page._label(col, "调路线，或约好在哪里集合", 19, UI.BLUE, true)
		page._paragraph(col, "选上路、下路或自动就会继续任务。点「点地集结」，在地图上选位置，看好路线再确认。队员到齐会待命，点「继续任务」再出发。", 510, 18)
		page._paragraph(col, "原地待命会停下，站在旗旁的队员仍可得分。返回蓝营时，带货的队员先交货，再待命。", 510, 18)
	if not _can_fire.is_empty():
		page._label(col, "给泡泡塔和车载炮分工", 19, UI.BLUE, true)
		page._paragraph(col, "优先瞄准领跑、最近或生命上限最高的对手。选「指定集火」后点红队，也可先跟随红队再打开指挥。超出射程时会自动瞄准，目标离场后解除集火。", 510, 18)
	page._paragraph(col, "调度不消耗战法。每次单步推进 0.1 秒。暂停时可反复改令，也能按下方「继续」边看边指挥。", 510, 18)
	page._button(col, "回到指挥", page._close_popup, "primary", 0, 52)

func _clear_pick():
	picking = ""
	target = -1
	preview = {}
	_feedback = ""
	_error = false

func cancel_pick() -> bool:
	if picking.is_empty(): return false
	_clear_pick()
	_controls()
	return true

func _mode(value: bool):
	if value == fire: return
	fire = value
	selected = selected.filter(func(i): return i in _eligible())
	if selected.is_empty(): selected = _eligible().duplicate()
	_clear_pick()
	_controls()

func _toggle_all():
	if selected.size() == _eligible().size(): selected.clear()
	else: selected = _eligible().duplicate()
	_clear_pick()
	_controls()

func select(i: int):
	if i not in _eligible():
		if i not in _roster: return
		fire = not fire
		selected = [i]
	elif selected.size() == _eligible().size() and selected.size() > 1:
		selected = [i]
	elif i in selected:
		selected.erase(i)
	else:
		selected.append(i)
	_clear_pick()
	_controls()

func _action(parent: Control, label: String, cb: Callable, style := "soft") -> Button:
	var b: Button = page._button(parent, label, cb, style, 0, 48, 18)
	b.disabled = selected.is_empty()
	return b

func _controls():
	page.host._clear(_actions)
	_confirm = null
	_tabs.visible = not _can_move.is_empty() and not _can_fire.is_empty()
	UI.skin(_march_tab, "soft" if fire else "dark", 18)
	UI.skin(_aim_tab, "dark" if fire else "soft", 18)
	for i in _roster:
		UI.skin(_roster[i], "primary" if i in selected else "soft", 16)
	_select_all.text = "取消全选" if selected.size() == _eligible().size() else "全选"
	if not picking.is_empty():
		page._label(_actions, "选择集火目标" if fire else "选择集结点", 19, UI.NAVY, true)
		_confirm = _action(_actions, "确认集火" if fire else "确认集结", _commit, "primary")
		_action(_actions, "取消选择", cancel_pick)
	elif fire:
		_action(_actions, "指定集火", _pick.bind("focus"), "primary")
		for offset in [0, 2]:
			var row: HBoxContainer = page._strip(_actions)
			for index in [offset, offset + 1]:
				_action(row, Orders.PRIORITIES[index], _send.bind("aim", index))
	else:
		var routes: HBoxContainer = page._strip(_actions)
		for i in Orders.ROUTES.size():
			_action(routes, Orders.ROUTES[i], _send.bind("route", i))
		var row: HBoxContainer = page._strip(_actions)
		_action(row, "点地集结", _pick.bind("rally"), "primary")
		_action(row, "原地待命", _send.bind("hold"))
		row = page._strip(_actions)
		_action(row, "返回蓝营", _send.bind("home"))
		_action(row, "继续任务", _send.bind("resume"))
	refresh()

func _pick(action: String):
	if page.playing: page._toggle_pause()
	_clear_pick()
	picking = action
	_controls()

func tap(at: Vector2):
	if picking.is_empty():
		var id := chart.pick(at, false)
		if id >= 0: select(id)
		else: _notice("点蓝队编号选人。先选指令，再点地图指定位置。", true)
		return
	target = chart.pick(at, true) if fire else page.stage.pick(at)
	preview = Orders.plan(page.sim, selected, picking, target)
	if preview.has("error"):
		target = -1
		_notice(preview.error, true)
		return
	_notice("确认后将优先瞄准黄框内的目标。" if fire else "金旗是集结点。点别处可以重选，确认后到达待命。")

func _commit():
	if target >= 0: _send(picking, target)

func _send(action: String, value := -1):
	if not visible or page.replaying: return
	var reason: String = page.sim.dispatch.submit(page.sim, selected, action, value)
	if not reason.is_empty():
		_notice(reason, true)
		return
	var was_picking := not picking.is_empty()
	_clear_pick()
	if was_picking: _controls()
	_notice("%s · 已安排 %d 个单位\n%s" % [Orders.caption(action, value), selected.size(),
		"正在推演，可随时改令" if page.playing else "点单步看变化，或继续战役"])
	page.study.practice.refresh(page)

func _notice(text: String, error := false):
	_feedback = text
	_error = error
	_feedback_tick = page.sim.ticks
	refresh()

func _summary(i: int) -> String:
	var u: Dictionary = page.sim.units[i]
	var orders: Orders = page.sim.dispatch
	var aim: bool = fire if i in _eligible() else i in _can_fire
	var pending := orders.pending(i, aim)
	if not pending.is_empty(): return "待发 · " + Orders.caption(pending.action, pending.value).replace("路线 · ", "")
	if u.repair > 0: return ("休息 " if u.kind == 1 else "维修 ") + "%.1f 秒" % (u.repair * .1)
	if aim:
		return orders.priority_name(i) if i in orders.targets else Orders.PRIORITIES[0]
	if u.hold: return "正在占旗"
	if u.get("standby", false): return "待命" if not u.load else "带货待命"
	if i in orders.moves: return "正在集结" if orders.moves[i].action == "rally" else "正在回营"
	return Orders.ROUTES[u.preference] + (" · 送货" if u.load else " · 行进")

func refresh():
	chart.queue_redraw()
	if not visible: return
	_phase.text = "推演中" if page.playing else "已暂停"
	_count.text = "蓝队  ·  已选 %d / %d" % [selected.size(), _eligible().size()]
	page.pause_button.disabled = not picking.is_empty()
	page.step_button.disabled = not picking.is_empty()
	_next.visible = picking.is_empty()
	for i in _roster:
		var b: Button = _roster[i]
		var unit := "%d  %s" % [i + 1, Sim.UNITS[page.sim.units[i].kind]]
		b.text = unit + "\n" + _summary(i)
		b.accessibility_name = ("已选 " if i in selected else "") + b.text
	_next.text = "收起指挥" if page.playing else "继续战役"
	_next.icon = UI.icon("close" if page.playing else "play", 23)
	var info := "点蓝队编号可单选或多选。"
	if selected.is_empty(): info += "也可以点全选。"
	elif picking == "focus" and target >= 0: info = "确认后将优先瞄准黄框内的目标。"
	elif not picking.is_empty(): info = "点场上的红队单位，再确认集火。" if fire else "点一块可通行的空地，预览路线后确认集结。"
	elif fire: info += "超出射程时自动瞄准。"
	else: info += "选路线就会继续任务。"
	if _confirm != null: _confirm.disabled = target < 0
	var notice: bool = not _feedback.is_empty() and page.sim.ticks - _feedback_tick < 23
	_message.text = _feedback if notice else info
	_message.add_theme_color_override("font_color", Color(("b94722" if _error else "087258") if notice else "456080"))

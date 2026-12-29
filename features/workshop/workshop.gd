extends Control
const UI=preload("res://shared/ui/ui.gd")
const B=preload("res://shared/rendering/bricks.gd")
const A=preload("res://core/building/assembly_grid.gd")
const Bench=preload("res://features/workshop/bench.gd")
const W=preload("res://core/weapons/weapons.gd")
const RangeView=preload("res://features/weapon_range/weapon_range.gd")
const CATS=["基础","薄板","造型","机械","动力","轮履","武器","设备","建筑","组件"]
const COLORS=["ff4b43","ff8a24","ffca21","65c444","10c7aa","1ebeea","2965ee","8c54d9","f378bc","f8fbff","91a2af","273344"]
const HOT={
	"基础":["brick_2x4","brick_2x2","brick_1x2","brick_1x1","brick_2x3","brick_1x4","round_2","brick_4x4","round_1","brick_2x6"],
	"薄板":["plate_2x4","tile_2x2","plate_4x8","plate_1x2","plate_8x12","dish_2"],
	"造型":["slope_2x3","wedge_2x4","rail_2x3","ridge_2x3","cone_2","slope_1x2"],
	"机械":["gear_8","gear_16","axle_4","pin","beam_1x5","gear_12","beam_1x3","axle_2"]
}
const PAGE=8
var host
var bench:Bench
var palette:PanelContainer
var colorbar:PanelContainer
var parts_grid:GridContainer
var rack:VBoxContainer
var rack_status:Label
var pagination:HBoxContainer
var index_label:Label
var prev_bt:Button
var next_bt:Button
var head:PanelContainer
var title_bt:Button
var count_label:Label
var tools:PanelContainer
var quick:PanelContainer
var hint:Control
var hint_text:Label
var repeat_button:Button
var repeat_piece:=false
var remove_pic:TextureRect
var remove_text:Label
var view_tools:PanelContainer
var run:Button
var test_weapon:Button
var tool_buttons:={}
var category_buttons:={}
var paint_buttons:={}
var _lit_tools:={}
var section:="基础"
var lookup:=""
var page:=0
var ink:String=COLORS[2]
var card_keys:=[]
var parts:Array:
	get: return host.data.parts
var before:=[]
var after:=[]
var selected:=[]
var multi:=false
var payload:=[]
var indices:=[]
var pending_key:=""
var touch_points:={}
var multi_touch:=false
var press_pos:=Vector2.ZERO
var gesture:=""
var pressed_idx:=-1
var _wait_track
var xray:PanelContainer
var depth:HSlider
var layer:Label
var loupe:PanelContainer
var lens:AtlasTexture
var coords:Label

func setup(controller):
	host=controller
	bench=Bench.new()
	add_child(bench)
	bench.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bench.initialize(parts)
	mouse_filter=MOUSE_FILTER_STOP
	_parts_panel()
	_header()
	_tool_panel()
	_paint_bar()
	_inspection()
	run=UI.action("play",host.go.bind("lab"),"试这辆车","orange",27,23)
	run.add_theme_font_override("font",UI.BOLD)
	run.add_theme_constant_override("h_separation",10)
	for key in ["normal","pressed","hover"]:
		var bg:=run.get_theme_stylebox(key) as StyleBoxFlat
		bg.set_corner_radius_all(23)
		bg.set_content_margin(SIDE_LEFT,26)
		bg.shadow_size=6
		bg.shadow_offset=Vector2(0,5)
		bg.shadow_color=Color("c0562240")
	add_child(run)
	hint=UI.panel("ffffffce",8,18)
	hint_text=UI.label("",17,"456281",true)
	hint.add_child(hint_text)
	hint.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(hint)
	resized.connect(_layout)
	_refresh()
	_layout()
	_layout.call_deferred()

# Hand the history to the next instance without copying 60 complete models.
# No viewports or gesture handlers outlive the workshop.
func nav_state()->Dictionary:
	return {"parts":hash(parts),"before":before,"after":after,
		"selected":selected.duplicate(),"multi":multi,"hand":hand,
		"payload":payload.duplicate(true),"indices":indices.duplicate(),"repeat_piece":repeat_piece,
		"section":section,"lookup":lookup,"page":page,"ink":ink,
		"target":bench.target,"width":bench.width,"yaw":bench.yaw,"pitch":bench.pitch,
		"peeled":bench.peeled,"cut":bench.cut}

func restore_nav(state:Dictionary):
	section=state.section
	lookup=state.lookup
	page=state.page
	ink=state.ink
	_cards()
	bench.target=state.target
	bench.width=state.width
	bench.yaw=state.yaw
	bench.pitch=state.pitch
	bench.frame()
	# A different editor can modify the same vehicle while we are away.
	# Never let an old index or undo stack act on the replacement assembly.
	if state.parts==hash(parts):
		before=state.before
		after=state.after
		selected=state.selected
		multi=state.multi
		hand=state.hand
		payload=state.payload
		indices=state.indices
		repeat_piece=state.get("repeat_piece",false)
		if state.peeled:
			bench.peeled=true
			xray.show()
			depth.max_value=maxi(1,roundi(A.bounds(parts).end.y))
			depth.set_value_no_signal(state.cut)
			bench.cut=int(depth.value)
			layer.text="看动力" if bench.cut<0 else "第 %d 层"%(bench.cut+1)
			bench.update_shell()
	_refresh()

func _layout():
	if not run: return
	var rev:bool=host.left_handed
	var edge:=size.x-22
	var right:=size.x-116 if not rev else 22.
	var left:=391. if not rev else 22.
	var center:float=(left+(size.x-391 if rev else edge))*.5
	UI.place(palette,edge-348 if rev else 22,22,348,size.y-44)
	UI.place(head,left,22,head.get_combined_minimum_size().x,60)
	UI.place(xray,left,96,364,55)
	UI.place(quick,(size.x-391 if rev else edge)-quick.get_combined_minimum_size().x,22,quick.get_combined_minimum_size().x,60)
	UI.place(tools,right+11 if not rev else right,(size.y-578)*.5,83,539)
	UI.place(view_tools,left if not rev else size.x-391-205,size.y-176,205,56)
	UI.place(colorbar,left if not rev else size.x-391-754,size.y-100,754,78)
	UI.place(run,edge-190 if not rev else left,size.y-100,190,78)
	var hw:=hint.get_combined_minimum_size().x
	var cx:=center+ (24 if not rev else -24)
	UI.place(hint,cx-hw*.5,size.y-159,hw,43)
	bench.required_pan=(111 if not rev else -111)
	bench.frame()

func _parts_panel():
	palette=UI.panel("ffffff",14,25)
	add_child(palette)
	var v:=UI.vbox(13)
	palette.add_child(v)
	var top:=UI.hbox(7)
	v.add_child(top)
	var pic:=TextureRect.new()
	pic.texture=UI.icon("grid",25)
	pic.modulate=Color(UI.BLUE)
	pic.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	top.add_child(pic)
	top.add_child(UI.label("零件库",25,UI.NAVY,true))
	top.add_child(UI.spacer())
	for arr in [["search",_search,"搜索零件"],["plus",host.templates,"新建作品"]]:
		var btn:=UI.action(arr[0],arr[1],"","soft" if arr[0]=="plus" else "flat")
		btn.custom_minimum_size=Vector2(46,46)
		btn.tooltip_text=arr[2]
		top.add_child(btn)
	var body:=UI.hbox(11)
	body.size_flags_vertical=SIZE_EXPAND_FILL
	v.add_child(body)
	var rail:=PanelContainer.new()
	rail.add_theme_stylebox_override("panel",UI.pad(UI.box("eff5fb",15),4))
	body.add_child(rail)
	var col:=UI.vbox(3)
	rail.add_child(col)
	for c in CATS:
		var b:=UI.btn(c,_select_category.bind(c),"flat",18)
		b.size_flags_vertical=SIZE_EXPAND_FILL
		b.custom_minimum_size.x=60
		col.add_child(b)
		category_buttons[c]=b
	var rhs:=UI.vbox(10)
	rhs.size_flags_horizontal=SIZE_EXPAND_FILL
	body.add_child(rhs)
	parts_grid=GridContainer.new()
	parts_grid.columns=2
	parts_grid.add_theme_constant_override("h_separation",9)
	parts_grid.add_theme_constant_override("v_separation",9)
	parts_grid.size_flags_vertical=SIZE_EXPAND_FILL
	rhs.add_child(parts_grid)
	rack=UI.vbox(10)
	rhs.add_child(rack)
	var card:=UI.panel("eaf3ff",12,15)
	rack.add_child(card)
	var tips:=UI.vbox(6)
	card.add_child(tips)
	rack_status=UI.label("",18,"185abc",true)
	tips.add_child(rack_status)
	var body_text:=UI.label("点一下先试射，或拖到车身上。接通电池后，推演时自动工作。",16,"3b5c81")
	body_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tips.add_child(body_text)
	var practice:=UI.action("battle",_range,"武器靶场","primary",23,20)
	practice.custom_minimum_size.y=57
	rack.add_child(practice)
	var pages:=UI.hbox(8)
	pagination=pages
	rhs.add_child(pages)
	prev_bt=UI.action("back",_turn_page.bind(-1),"","soft")
	next_bt=UI.action("next",_turn_page.bind(1),"","soft")
	prev_bt.custom_minimum_size=Vector2(54,47)
	next_bt.custom_minimum_size=Vector2(54,47)
	pages.add_child(prev_bt)
	index_label=UI.label("",17,"486584",true)
	index_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	index_label.size_flags_horizontal=SIZE_EXPAND_FILL
	pages.add_child(index_label)
	pages.add_child(next_bt)
	_select_category(section)

func _turn_page(delta:int):
	page+=delta
	_cards()

func _search():
	host.text_prompt("搜索零件名或尺寸，如 2×4",lookup,func(s):
		lookup=s.replace("x","×").replace("X","×").replace("*","×")
		section=""
		page=0
		_cards())

func _select_category(c:String):
	section=c
	lookup=""
	page=0
	_cards()

func _rack_info():
	if section!="武器":return
	var linked:=W.Mount.linked(parts)
	var count:=parts.filter(func(p):return p.kind in W.SPECS).size()
	rack_status.text="已通电 %d 件"%linked.size() if count==linked.size() else "有 %d 件未通电"%(count-linked.size())

func _range(key:=""):
	if key.is_empty() and selected.size()==1 and parts[selected[0]].kind in W.SPECS:
		key=parts[selected[0]].kind
	RangeView.new().open(host,parts,key,self)

func install_weapon(additions:Array)->bool:
	if additions.is_empty():return false
	var issue:=A.problem(additions,parts)
	if not issue.is_empty():
		host.toast(issue)
		return false
	_record()
	hand=false
	if bench.peeled:_toggle_xray()
	parts.append_array(additions)
	selected=[parts.size()-1]
	_commit()
	return true

func _cards():
	host._clear(parts_grid)
	rack.visible=section=="武器"
	pagination.visible=not rack.visible
	_rack_info()
	for c in category_buttons:
		var b:Button=category_buttons[c]
		UI.skin(b,"primary" if c==section else "flat",18)
		b.add_theme_font_override("font",UI.BOLD)
		if c!=section: b.add_theme_color_override("font_color",Color("566c84"))
	var keys:Array=HOT.get(section,[]).duplicate()
	if section=="组件":
		keys=["new"]
		for i in host.data.modules.size(): keys.append("#"+str(i))
	else:
		for k in B.catalog():
			var part:Dictionary=B.catalog()[k]
			if (lookup!="" and (part.name.contains(lookup) or k.contains(lookup))) or (lookup=="" and part.cat==section):
				if k not in keys: keys.append(k)
	var pages:=maxi(1,ceili(keys.size()/float(PAGE)))
	page=clampi(page,0,pages-1)
	index_label.text="%d / %d"%[page+1,pages]
	prev_bt.disabled=page==0
	next_bt.disabled=page==pages-1
	card_keys=keys.slice(page*PAGE,(page+1)*PAGE)
	if keys.is_empty():
		parts_grid.add_child(UI.label("没有找到",17))
	for i in (4 if section=="武器" else PAGE):
		if i>=card_keys.size():
			var space:=Control.new()
			space.size_flags_horizontal=SIZE_EXPAND_FILL
			space.size_flags_vertical=SIZE_EXPAND_FILL
			parts_grid.add_child(space)
			continue
		var k:String=card_keys[i]
		var custom:=section=="组件"
		var title:String=("保存选区" if k=="new" else host.data.modules[int(k.substr(1))].name) if custom else B.catalog()[k].name
		var card:=UI.btn("",Callable(),"flat")
		card.size_flags_horizontal=SIZE_EXPAND_FILL
		card.size_flags_vertical=SIZE_EXPAND_FILL
		card.tooltip_text=title
		card.add_theme_stylebox_override("normal",UI.box("f1f6fc",15,"e3edf7",1))
		card.add_theme_stylebox_override("hover",UI.box("e2eeff",15,"6aaaff",2))
		card.add_theme_stylebox_override("pressed",UI.box("d5e8ff",15,UI.BLUE,2))
		parts_grid.add_child(card)
		var pic:=TextureRect.new()
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter=MOUSE_FILTER_IGNORE
		if custom:
			pic.texture=UI.icon("plus" if k=="new" else "cube",46)
			pic.modulate=Color(UI.BLUE)
		else: pic.texture=B.thumb(k)
		card.add_child(pic)
		pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		pic.offset_top=3
		pic.offset_left=4
		pic.offset_right=-4
		pic.offset_bottom=-33
		var txt:=UI.label(title,16 if title.length()<8 else 14,"3e5470",true)
		txt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		txt.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(txt)
		txt.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		txt.offset_top=-38
		txt.offset_bottom=-7
		card.button_down.connect(_pickup.bind(k))

func _header():
	head=UI.panel("ffffff",5,18)
	add_child(head)
	var h:=UI.hbox(4)
	head.add_child(h)
	title_bt=UI.btn("",_rename,"flat",20)
	title_bt.add_theme_font_override("font",UI.BOLD)
	title_bt.icon=UI.icon("pencil",19)
	title_bt.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	title_bt.add_theme_color_override("icon_normal_color",Color("849ab1"))
	h.add_child(title_bt)
	count_label=UI.label("",17,"617995")
	h.add_child(count_label)
	var sv:=UI.action("save",host.checkpoint,"","soft",23)
	sv.tooltip_text="保存版本"
	sv.custom_minimum_size.x=50
	h.add_child(sv)
	quick=UI.panel("ffffff",5,18)
	add_child(quick)
	var q:=UI.hbox(4)
	quick.add_child(q)
	repeat_button=UI.btn("连续放置",_toggle_repeat,"soft",17)
	repeat_button.accessibility_description="放好后继续拿着同样的零件，点取消可结束"
	repeat_button.custom_minimum_size=Vector2(134,50)
	q.add_child(repeat_button)
	test_weapon=UI.action("battle",_range,"试射","primary",22,19)
	test_weapon.custom_minimum_size=Vector2(98,50)
	q.add_child(test_weapon)
	for row in [["undo","撤销",_history.bind(false)],["redo","重做",_history.bind(true)],["help","操作指南",_guide]]:
		var b:=UI.action(row[0],row[2])
		b.custom_minimum_size=Vector2(54,50)
		b.tooltip_text=row[1]
		tool_buttons[row[0]]=b
		q.add_child(b)

func _rename():
	host.text_prompt("作品名称",host.data.title,func(s):host.data.title=s;host.save();refresh_title())

func refresh_title():
	title_bt.text=host.data.title
	count_label.text="  %d 颗   "%parts.size()
	_layout.call_deferred()

func _tool_panel():
	tools=UI.panel("ffffff",7,22)
	add_child(tools)
	var col:=UI.vbox(2)
	tools.add_child(col)
	for row in [["multi","多选",_select_multi],["rotate","旋转",_transform.bind(false)],["copy","复制",_duplicate_selection],["flip","镜像",_transform.bind(true)],["eye","透视",_toggle_xray],["layers","微调",_adjust],["delete","拆除",_remove]]:
		var b:=UI.btn("",row[2],"flat")
		var items:=UI.vbox(3)
		items.mouse_filter=MOUSE_FILTER_IGNORE
		b.add_child(items)
		items.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_MINSIZE)
		items.grow_vertical=GROW_DIRECTION_BOTH
		items.grow_horizontal=GROW_DIRECTION_BOTH
		var pic:=TextureRect.new()
		pic.mouse_filter=MOUSE_FILTER_IGNORE
		pic.texture=UI.icon(row[0],25)
		pic.size_flags_horizontal=SIZE_SHRINK_CENTER
		items.add_child(pic)
		var caption:=UI.label(row[1],16,"ffffff",true)
		items.add_child(caption)
		b.tooltip_text=row[1]
		b.accessibility_name=row[1]
		if row[0]=="delete":
			remove_pic=pic
			remove_text=caption
		items.modulate=Color("ea534b" if row[0]=="delete" else UI.NAVY)
		b.size_flags_vertical=SIZE_EXPAND_FILL
		b.add_theme_constant_override("v_separation",0)
		b.add_theme_constant_override("h_separation",1)
		tool_buttons[row[0]]=b
		col.add_child(b)
	view_tools=UI.panel("ffffff",5,18)
	add_child(view_tools)
	var h:=UI.hbox(4)
	view_tools.add_child(h)
	for row in [["minus","缩小",bench.zoom.bind(1.2)],["reset","视角归位",bench.reset],["plus","放大",bench.zoom.bind(.8333)],["hand","平移视角",_hand]]:
		var b:=UI.action(row[0],row[2],"","flat",22)
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.tooltip_text=row[1]
		tool_buttons[row[0]]=b
		h.add_child(b)

var hand:=false
func _hand():
	hand=not hand
	_refresh()

func _paint_bar():
	colorbar=UI.panel("ffffff",12,23)
	add_child(colorbar)
	var h:=UI.hbox(8)
	colorbar.add_child(h)
	var p:=UI.action("palette",_custom_color,"","flat",28)
	p.tooltip_text="自定义颜色"
	p.custom_minimum_size.x=48
	h.add_child(p)
	for value in COLORS:
		var b:=UI.btn("",_paint.bind(value),"flat")
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.size_flags_vertical=SIZE_SHRINK_CENTER
		b.custom_minimum_size=Vector2(45,48)
		h.add_child(b)
		paint_buttons[value]=b
		var swatch:=UI.box(value,25,"c9d9ea" if value=="f8fbff" else Color(value).darkened(.09).to_html(),2)
		b.begin_bulk_theme_override()
		for key in ["normal","hover","pressed"]:b.add_theme_stylebox_override(key,swatch)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		for tag in ["icon_normal_color","icon_pressed_color","icon_hover_color"]:
			b.add_theme_color_override(tag,Color(UI.NAVY if Color(value).get_luminance()>.55 else "ffffff"))
		b.end_bulk_theme_override()

func _custom_color():
	var v:VBoxContainer=host.popup("调色板",500)
	var cp:=ColorPicker.new()
	cp.edit_alpha=false
	cp.color=Color(ink)
	cp.presets_visible=false
	cp.sampler_visible=false
	v.add_child(cp)
	var b:=UI.btn("使用这个颜色",func():_paint(cp.color.to_html(false));host.close_dialog(),"primary")
	b.custom_minimum_size.y=52
	v.add_child(b)

func _paint(value:String):
	ink=value
	if payload.size():
		for p in payload: p.c=ink
		bench.clear_preview()
	elif selected.any(func(i):return parts[i].c!=ink):
		_record()
		for i in selected: parts[i].c=ink
		_commit()
		return
	_refresh()

func _toggle_repeat():
	repeat_piece=not repeat_piece
	_refresh()

func _refresh():
	_rack_info()
	bench.show_selection(selected)
	refresh_title()
	for c in COLORS:
		var b:Button=paint_buttons[c]
		b.icon=UI.icon("ok",23) if c==ink else null
	for pair in [["hand",hand],["multi",multi],["eye",bench.peeled]]:
		if _lit_tools.get(pair[0])==pair[1]:continue
		_lit_tools[pair[0]]=pair[1]
		var b:Button=tool_buttons[pair[0]]
		UI.skin(b,"primary" if pair[1] else "flat",16)
		if b.get_child_count(): b.get_child(0).modulate=Color("ffffff" if pair[1] else UI.NAVY)
		if pair[0]=="hand":
			for s in ["normal","hover","pressed"]: b.get_theme_stylebox(s).set_content_margin_all(2)
	tool_buttons.undo.disabled=before.is_empty()
	tool_buttons.redo.disabled=after.is_empty()
	test_weapon.visible=selected.size()==1 and parts[selected[0]].kind in W.SPECS
	var hint_="拖动空白处旋转视角，点零件选中"
	var holding:=not payload.is_empty()
	repeat_button.visible=holding and indices.is_empty()
	if not holding:repeat_piece=false
	if repeat_button.visible and _lit_tools.get("repeat")!=repeat_piece:
		_lit_tools.repeat=repeat_piece
		repeat_button.text="连续放置中" if repeat_piece else "连续放置"
		repeat_button.icon=UI.icon("ok",19) if repeat_piece else null
		UI.skin(repeat_button,"primary" if repeat_piece else "soft",17)
	remove_pic.texture=UI.icon("close" if holding else "delete",25)
	remove_text.text="取消" if holding else "拆除"
	tool_buttons.delete.tooltip_text=remove_text.text
	tool_buttons.delete.accessibility_name=remove_text.text
	if repeat_piece:hint_="连续放置中  ·  点取消结束"
	elif holding:hint_="点底板或零件放置  ·  点取消放回" if indices.is_empty() else "点空位移动，或取消"
	elif hand: hint_="平移中  ·  再点手掌退出"
	elif test_weapon.visible:
		var spec:Dictionary=W.SPECS[parts[selected[0]].kind]
		hint_=spec.name+("   ·   已通电，同类效果不叠加" if selected[0] in W.Mount.linked(parts) else "   ·   请通过相连积木接到电池组")
	elif selected.size(): hint_=("已选 %d 件"%selected.size() if selected.size()>1 else B.catalog()[parts[selected[0]].kind].name)+"   ·   拖动移动，点颜色上色"
	elif bench.peeled: hint_="拖动滑块逐层查看，拉到最左看动力"
	elif multi: hint_="多选中  ·  点零件加入或移出"
	elif parts.is_empty(): hint_="从零件库拖一颗积木到网格上"
	hint_text.text="   "+hint_+"   "

func _guide():
	var v:VBoxContainer=host.popup("第一次拼装",700)
	for row in [["build","添加零件","先点零件再点位置，选「连续放置」能一直搭。"],["rotate","观察作品","单指拖空白处旋转，双指缩放和平移。"],["move","调整位置","拖动零件自动吸附，点微调逐格移动或升降。"],["multi","制作组件","多选后，在零件库的组件栏保存选区。"],["eye","检查动力","打开透视挑选内部零件，去试车场检查传动。"],["battle","武器靶场","点武器试射或安装，也可以直接拖到模型上。"],["battle","自制比赛","到游戏乐园选自定义推演，再选任务布阵。"]]:
		var h:=UI.hbox(17)
		v.add_child(h)
		var pic:=TextureRect.new()
		pic.texture=UI.icon(row[0],26)
		pic.modulate=Color(UI.BLUE)
		h.add_child(pic)
		h.add_child(UI.label(row[1],20,UI.NAVY,true))
		h.add_child(UI.label(row[2],18,"57718e"))
	v.add_child(UI.btn("继续拼装",host.close_dialog,"primary"))

func _pickup(key:String):
	if multi_touch:return
	press_pos=get_local_mouse_position()
	pending_key=key
	gesture="card"

func _prepare(key:String,dragged:bool):
	if key=="new":
		if selected.is_empty(): host.toast("先选中要保存的积木");return
		host.text_prompt("组件名称","组件 %d"%(host.data.modules.size()+1),func(s):
			host.data.modules.append({"name":s,"parts":_parts_at(selected)})
			host.save()
			_cards(),6)
		return
	if key in W.SPECS and not dragged:
		_range(key)
		return
	if key=="track" and not dragged:
		_wait_track=load("res://features/workshop/treads.gd").new()
		_wait_track.open(host,_prepare.bind(key,true))
		return
	bench.clear_preview()
	selected.clear()
	indices.clear()
	repeat_piece=false
	hand=false
	if key.begins_with("#"): payload=host.data.modules[int(key.substr(1))].parts.duplicate(true)
	else: payload=[{"kind":key,"x":0,"z":0,"y":0,"r":0,"c":ink}]
	_refresh()

func _parts_at(ids:Array)->Array:
	var items:=[]
	for i in ids: items.append(parts[i].duplicate(true))
	return items

func _rest(ids:Array)->Array:
	var items:=[]
	for i in parts.size():
		if i not in ids: items.append(parts[i])
	return items

func _select_multi():
	_clear_selection()
	multi=not multi
	if not multi: selected.clear()
	_refresh()

func _inspection():
	xray=UI.panel("ffffff",10,15)
	add_child(xray)
	var h:=UI.hbox(12)
	xray.add_child(h)
	layer=UI.label("看动力",17,UI.NAVY,true)
	layer.custom_minimum_size.x=78
	h.add_child(layer)
	depth=HSlider.new()
	depth.size_flags_horizontal=SIZE_EXPAND_FILL
	depth.size_flags_vertical=SIZE_SHRINK_CENTER
	depth.min_value=-1
	depth.value=-1
	depth.step=1
	depth.value_changed.connect(_slice)
	h.add_child(depth)
	h.add_child(UI.action("close",_toggle_xray,"","soft",21))
	xray.hide()
	loupe=UI.panel("ffffff",5,16)
	loupe.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(loupe)
	var frames:=UI.vbox(3)
	frames.mouse_filter=MOUSE_FILTER_IGNORE
	loupe.add_child(frames)
	lens=AtlasTexture.new()
	lens.atlas=bench.view.get_texture()
	var glass:=TextureRect.new()
	glass.texture=lens
	glass.mouse_filter=MOUSE_FILTER_IGNORE
	glass.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glass.custom_minimum_size=Vector2(202,116)
	frames.add_child(glass)
	coords=UI.label("",15,"3a5577",true)
	coords.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	frames.add_child(coords)
	loupe.hide()

func _slice(val:float):
	_interrupt_drag()
	bench.cut=int(val)
	layer.text="看动力" if val<0 else "第 %d 层"%(int(val)+1)
	selected.clear()
	bench.update_shell()
	_refresh()

func _toggle_xray():
	_clear_selection()
	depth.max_value=maxi(1,roundi(A.bounds(parts).end.y))
	depth.value=-1
	bench.peeled=not bench.peeled
	xray.visible=bench.peeled
	bench.update_shell()
	_refresh()

func cancel_tool()->bool:
	if hand or not payload.is_empty() or not selected.is_empty():
		_clear_selection()
	elif bench.peeled:
		_toggle_xray()
	elif multi:
		_select_multi()
	else:
		return false
	return true

func _clear_selection():
	loupe.hide()
	gesture=""
	hand=false
	selected.clear()
	payload.clear()
	indices.clear()
	bench.clear_preview()
	_refresh()

func _record():
	before.append(parts.duplicate(true))
	if before.size()>60: before.pop_front()
	after.clear()

func _commit(keep_piece:=false):
	loupe.hide()
	if host.has_method("earn"): host.earn("build")
	bench.rebuild(parts)
	if not keep_piece:payload.clear()
	indices.clear()
	host.save()
	_refresh()

func _history(forward:bool):
	var src:=after if forward else before
	var dst:=before if forward else after
	if src.is_empty(): return
	dst.append(parts.duplicate(true))
	host.data.parts=src.pop_back()
	selected.clear()
	_commit()

func _required()->bool:
	if selected.is_empty(): host.toast("先点选作品上的零件");return false
	return true

func _transform(mirror:bool):
	if payload.size():
		payload=A.turn(payload,mirror)
		bench.clear_preview()
		return
	if not _required():return
	_replace(A.turn(_parts_at(selected),mirror),selected)

func _replace(pieces:Array,ids:Array):
	if pieces==_parts_at(ids):return
	var reason:=A.problem_grid(pieces,bench.boxes,ids)
	if not reason.is_empty(): host.toast(reason);return
	_record()
	for i in ids.size(): parts[ids[i]]=pieces[i]
	_commit()

func _duplicate_selection():
	if not _required(): return
	payload=_parts_at(selected)
	indices.clear()
	selected.clear()
	_refresh()

func _remove():
	if not payload.is_empty(): cancel_tool();return
	if not _required():return
	_record()
	host.data.parts=_rest(selected)
	selected.clear()
	_commit()

func _adjust():
	if not _required(): return
	var v:VBoxContainer=host.popup("微调位置",560)
	var status:=UI.label("",18)
	v.add_child(status)
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	v.add_child(grid)
	for col in [["左  X−",Vector3i.LEFT],["上升一层",Vector3i.UP],["右  X+",Vector3i.RIGHT],["后  Z−",Vector3i.FORWARD],["下降一层",Vector3i.DOWN],["前  Z+",Vector3i.BACK]]:
		var b:=UI.btn(col[0],_nudge.bind(col[1],status),"soft")
		b.custom_minimum_size=Vector2(162,66)
		grid.add_child(b)
	_nudge(Vector3i.ZERO,status)
	v.add_child(UI.btn("完成",host.close_dialog,"primary"))

func _nudge(delta:Vector3i,status:Label):
	if delta!=Vector3i.ZERO: _replace(A.offset(_parts_at(selected),delta),selected)
	var a:=A.bounds(_parts_at(selected))
	status.text="X %d    Z %d    第 %d 层    ·    %d 件"%[a.position.x,a.position.z,a.position.y+1,selected.size()]

func _candidate(pos:Vector2)->Array:
	var hit:=bench.pick(pos,indices)
	var shape:=A.bounds(payload)
	var point:Vector3=hit.point
	var y:=0
	if hit.idx>=0:
		var target:Dictionary=parts[hit.idx]
		var surface:=A.grid(target)
		# Match the lateral axis when a wheel, motor or shaft is brought up to an end face.
		const SHAFT=["motor","axle","pin","track","gear","wheel","beam","servo"]
		if payload.size()==1 and B.catalog()[payload[0].kind].role in SHAFT and B.catalog()[target.kind].role in SHAFT:
			var axis:=0 if int(target.r)%2==0 else 2
			var sign_:=signf(point[axis]-surface.get_center()[axis])
			if absf(point[axis]-surface.get_center()[axis])>=surface.size[axis]*.5-.06:
				var diff:=surface.get_center()-shape.get_center()
				diff[axis]=surface.position[axis]-shape.end[axis] if sign_<0 else surface.end[axis]-shape.position[axis]
				diff.y=maxf(-shape.position.y,diff.y)
				return A.offset(payload,Vector3i(diff.round()))
		y=roundi(surface.end.y)
		point.x=clampf(point.x,surface.position.x+.1,surface.end.x-.1)
		point.z=clampf(point.z,surface.position.z+.1,surface.end.z-.1)
	var delta:=Vector3i(roundi(point.x-shape.get_center().x),roundi(y-shape.position.y),roundi(point.z-shape.get_center().z))
	# When dropping across two adjacent columns, settle onto the higher one.
	var base:=AABB(shape.position+Vector3(delta),shape.size)
	for i in bench.boxes.size():
		if i in indices:continue
		var other:=bench.boxes[i]
		if base.position.x>=other.end.x or base.end.x<=other.position.x or base.position.z>=other.end.z or base.end.z<=other.position.z: continue
		if other.end.y>y: y=roundi(other.end.y)
	delta.y=y-roundi(shape.position.y)
	return A.offset(payload,delta)

func _inside(pos:Vector2)->bool:
	if not Rect2(Vector2.ZERO,size).has_point(pos): return false
	if xray.visible and xray.get_rect().has_point(pos):return false
	for item in [palette,tools,head,quick,colorbar,run,view_tools]:
		if item.get_rect().has_point(pos):return false
	return true

func _preview(pos:Vector2):
	loupe.hide()
	if payload.is_empty():return
	if not _inside(pos):
		bench.clear_preview()
		return
	var next:=_candidate(pos)
	var blocked:=not A.problem_grid(next,bench.boxes,indices).is_empty()
	bench.ghost(next,blocked,indices)
	if gesture=="drop":
		var size_px:=Vector2(112,64)
		lens.region=Rect2((pos-size_px*.5).clamp(Vector2.ZERO,size-size_px),size_px)
		coords.text="这里放不下，换个位置" if blocked else "X %d    Z %d    第 %d 层"%[next[0].x,next[0].z,next[0].y+1]
		coords.add_theme_color_override("font_color",Color("b33127" if blocked else "3a5577"))
		var side:=-256 if pos.x>size.x*.66 else 52
		loupe.position=Vector2(pos.x+side,maxf(14,pos.y-184))
		loupe.show()

func _drop(pos:Vector2):
	if payload.is_empty():return
	if not _inside(pos): cancel_tool();return
	var next:=_candidate(pos)
	var reason:=A.problem_grid(next,bench.boxes,indices)
	if not reason.is_empty():
		loupe.hide()
		bench.clear_preview()
		# A bad addition stays in hand. A bad move returns the original,
		# still selected and ready to drag again.
		if not indices.is_empty():
			payload.clear()
			indices.clear()
		host.toast(reason)
		_refresh()
		return
	if not indices.is_empty() and next==_parts_at(indices):
		_interrupt_drag()
		return
	_record()
	selected=[]
	if indices.size():
		for i in indices.size():
			parts[indices[i]]=next[i]
			selected.append(indices[i])
	else:
		for p in next:
			selected.append(parts.size())
			parts.append(p)
	host.click(1.32)
	var keep:=repeat_piece and indices.is_empty()
	if keep:selected.clear()
	_commit(keep)

func _interrupt_drag():
	gesture=""
	pressed_idx=-1
	pending_key=""
	loupe.hide()
	bench.clear_preview()
	if not indices.is_empty():
		payload.clear()
		indices.clear()
		_refresh()

func release_input():
	touch_points.clear()
	multi_touch=false
	_interrupt_drag()

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed and not e.canceled and not multi_touch:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: bench.zoom(.88)
			MOUSE_BUTTON_WHEEL_DOWN: bench.zoom(1.136)
			MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE: gesture="pan"
			MOUSE_BUTTON_LEFT:
				press_pos=e.position
				pressed_idx=bench.pick(e.position).idx
				gesture="pan" if hand else ("drop" if payload.size() else "press")
				if gesture=="drop": _preview(e.position)
	elif e is InputEventMagnifyGesture: bench.zoom(1/e.factor)

func _input(e):
	if not is_inside_tree() or host==null:return
	if is_instance_valid(host.dialog):
		if gesture!="" or not touch_points.is_empty() or bench.temp:release_input()
		return
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.canceled:
		release_input()
		return
	if e is InputEventScreenTouch:
		if e.pressed:touch_points[e.index]=e.position
		else: touch_points.erase(e.index)
		if touch_points.size()>1:
			multi_touch=true
			_interrupt_drag()
		if touch_points.is_empty(): multi_touch=false
	if e is InputEventScreenDrag and touch_points.has(e.index):
		var old:Array=touch_points.values()
		touch_points[e.index]=e.position
		if old.size()==2:
			var now:Array=touch_points.values()
			var ratio:float=old[0].distance_to(old[1])/maxf(8,now[0].distance_to(now[1]))
			bench.zoom(ratio)
			bench.pan(e.relative*.5)
	if multi_touch:return
	if e is InputEventMouseMotion:
		var pos:Vector2=e.position-global_position
		var moved:=press_pos.distance_to(pos)>8
		if gesture=="card" and moved and pending_key!="new":
			_prepare(pending_key,true)
			gesture="drop"
		if gesture=="press" and moved:
			if pressed_idx>=0 and pressed_idx in selected:
				payload=_parts_at(selected)
				indices=selected.duplicate()
				gesture="drop"
			else: gesture="orbit"
		match gesture:
			"pan":bench.pan(e.relative)
			"orbit":bench.orbit(e.relative)
			"drop":_preview(pos)
			"": if payload.size() and not OS.has_feature("android"): _preview(pos)
	if e is InputEventMouseButton and not e.pressed and e.button_index in [1,2,3]:
		var g:=gesture
		gesture=""
		if g=="card": _prepare(pending_key,false)
		elif g=="drop": _drop(e.position-global_position)
		elif g=="press":
			if pressed_idx<0: selected.clear()
			elif multi:
				if pressed_idx in selected: selected.erase(pressed_idx)
				else: selected.append(pressed_idx)
			else: selected=[pressed_idx]
			_refresh()

func _unhandled_key_input(event):
	if event is InputEventKey and event.pressed and not event.echo and not is_instance_valid(host.dialog):
		match event.keycode:
			KEY_Z: if event.ctrl_pressed or event.meta_pressed: _history(event.shift_pressed)
			KEY_Y: if event.ctrl_pressed: _history(true)
			KEY_DELETE,KEY_BACKSPACE:_remove()
			KEY_R:_transform(false)
			KEY_F:bench.reset()

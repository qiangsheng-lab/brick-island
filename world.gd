extends Control

const UI = preload("res://ui.gd")
const IntegrityHud=preload("res://integrity_hud.gd")
const WeaponHud=preload("res://weapon_hud.gd")
const Sim = preload("res://world_sim.gd")
const Stage = preload("res://world_stage.gd")
const Placement = preload("res://world_placement.gd")
const Catalog = preload("res://catalog.gd")
const Maps = preload("res://world_presets.gd")
const Courses = preload("res://world_courses.gd")
const SHALLOW_BRUSH := Placement.FORD
const EXTRA_GROUND = ["浅滩","碎石","冰面"]
const COLORS = ["37c3eb","86d664","ffd27e","b7ad9a","cfebf7","a66e55","309eda","8cd767","7ace66","bed0e0","93a6bc","abd96c","f7c481","acd782","e6bf82","56cbbb","a3acb2","84dafa"]
const ICON_DETAILS = [
	'<path d="M9 18h8m8 3h10M21 14h6" stroke="white" stroke-width="2"/>',
	'<path d="M19 20l-4-9 7 6 6-10-2 13" fill="#339349"/>',
	'<circle cx="19" cy="14" r="2" fill="#bc8440"/><circle cx="27" cy="19" r="2" fill="#bc8440"/>',
	'<path d="M10 15l21 11" stroke="white" stroke-width="2" stroke-dasharray="5 3"/>',
	'<path d="M11 19l9-15 8 12 5-4 3 8" fill="white"/>',
	'<ellipse cx="21" cy="17" rx="8" ry="4" fill="#80503b"/>',
	'<path d="M4 20l8 5L40 11l-8-4Z" fill="#975e39"/><path d="M8 16l8 4m-2-7l8 4m-2-7l8 4m-2-7l8 4" stroke="#ffd078" stroke-width="3"/>',
	'<path d="M18 19V9m10 6v-5" stroke="#48842d" stroke-width="3"/><circle cx="18" cy="8" r="5" fill="#ff5a79"/><circle cx="28" cy="8" r="4" fill="#ffe347"/>',
	'<path d="M20 20V7" stroke="#8a5431" stroke-width="4"/><path d="M9 13L20 1 31 13" fill="#128463"/><path d="M13 9L20 0 27 9" fill="#34b77b"/>',
	'<path d="M10 18L20 1 33 18Z" fill="#8a9ebc"/><path d="M15 10l5-9 7 10-6-3Z" fill="white"/>',
	'<path d="M9 18V5h5v5h5V5h5v5h5V5h5v13Z" fill="#627a94"/>',
	'<path d="M11 20V9h20v11" fill="white"/><path d="M7 11L21 0l14 11" fill="#ff653e"/><path d="M19 20v-8h6v8" fill="#935f39"/>',
	'<path d="M21 20V5" stroke="#334767" stroke-width="4"/><circle cx="21" cy="6" r="6" fill="#ffec61" stroke="#d49838"/>',
	'<path d="M10 21V8h22v13" fill="none" stroke="#757f9e" stroke-width="6"/>',
	'<path d="M13 21V8h15v13" fill="#f3ddac"/><path d="M9 10L20 0l12 10" fill="#d77d24"/>',
	'<path d="M8 17h8m2 4h8m-5-7h11" stroke="white" stroke-width="2"/><ellipse cx="15" cy="12" rx="5" ry="2" fill="#ffde9e"/>',
	'<path d="M7 16l3-3 6 1-2 3-5 1zm12 4 5-5 6 2-1 4-6 1zm-1-8 3-3 5 1-3 3z" fill="#586d80"/>',
	'<path d="M10 19l13-8m-6 10 13-8m-4 7 5-3" stroke="#f8ffff" stroke-width="2.4"/>']
static var tile_icons := {}

var host
var tab := ""
var board:Dictionary
var selected := 1
var team := 0
var kind := 0
var brush := 0
var building_parts := []
var building_id := ""
var stage = Stage.new()
var view := SubViewport.new()
var canvas := SubViewportContainer.new()
var hud := Control.new()
var sounds:=preload("res://world_audio.gd").new()
var undo_stack := []
var redo_stack := []
var painting := false
var panning := false
var last_index := -1
var changed := false
var _warned := false
var _visited := {}
var dragged := false
var start_pos := Vector2.ZERO
var family := false
var sim
var playing := false
var replaying := false
var speed := 1.0
var interval := 0.0
var closeup_button:Button
var _prior_camera:Dictionary={}
var focus_i := -1:
	set(value):
		if value!=focus_i and not _prior_camera.is_empty():_leave_closeup()
		focus_i=value
		if sim!=null and stage.is_inside_tree(): stage.show_guidance(sim,value)

var integrity_hud:IntegrityHud
var weapon_hud:WeaponHud
var pause_button:Button
var speed_button:Button
var blue_label:Label
var red_label:Label
var time_label:Label
var hint_label:Label
var unit_label:Label
var count_label:Label
var undo_button:Button
var redo_button:Button
var _modal:Control
var _resume_on_close:=false
var _touches := {}
var _multi := false


func setup(controller,section:String):
	host=controller
	tab=section
	if not host.data.world.has("tiles"):
		host.data.world=Sim.create_map()
		host.save()
	board=host.data.world
	if not host.data.has("world_teams"): host.data.world_teams=[{},{}]
	if int(board.mode)==2: kind=2
	_setup_stage()

# Navigation keeps editor choices in memory. Terrain and deployed works
# always come from the active profile, including edits made on the next page.
static func _terrain_key(data:Dictionary)->int:
	return hash([data.name,data.n,data.tiles,data.marks,data.weather,data.get("sites",{}),data.get("blueprints",{})])

func nav_state()->Dictionary:
	var under:={}
	for unit in board.units:
		var id:=int(unit[2])
		under[id]=int(board.tiles[id])
	return {"tab":tab,"selected":selected,"brush":brush,"panning":panning,
		"building_id":building_id,"building_parts":building_parts,
		"team":team,"kind":kind,"family":family,"mode":int(board.mode),
		"focus":stage.focus,"pitch":stage.pitch,"yaw":stage.yaw,"zoom":stage.zoom,
		"terrain":_terrain_key(board),"map_name":board.name,"n":board.n,"units":board.units.duplicate(true),
		"under":under,"undo":undo_stack,"redo":redo_stack}

# Undo records are full boards. After an edit on a different page, carry
# only the relevant layer over and stop at a map switch or a blocked cell.
func _merge_history(stack:Array,state:Dictionary)->Array:
	var valid:=[]
	if stack.is_empty():return valid
	var base:=board.duplicate(true)
	for i in range(stack.size()-1,-1,-1):
		var old:Dictionary=stack[i]
		var entry:Dictionary
		if tab=="map":
			if old.units!=state.units or int(old.mode)!=state.mode:break
			entry=old.duplicate()
			entry.units=base.units
			entry.mode=base.mode
		else:
			if _terrain_key(old)!=state.terrain:break
			entry=base.duplicate()
			entry.units=old.units
			entry.mode=old.mode
		var land:=entry.duplicate()
		land.units=[]
		var blocked:=false
		for unit in entry.units:
			var id:=int(unit[2])
			if id<0 or id>=land.tiles.size() or not Placement.deployment_error(land,id,int(unit[0]),int(unit[1])).is_empty():
				blocked=true
				break
		if blocked:break
		valid.push_front(entry)
	return valid

func restore_nav(state:Dictionary):
	if state.get("tab","")!=tab or round_active():return
	var same_land:bool=state.terrain==_terrain_key(board)
	var same_units:bool=board.units==state.units and int(board.mode)==state.mode
	# Undo can replace the entire Dictionary on either page. Compare the
	# map layout and formation separately to detect changes on either page.
	if not same_land and (not same_units or state.map_name!=board.name or state.n!=board.n):
		if tab=="battle":host.toast("地图已更换，请检查新地图上的布阵位置")
		return
	selected=state.selected
	brush=state.brush
	panning=state.panning
	building_id=state.building_id
	building_parts=state.building_parts
	if tab=="battle":board.mode=state.mode
	team=state.team
	kind=state.kind
	family=state.family
	if same_land and same_units:
		undo_stack=state.undo
		redo_stack=state.redo
	elif (tab=="map" and same_land) or (tab=="battle" and same_units):
		undo_stack=_merge_history(state.undo,state)
		redo_stack=_merge_history(state.redo,state)
	stage.focus=state.focus
	stage.pitch=state.pitch
	stage.yaw=state.yaw
	stage.zoom=state.zoom
	stage.update_camera()
	stage.deploy(_art(),team if family else -1)
	_draw_hud()
	if tab=="battle" and not same_land:
		for id in state.under:
			if int(board.tiles[id])==state.under[id]:continue
			stage.select(id)
			host.toast("第 %d 列第 %d 行的地形变了，已保留此处的布阵"%[id%stage.n+1,int(id/stage.n)+1])
			break

func _setup_stage():
	add_child(sounds)
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.stretch=true
	canvas.add_child(view)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_2X
	view.add_child(stage)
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

func _viewport_changed():
	if is_instance_valid(stage) and stage.is_inside_tree() and stage.n>0:
		stage.update_camera()

func _resize():
	canvas.offset_left=0 if sim!=null else 269
	_viewport_changed.call_deferred()

func _art() -> Dictionary:
	var chosen := []
	for t in 2:
		var side:Dictionary=host.data.world_teams[t]
		var work:Dictionary=host.data if side.is_empty() else side
		chosen.append({"parts":work.parts,"actor":work.actor,"program":work.program,"title":work.get("title","当前作品")})
	return {"teams":chosen}

func _snapshot() -> Dictionary:
	var s := _art().duplicate(true)
	s.map=board.duplicate(true)
	s.solid_scenery=true
	s.integrity=1
	s.seed=4729
	s.rules=host.rules().duplicate(true)
	for side in s.teams:
		var stats:Dictionary=host.stats(side.parts)
		side.stats={"speed":stats.speed,"grip":stats.grip,"power":stats.power}
		side.rules=host.rules(side.program).duplicate(true)
	return s

func _choose_work():
	var col:=_popup("蓝队的作品" if team==0 else "红队的作品")
	_label(col,"车辆、人物和移动程序随队伍切换。",18,"527092")
	_label(col,"双方共用当前关卡的计时、目标和事件。",17,"527092")
	var side:Dictionary=host.data.world_teams[team]
	_button(col,"跟随当前作品",_use_work.bind(-1),"primary" if side.is_empty() else "soft",0,54)
	_button(col,"选择内置车辆",_choose_car,"soft",0,51)
	var saved:Array=host.vault.profile().versions
	if saved.is_empty():
		_label(col,"打开作品库保存作品后，就能在这里选择。",16,"527092")
		return
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size.y=minf(330.0,60.0*saved.size())
	col.add_child(scroller)
	var list:=UI.vbox(6)
	scroller.add_child(list)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in saved.size():
		var entry:Dictionary=saved[i]
		var title:String=entry.name
		var stamp:String=entry.stamp
		var selected_style:="primary" if side.get("stamp","")==stamp else "soft"
		var b:=_button(list,title.left(10)+"   ·   "+stamp.substr(5,11),_use_work.bind(i),selected_style,0,54,17)
		b.clip_text=true

func _choose_car():
	var col:=_popup("蓝队 · 内置车辆" if team==0 else "红队 · 内置车辆")
	_label(col,"只替换本队的车辆，沿用本队的人物和程序，工坊作品保持不变。",17,"527092")
	Catalog.models(col,_use_car,"cars")

func _use_car(title:String,parts:Array):
	var prev:Dictionary=_art().teams[team]
	host.data.world_teams[team]={"title":title,"parts":parts.duplicate(true),
		"actor":prev.actor.duplicate(true),"program":prev.program.duplicate(true)}
	_close_popup()
	_refresh()

func _use_work(i:int):
	_close_popup()
	var ref:Dictionary={}
	if i>=0:
		var saved:Dictionary=host.vault.profile().versions[i]
		var work:Dictionary=saved.work
		ref={"parts":work.parts.duplicate(true),"actor":work.actor.duplicate(true),"program":work.program.duplicate(true),"title":saved.name,"stamp":saved.stamp}
	host.data.world_teams[team]=ref
	_refresh()

func _choose_building():
	var col:=_popup("布置积木建筑")
	_label(col,"轻触地图放下作品，占一格并阻挡通行。",17,"527092")
	_label(col,"在建筑上涂草坪就能移除，最多放 24 座。",16,"527092")
	_button(col,"用当前作品 · "+str(host.data.get("title","积木建筑")).left(10),_use_building.bind(-1),"primary",0,52)
	_button(col,"内置建筑和装饰",_choose_decor,"soft",0,51)
	var entries:Array=host.vault.profile().versions
	if entries.is_empty():
		_label(col,"从工坊保存更多房屋、城墙或装饰后就能选择。",16,"527092")
		return
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=minf(324.0,59.0*entries.size())
	col.add_child(scroll)
	var list:=UI.vbox(6)
	scroll.add_child(list)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in entries.size():
		var entry:Dictionary=entries[i]
		var title:String=entry.name
		var stamp:String=entry.stamp
		var b:=_button(list,title.left(10)+"   ·   "+stamp.substr(5,11),_use_building.bind(i),"soft",0,53,17)
		b.clip_text=true

func _choose_decor():
	var col:=_popup("内置建筑和装饰")
	_label(col,"选一个模型，再点地图上的陆地空位。滑翔机是静态展品。",17,"527092")
	Catalog.models(col,_building_brush,"decor")

func _use_building(i:int):
	var work:Dictionary=host.data if i<0 else host.vault.profile().versions[i].work
	_building_brush("",work.parts)

func _building_brush(_title:String,parts:Array):
	if parts.is_empty():
		host.toast("这个作品还没有积木")
		return
	building_parts=parts.duplicate(true)
	building_id=JSON.stringify(building_parts).sha256_text()
	_close_popup()
	_select_brush(21)

func _reject(index:int,reason:String):
	# Touchscreens have no hover. Leave the rejected cell marked until
	# the next gesture and explain only once per stroke.
	if _warned:return
	_warned=true
	stage.select(index,0,true)
	host.toast(reason)

func _stamp(index:int):
	if building_id.is_empty() or building_parts.is_empty():
		host.toast("请先选择一个作品")
		return
	var reason:=Placement.paint_error(board,index,Placement.STAMP)
	if not reason.is_empty():
		_reject(index,reason)
		return
	var sites:Dictionary=board.get("sites",{})
	if sites.get(str(index))==building_id:return
	if sites.size()>=24 and not sites.has(str(index)):
		host.toast("最多 24 座建筑，可以先用草坪移除")
		return
	_record()
	if host.has_method("earn"):host.earn("map")
	board.sites=sites
	if not board.has("blueprints"):board.blueprints={}
	board.sites[str(index)]=building_id
	board.blueprints[building_id]=building_parts.duplicate(true)
	var n:=int(board.n)
	board.tiles[index]=Placement.painted(int(board.tiles[index]),Placement.STAMP)
	var x:=index%n
	var z:=floori(float(index)/n)
	stage.chunk(x-x%16,z-z%16)
	_prune_structures()
	host.save()

func _prune_structures():
	for id in board.blueprints.keys():
		if not board.sites.values().has(id): board.blueprints.erase(id)
	stage.redraw_structures()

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

func _draw_hud():
	stage.select(-1)
	for child in hud.get_children():
		hud.remove_child(child)
		child.queue_free()
	if sim!=null:
		_sim_hud()
	else:
		var left = _make_panel(hud,18,18,267,-18,14)
		var col:=UI.vbox(6)
		left.add_child(col)
		if tab=="map": _map_palette(col)
		else: _deployment(col)
		_edit_tools()
	_camera_tools()

func _camera_tools():
	var p := _make_panel(hud,-80,143,-16,413 if sim!=null else 465,6)
	var col := UI.vbox(5)
	p.add_child(col)
	_act(col,"plus",func(): _zoom(1.26))
	_act(col,"minus",func(): _zoom(1/1.26))
	_act(col,"rotate",func(): stage.yaw+=PI/4; stage.update_camera())
	_act(col,"eye",func(): stage.pitch=1.558 if stage.pitch<1.45 else 0.88; stage.update_camera())
	if sim==null:
		_act(col,"hand",func(): panning=not panning; _draw_hud(),"","primary" if panning else "flat")
	_act(col,"reset",_recenter)

func _edit_tools():
	var row := _strip(_make_panel(hud,289,18,792,82,7))
	var title:String=board.name
	_act(row,"map",_choose_map,title,"soft")
	_button(row,Sim.WEATHER[int(board.weather)],_choose_weather,"white",93)
	row.add_child(UI.spacer())
	undo_button=_act(row,"undo",func(): _restore(true))
	redo_button=_act(row,"redo",func(): _restore(false))
	undo_button.disabled=undo_stack.is_empty()
	redo_button.disabled=redo_stack.is_empty()
	if tab=="map":
		var build:=_strip(_make_panel(hud,807,18,1002,82,7))
		var stamp:=_act(build,"cube",_choose_building,"放置建筑" if selected==21 and not panning else "我的建筑","primary" if selected==21 and not panning else "soft")
		stamp.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var detail:=_strip(_make_panel(hud,289,-85,851,-19,8))
		_act(detail,"pencil",func(): panning=false; _draw_hud(),"画笔","soft" if not panning else "white")
		var tip:="拖动查看地图，点画笔继续绘制" if panning else Placement.hint(selected)
		_label(detail,tip,17,"527092")
		detail.add_child(UI.spacer())
		_act(detail,"code",host.go.bind("code"),"写关卡规则","soft")
		var go:=UI.action("battle",host.go.bind("custom"),"用这张图布阵","orange",25,21)
		hud.add_child(go)
		go.set_anchors_preset(PRESET_BOTTOM_RIGHT)
		go.offset_left=-240
		go.offset_top=-84
		go.offset_right=-19
		go.offset_bottom=-20
	else:
		WeaponHud.deployment(self)
		var games:=_strip(_make_panel(hud,-183,18,-18,82,7))
		var play:=_act(games,"battle",host.go.bind("games"),"换玩法","dark")
		play.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var info:=_strip(_make_panel(hud,289,-84,815,-19,8))
		_act(info,"map",func(): host.go("map"),"修改地图","soft")
		_label(info,"拖动查看，轻触放置或替换单位",17,"527092")
		var prev:=UI.action("reset",func(): _begin(true),"上局回放","white",23,19)
		prev.disabled=not host.data.has("world_replay")
		hud.add_child(prev)
		prev.set_anchors_preset(PRESET_BOTTOM_RIGHT)
		prev.offset_left=-198
		prev.offset_top=-84
		prev.offset_right=-19
		prev.offset_bottom=-20

func _tile_icon(i:int):
	if not tile_icons.has(i):
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" width="42" height="40" viewBox="0 0 42 40"><path fill="#%s" d="M1 17L21 7l20 10v11L21 38 1 28Z"/><path d="M1 17l20 10v11L1 28Z" fill="#162433" opacity=".15"/><path d="M21 27l20-10v11L21 38Z" fill="#162433" opacity=".30"/>%s</svg>' % [COLORS[i],ICON_DETAILS[i]]
		var img:=Image.new()
		img.load_svg_from_string(svg,2.0)
		img.resize(36,33,Image.INTERPOLATE_LANCZOS)
		tile_icons[i]=ImageTexture.create_from_image(img)
	return tile_icons[i]

func _map_palette(col):
	var heading := _strip(col)
	_label(heading,"地形画笔",22,"213453",true)
	heading.add_child(UI.spacer())
	_label(heading,"%d × %d"%[board.n,board.n],16,"6b82a1")
	var grid:=_grid(col,4)
	for i in [0,SHALLOW_BRUSH,Placement.ICE,6,1,2,4,5,3,Placement.GRAVEL,7,8,9,10,11,12,13,14]:
		var label:String=EXTRA_GROUND[i-SHALLOW_BRUSH] if i>=SHALLOW_BRUSH else Sim.BRUSHES[i]
		var b:=_button(grid,label,_select_brush.bind(i),"primary" if selected==i and not panning else "soft",51,60,16)
		b.icon=_tile_icon(Sim.BRUSHES.size()+i-SHALLOW_BRUSH if i>=SHALLOW_BRUSH else i)
		for tag in ["normal","hover","pressed","hover_pressed","focus"]:
			b.add_theme_color_override("icon_"+tag+"_color",Color.WHITE)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("h_separation",0)
		b.add_theme_constant_override("v_separation",0)
		for tag in ["normal","hover","pressed","disabled"]:
			var style=b.get_theme_stylebox(tag)
			style.content_margin_top=0
			style.content_margin_bottom=0
			style.content_margin_left=1
			style.content_margin_right=1
	var help:=_label(grid,"深水架桥\n浅滩慢行",13,"527092")
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	help.custom_minimum_size.x=52
	_label(col,"高度与地标",17,"6983a0",true)
	var elevation:=_grid(col,3)
	var names:=["抬高","降低","平整","蓝堡","红堡","水晶"]
	for j in names.size():
		var f := _button(elevation,names[j],_select_brush.bind(15+j),"primary" if selected==15+j and not panning else "soft",70,46,17)
		if selected!=15+j and j>=3:
			f.add_theme_color_override("font_color",Color(["2661dc","e9484c","9455dc"][j-3]))
	_label(col,"画笔大小",17,"6983a0",true)
	var row:=_strip(col)
	for j in 3:
		_button(row,"%d 格"%(2*j+1),_radius.bind(j),"dark" if brush==j else "soft",0,45,17)
	_expand(col)
	_button(col,"新建 / 切换地图",_choose_map,"soft",0,50,18)

func _select_brush(i:int):
	selected=i
	panning=false
	last_index=-1
	_warned=false
	_draw_hud()

func _radius(i:int):
	brush=i
	panning=false
	_draw_hud()

func _rule_text() -> String:
	var r:Dictionary=host.rules()
	if _on_course(board):
		return "开始推演后自动跟车。点「队伍作品」可换车，点「轮履特写」看传动。"
	match int(board.mode):
		0: return "把岛上的水晶送回城堡，先收集 %d 颗的一方获胜。"%int(r.goal)
		1: return "到达水晶岛的单位每秒积 1 分，先拿 %d 分获胜。"%int(r.goal)
		2: return "每 %d 秒来一波云团，守住 %d 波。漏掉 5 只就失败。"%[int(r.wave),int(r.goal)]
		3: return "蓝队运回 %d 批建材，在水晶岛旁搭建一座桥。"%mini(3,int(r.goal))
	return "观察队伍往返岛屿。没有时间限制，随时暂停修改。"

func _deployment(col):
	var mode := int(board.mode)
	_label(col,"选择任务",21,"213453",true)
	var pick := _strip(col)
	_button(pick,Sim.MODES[mode],_choose_mode,"dark",0,50,20)
	_act(pick,"down",_choose_mode,"","soft")
	var brief:=_label(col,_rule_text(),17,"527092")
	brief.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	brief.custom_minimum_size.y=80
	_button(col,"调整关卡程序",host.go.bind("code"),"soft",0,48,17)
	_label(col,"队伍布阵",21,"213453",true)
	var row:=_strip(col)
	for t in 2:
		var b:=_button(row,"蓝队" if t==0 else "红队",_choose_team.bind(t),"primary" if team==t else "soft")
		if t==1 and team==1:
			b.add_theme_stylebox_override("normal",UI.box("ef655e",13))
		b.disabled=(family and t!=team) or (mode in [2,3] and t==1)
	var g:=_grid(col,2)
	for j in Sim.UNITS.size():
		var b:=_button(g,Sim.UNITS[j],_choose_unit.bind(j),"primary" if kind==j else "soft",107,56,17)
		b.disabled=mode==2 and j!=2
	var d:=_strip(col)
	_button(d,"移除",_choose_unit.bind(-1),"dark" if kind==-1 else "soft")
	_button(d,"清空己方",_clear_side,"soft")
	count_label=_label(col,"",17,"527092")
	_count_units()
	var team_title:String=host.data.world_teams[team].get("title","当前作品")
	_button(col,"队伍作品  ·  "+team_title.left(6),_choose_work,"soft",0,45,16)
	var tip:="泡泡塔能消耗对方耐久"
	if mode==2:tip="在路边放泡泡塔收集云团"
	elif mode==3:tip="运输建材时不会受到伤害"
	_label(col,tip,16,"6983a0")
	_expand(col)
	if mode not in [2,3]:
		_button(col,"退出轮流布阵" if family else "家庭轮流布阵",_family_toggle,"soft",0,49,18)
	_button(col,"交给红队" if family and team==0 else "开始推演",_launch,"orange",0,61,22)

func _choose_team(t:int):
	team=t
	_draw_hud()

func _choose_unit(u:int):
	kind=u
	panning=false
	_draw_hud()

func _count_units():
	var count:=0
	for u in board.units:
		if int(u[0])==team:count+=1
	count_label.text=("全队合计  %d / 12" if int(board.mode)==2 else "已放置  %d / 12")%count

func _clear_side():
	_record()
	for j in range(board.units.size()-1,-1,-1):
		var u:Array=board.units[j]
		if int(u[0])==team and (int(board.mode)!=2 or int(u[1])==2): board.units.remove_at(j)
	_refresh()

func _family_toggle():
	family=not family
	team=0
	_refresh()
	if family: host.toast("请蓝队先布阵，准备好后传递平板")

func _launch():
	if family and team==0:
		team=1
		undo_stack.clear()
		redo_stack.clear()
		_refresh()
		var col:=_popup("轮到红队了",true)
		_label(col,"请把平板交给下一位指挥官",21,"527092")
		_button(col,"红队准备好了",_close_popup,"primary",0,57)
	else: _begin(false)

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
	if _resume_on_close:
		_resume_on_close=false
		if sim!=null and sim.result.is_empty():
			playing=true
			pause_button.text="暂停"

func _choose_mode():
	var col:=_popup("推演任务")
	for j in Sim.MODES.size():
		_button(col,Sim.MODES[j],_set_mode.bind(j),"primary" if int(board.mode)==j else "soft",0,56,20)

func _set_mode(j:int):
	_close_popup()
	_record()
	board.mode=j
	family=false
	team=0
	kind=2 if j==2 else 0
	_refresh()

func _choose_map(n:=0):
	if n==0:n=int(board.n)
	var col:=_popup("地图工作台")
	var head:=col.get_child(0)
	var slots:=_act(head,"folder",_choose_slots,"我的收藏","soft")
	head.move_child(slots,-2)
	var sections:=UI.hbox(24)
	col.add_child(sections)
	var maps:=UI.vbox(12)
	sections.add_child(maps)
	var sizes:=_strip(maps)
	_label(sizes,"主题地图",22,"213453",true)
	sizes.add_child(UI.spacer())
	_label(sizes,"边长",17,"527092")
	for side in [32,64,128]:
		_button(sizes,"%d 格"%side,_choose_map.bind(side),"primary" if side==n else "soft",95)
	var choices:=Catalog.grid(maps,4,10)
	for i in Maps.NAMES.size()+2:
		var title:String=["双岛争夺赛","空白草原"][i] if i<2 else Maps.NAMES[i-2]
		var tip:String=["跨过木桥，争夺河心水晶","自由画河、铺路、造小镇"][i] if i<2 else Maps.TIPS[i-2]
		var choose:=_new_map.bind(n,i==1) if i<2 else _new_theme.bind(i-2,n)
		Catalog.card(choices,title,tip,Catalog.preview(Catalog.LAND_ART,i),choose,Vector2(205,174))
	var courses:=UI.vbox(8)
	sections.add_child(courses)
	_label(courses,"地图试车    ·    32 × 32",21,"213453",true)
	_course_choices(courses)
	_label(col,"点选地图即可载入，切换后可撤销。想长期保留当前地图，请先点「我的收藏」。",17,"527092")

func open_courses():
	var col:=_popup("地图试车   ·   选择路线")
	_label(col,"选一张 32 × 32 的地图，先编辑，再用「自由世界」试车。",17,"527092")
	_course_choices(col)
	_label(col,"会替换当前地图，可撤销。想保留原图，先保存到收藏。",17,"527092")
	_act(col,"folder",_choose_slots,"我的收藏","soft",50)

func _course_choices(courses:Control):
	for i in Courses.NAMES.size()+1:
		var title:String="涉水试车场" if i==0 else Courses.NAMES[i-1]
		var tip:String="对比人和车经过浅滩的速度" if i==0 else Courses.TIPS[i-1]
		Catalog.card(courses,title,tip,Catalog.preview(Catalog.LAND_ART,Maps.NAMES.size()+2+i),
			_new_course.bind(i-1),Vector2(360,73),"e7f7f3",false,true)

func _choose_slots():
	var col:=_popup("我的收藏")
	_act(col,"back",_choose_map,"返回地图工作台","soft")
	for j in 3:
		var mem:Dictionary=host.data.get("island_%d"%j,{})
		var row:=_strip(col)
		var title:String=("%s  ·  %d 格"%[mem.name,mem.n] if not mem.is_empty() else "空白位置")
		var open:=_button(row,"%d   %s"%[j+1,title],_load_slot.bind(j),"soft")
		open.disabled=mem.is_empty()
		_button(row,"保存到这里",_save_slot.bind(j),"primary",125,48,17)

func _save_slot(i:int):
	_close_popup()
	if host.data.has("island_%d"%i):
		var col:=_popup("替换第 %d 张收藏地图？"%(i+1))
		_button(col,"确认替换",_store_slot.bind(i),"orange",0,56)
	else: _store_slot(i)

func _store_slot(i:int):
	_close_popup()
	host.data["island_%d"%i]=board.duplicate(true)
	host.save()
	host.toast("地图已收藏")

func _load_slot(i:int):
	_replace_map(host.data["island_%d"%i].duplicate(true))

func _new_map(n:int,blank:bool):
	_replace_map(Sim.create_map(n,blank))

func _new_theme(index:int,n:int):
	_replace_map(Maps.create(index,n))

func _new_course(index:=-1):
	_replace_map(Sim.create_course() if index<0 else Courses.create(index))
	host.toast("点「用这张图布阵」，选「自由世界」开始试车" if tab=="map" else "点「开始推演」跟随试车，也可以先换队伍作品")

func _replace_map(next:Dictionary):
	_close_popup()
	_record()
	# Choosing terrain from deployment should keep the task the player
	# just picked. Dedicated driving routes always open in free play.
	if tab=="battle" and not _on_course(next):next.mode=board.mode
	board=next
	_rebuild(true)

func _on_course(data:Dictionary)->bool:
	return int(data.mode)==4 and (data.name=="涉水试车场" or data.name in Courses.NAMES)

func _choose_weather():
	var col:=_popup("天气和光线")
	var g:=_grid(col,2)
	for j in Sim.WEATHER.size():
		_button(g,Sim.WEATHER[j],_set_weather.bind(j),"primary" if int(board.weather)==j else "soft",209,68,19)

func _set_weather(j:int):
	_close_popup()
	_record()
	board.weather=j
	stage.set_weather(j)
	host.save()
	_draw_hud()

func _record():
	undo_stack.append(board.duplicate(true))
	if undo_stack.size()>24: undo_stack.pop_front()
	redo_stack.clear()
	if is_instance_valid(undo_button): undo_button.disabled=false
	if is_instance_valid(redo_button): redo_button.disabled=true

func _restore(back:bool):
	var src:Array=undo_stack if back else redo_stack
	var dst:Array=redo_stack if back else undo_stack
	if src.is_empty(): return
	dst.append(board.duplicate(true))
	var old_n:=int(board.n)
	# Rebased records may share a terrain layer. Edit an independent copy.
	board=src.pop_back().duplicate(true)
	_rebuild(old_n!=int(board.n))

func _rebuild(reset:bool):
	last_index=-1
	changed=false
	_warned=false
	host.data.world=board
	if int(board.mode) in [2,3]:
		team=0
		family=false
	if int(board.mode)==2: kind=2
	stage.load_world(board,reset)
	_refresh()

func _refresh():
	stage.deploy(_art(),team if family else -1)
	host.save()
	_draw_hud()

func _zoom(factor:float):
	stage.zoom=clampf(stage.zoom*factor,0.72,minf(stage.n/3.3,28.0))
	stage.update_camera()

func _recenter():
	focus_i=-1
	stage.recenter()
	if sim!=null:_update_score()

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

func _interact(e:InputEvent):
	if is_instance_valid(_modal): return
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index]=e.position
			if _touches.size()>=2:
				_multi=true
				if changed: host.save()
				changed=false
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
			changed=false
			_warned=false
			last_index=-1
		elif painting:
			painting=false
			if not dragged and not panning:
				var i:int=stage.pick(e.position)
				if sim!=null: _follow_nearest(e.position)
				elif i>=0 and tab=="map": _paint(i)
				elif i>=0: _place(i)
			if changed: host.save()
			changed=false
	if e is InputEventMouseMotion:
		var index:int=stage.pick(e.position)
		if sim==null and not panning:
			var wide:=tab=="map" and (selected<Placement.FIRST_MARK or selected>=SHALLOW_BRUSH)
			var invalid:=false
			if index>=0:
				var reason:=Placement.paint_error(board,index,selected) if tab=="map" else _deployment_error(index)
				invalid=not reason.is_empty()
			stage.select(index,brush if wide else 0,invalid)
		if not painting: return
		if e.position.distance_to(start_pos)>6: dragged=true
		if not dragged: return
		if (e.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0:
			stage.yaw-=e.relative.x*0.009
			stage.pitch=clampf(stage.pitch+e.relative.y*0.008,0.38,1.565)
			stage.update_camera()
		elif sim!=null or tab!="map" or panning:
			_move_drag(e.position-e.relative,e.position)
		elif index>=0 and (selected<18 or selected>=SHALLOW_BRUSH):
			_paint(index)

func _start_change():
	# Delay the snapshot until the first actual edit. A rejected tap must
	# leave both history stacks and the map achievement untouched.
	if changed:return
	_record()
	changed=true
	if host.has_method("earn"):host.earn("map")

func _paint(index:int):
	if index<0 or index>=board.tiles.size() or index==last_index:return
	if selected==Placement.STAMP:
		_stamp(index)
		return
	if selected>=Placement.FIRST_MARK and selected<Placement.STAMP:
		var reason:=Placement.paint_error(board,index,selected)
		if not reason.is_empty():
			_reject(index,reason)
			return
		_start_change()
		board.marks[selected-Placement.FIRST_MARK]=index
		stage.redraw_marks()
		return
	var n:=int(board.n)
	var affected:Dictionary={}
	var update_buildings:=false
	var update_heights:=false
	var from:=index if last_index<0 else last_index
	var count:=maxi(1,maxi(absi(index%n-from%n),absi(floori(float(index)/n)-floori(float(from)/n))))
	# A wide elevation stroke must not raise the same cell again on
	# each pointer event. Keep the set until the stroke ends.
	if last_index<0:_visited.clear()
	for k in range(1,count+1):
		var cx:=roundi(lerpf(from%n,index%n,float(k)/count))
		var cz:=roundi(lerpf(floorf(float(from)/n),floorf(float(index)/n),float(k)/count))
		for z in range(maxi(0,cz-brush),mini(n,cz+brush+1)):
			for x in range(maxi(0,cx-brush),mini(n,cx+brush+1)):
				var id:=x+z*n
				if _visited.has(id):continue
				_visited[id]=true
				var old:=int(board.tiles[id])
				var next:=Placement.painted(old,selected)
				if old==next:continue
				var reason:=Placement.paint_error(board,id,selected)
				if not reason.is_empty():
					_reject(id,reason)
					continue
				_start_change()
				if old%20==Sim.BUILDING:
					update_buildings=true
					if next%20!=Sim.BUILDING:board.sites.erase(str(id))
				board.tiles[id]=next
				if Sim.y(old)!=Sim.y(next):update_heights=true
				affected[Vector2i(x-x%16,z-z%16)]=true
				# A riverbank can change bridge rails across a chunk edge.
				if old==0 or next==0:
					for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						var q:Vector2i=Vector2i(x,z)+offset
						if q.x<0 or q.y<0 or q.x>=n or q.y>=n:continue
						if int(board.tiles[q.y*n+q.x])==Placement.BRIDGE:
							affected[Vector2i(q.x-q.x%16,q.y-q.y%16)]=true
	last_index=index
	for area in affected:stage.chunk(area.x,area.y)
	if update_buildings:_prune_structures()
	if update_heights:
		stage.redraw_marks()
		for u in stage.pawns:
			var p:Vector3=u.root.position
			u.root.position=stage.cell(roundi(p.z)*n+roundi(p.x))

func _deployment_error(index:int)->String:
	return Placement.deployment_error(board,index,team,kind)

func _place(index:int):
	if index<0 or index>=board.tiles.size():return
	var reason:=_deployment_error(index)
	if not reason.is_empty():
		_reject(index,reason)
		return
	var count:=0
	var prior:=-1
	for j in board.units.size():
		var u:Array=board.units[j]
		if int(u[0])!=team:continue
		count+=1
		if int(board.mode)==2 and int(u[1])!=2:continue
		if int(u[2])==index:prior=j
	if kind==-1 and prior==-1:
		host.toast("请点选己方单位脚下的底座")
		return
	if count>=12 and prior==-1:
		host.toast("全队已满，可切换任务移除其他单位" if int(board.mode)==2 else "每队最多 12 个单位")
		return
	if prior>=0 and int(board.units[prior][1])==kind:return
	_record()
	if prior>=0:board.units.remove_at(prior)
	if kind!=-1:board.units.append([team,kind,index])
	stage.deploy(_art(),team if family else -1)
	_count_units()
	host.save()

func _begin(replay:bool):
	var start:Dictionary=host.data.get("world_replay",{}).duplicate(true) if replay else _snapshot()
	if start.is_empty(): return
	if replay and not start.has("integrity"):start.integrity=0
	if start.rules.get("error","")!="": host.toast("程序有错误，请先到编程界面检查")
	var running=Sim.new()
	running.start(start,replay and not start.get("solid_scenery",false))
	if running.mode==2 and running.shortest(int(running.board.marks[1]),int(running.board.marks[0])).is_empty():
		host.toast("两座城堡之间没有路，请先到地图搭一座桥")
		return
	if running.mode!=2:
		var moving:=false
		for u in running.units:
			if int(u.kind)!=2: moving=true
		if not moving:
			host.toast("请先放置小队员或运输车")
			return
	if not replay:
		if host.has_method("earn"): host.earn("battle")
		host.data.world_replay=start
		host.save()
	_run_sim(running,replay)

func _run_sim(running,replay:bool):
	var entering:=not round_active()
	family=false
	sounds.reset()
	sim=running
	speed=1.0
	interval=0.0
	replaying=replay
	playing=true
	focus_i=-1
	_resize()
	stage.load_world(sim.board,true)
	stage.remove_pawns()
	stage.apply_sim(sim)
	_draw_hud()
	if entering:_refresh_header()
	if _on_course(sim.board):
		for i in sim.units.size():
			if sim.units[i].kind==0:
				_focus(i)
				if sim.units[i].speed<=0.01:host.toast("车辆没有动力，返回布阵后可在「队伍作品」换车")
				break

func round_active()->bool:
	return sim!=null

func _refresh_header():
	if host.has_method("refresh_header"):host.refresh_header()

func cancel_tool()->bool:
	if is_instance_valid(_modal):_close_popup()
	elif not _prior_camera.is_empty():_toggle_closeup()
	elif round_active():_request_stop()
	elif tab in ["map","battle"] and panning:
		panning=false
		_draw_hud()
	else:return false
	return true

func _request_stop():
	if not sim.result.is_empty():
		_stop()
		return
	var col:=_popup("退出回放？" if replaying else "返回布阵？")
	_resume_on_close=playing
	playing=false
	pause_button.text="继续"
	sounds.reset()
	stage.weather_clock(0.0)
	var status:="回放已暂停。返回后不会保存播放位置。" if replaying else "对局已暂停。返回后保留布阵，本局进度会丢失。"
	var note:="你可以从头看回放，但不能从这里接着玩。"
	if tab in ["armor","campaign"]:
		note="在本次布阵页可以从头看回放，不能接着玩。"
	_label(col,status,19,UI.NAVY,true)
	_label(col,note,18,"527092")
	var actions:=_strip(col)
	_button(actions,"确认返回布阵",_stop,"soft",0,55,19)
	_button(actions,"继续回放" if replaying else "继续对局",_resume_round,"primary",0,55,19)

func _resume_round():
	_resume_on_close=true
	_close_popup()

func _stop():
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

func _sim_title()->String:
	return str(sim.board.name) if _on_course(sim.board) else Sim.MODES[sim.mode]

func _sim_hud():
	integrity_hud=null
	if sim.mode!=3 and int(sim.snap.get("integrity",0))>0:
		integrity_hud=IntegrityHud.new()
		hud.add_child(integrity_hud)
		integrity_hud.setup(self)
	var panel:=_make_panel(hud,0,17,0,83,8)
	panel.anchor_left=0.5
	panel.anchor_right=0.5
	panel.offset_left=-306
	panel.offset_right=306
	var top:=_strip(panel)
	blue_label=_label(top,"蓝队  0",24,"246ce2",true)
	blue_label.custom_minimum_size.x=133
	blue_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(UI.spacer())
	time_label=_label(top,"00:00",22,"213453",true)
	top.add_child(UI.spacer())
	red_label=_label(top,"0  红队",24,"f46659",true)
	red_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	red_label.custom_minimum_size.x=133
	var info:=_make_panel(hud,18,18,262,224,15)
	var c:=UI.vbox(5)
	info.add_child(c)
	_label(c,("回放 · " if replaying else "")+_sim_title(),20,"213453",true)
	hint_label=_label(c,"",17,"527092")
	hint_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size.y=58
	unit_label=_label(c,"点选单位跟随",16,"246ce2")
	unit_label.custom_minimum_size.y=66
	unit_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	weapon_hud=WeaponHud.new()
	hud.add_child(weapon_hud)
	_playback_bar()
	_update_score()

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
	_button(row,"单步",_single_step,"soft",96,54)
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
	for j in range(maxi(0,sim.events.size()-10),sim.events.size()):
		var event:Array=sim.events[j]
		_label(col,"%s     %s"%[_format_time(floori(float(event[0])/10)),event[1]],17,"527092")
	_button(col,"返回推演",_close_popup,"primary")

func _toggle_pause():
	if not sim.result.is_empty():
		_begin(true)
		return
	playing=not playing
	if not playing:sounds.reset()
	pause_button.text="暂停" if playing else "继续"

func _single_step():
	if playing: _toggle_pause()
	_advance()
	# A manual step displays the endpoint. Resume at that endpoint instead
	# of replaying a fraction of the step we just showed.
	interval=Sim.STEP

func _cycle_speed():
	speed=0.5 if speed==4.0 else speed*2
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

func _update_score():
	if is_instance_valid(integrity_hud):integrity_hud.refresh()
	weapon_hud.refresh(sim.units,focus_i)
	blue_label.text="蓝队   %d"%sim.score[0]
	red_label.text="%d   红队"%sim.score[1]
	time_label.text=_format_time(sim.remaining())+"   /   %d 分"%sim.goal
	if sim.mode==2:
		time_label.text="第 %d / %d 波"%[sim.waves_sent,sim.goal]
		blue_label.text="收集   %d"%sim.score[0]
		red_label.text="%d / 5  漏过"%sim.score[1]
	if sim.mode==3:
		red_label.text="工程队"
		time_label.text=_format_time(sim.remaining())+"   /   %d 批"%sim.goal
	if sim.mode==4: time_label.text=_format_time(floori(float(sim.ticks)/10))
	hint_label.text=sim.last_event
	unit_label.text="点选单位查看状态\n拖动地图取消跟随"
	if focus_i>=0:
		var u:Dictionary=sim.units[focus_i]
		var title:String="云团" if u.kind==4 else Sim.UNITS[u.kind]
		var pawn:Dictionary=stage.pawns[focus_i]
		var velocity:float=pawn.from.distance_to(pawn.target)/Sim.STEP if u.active else 0.0
		var state:String=u.state if u.active else "已离场"
		if u.active and u.kind in [0,1,3]:
			var tile:=int(sim.board.tiles[roundi(u.pos.z)*sim.n+roundi(u.pos.x)])%20
			var label:String=EXTRA_GROUND[tile-Sim.SHALLOW] if tile>=Sim.SHALLOW else Sim.BRUSHES[tile]
			state=label+" "+state
		unit_label.text="%s%s  ·  %s\n速度 %.1f 格/秒  ·  得分 %d"%["蓝队" if u.team==0 else "红队",title,state,velocity,u.delivered]

func _process(dt:float):
	if sim==null:return
	if not playing or is_instance_valid(_modal) or is_instance_valid(host.get("dialog")):
		stage.weather_clock(0.0)
		sounds.sync(sim,stage.pawns,focus_i,speed,false)
		return
	stage.weather_clock(speed)
	interval+=minf(dt,0.5)*speed
	while interval>=Sim.STEP and playing:
		interval-=Sim.STEP
		_advance(true)
	if playing:
		stage.between(sim,interval/Sim.STEP)
		if focus_i>=0: stage.follow(focus_i)
	sounds.sync(sim,stage.pawns,focus_i,speed,playing and host.vault.store.get("sound",false))

func _advance(interpolate:=false):
	if not sim.result.is_empty(): return
	sim.step()
	# Fast-forward can run several ticks per render. Only draw the final
	# interpolated pose, except when single-stepping or ending the game.
	stage.apply_sim(sim,not interpolate or not sim.result.is_empty())
	if focus_i>=0:
		stage.show_guidance(sim,focus_i)
		stage.follow(focus_i)
	_update_score()
	if not sim.result.is_empty():
		playing=false
		pause_button.text="回放"
		_round_result()

func _round_result():
	var col:=_popup(sim.result)
	_label(col,"%s     %d : %d     用时 %s"%[Sim.MODES[sim.mode],sim.score[0],sim.score[1],_format_time(floori(float(sim.ticks)/10))],20,"527092")
	if not replaying:
		var previous:Dictionary=host.data.get("world_result",{})
		if not previous.is_empty() and int(previous.mode)==sim.mode:
			_label(col,"上次成绩    %d : %d     用时 %s"%[previous.blue,previous.red,_format_time(int(previous.time))],17,"6983a0")
		host.data.world_result={"mode":sim.mode,"blue":sim.score[0],"red":sim.score[1],"time":floori(float(sim.ticks)/10)}
		host.save()
	_button(col,"再看回放",func(): _close_popup(); _begin(true),"soft",0,55)
	_button(col,"返回布阵",_stop,"primary",0,55)

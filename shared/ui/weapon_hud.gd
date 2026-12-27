extends PanelContainer
## A read-only instrument panel for one vehicle or defence tower.
const UI=preload("res://shared/ui/ui.gd")
const B=preload("res://shared/rendering/bricks.gd")
const W=preload("res://core/weapons/weapons.gd")
var unit_id:=-1
var _body:=UI.vbox(6)
var _meters:={}
var _stats:Label
var _title:Label

static func _icon(parent:Control,key:String,width:int):
	var pic:=TextureRect.new()
	pic.custom_minimum_size=Vector2(width,width*.7)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture=B.thumb(key)
	pic.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(pic)

static func deployment(page):
	var team:int=page.team
	var mode:int=page.board.mode
	var work:Dictionary=page._art().teams[team]
	var guns:=W.equipped(work.parts)
	var rules:Dictionary=page.host.rules(work.program)
	var on:=W.active(guns,rules.weapon,mode)
	var panel:PanelContainer=page._make_panel(page.hud,807,18,1038,82,7)
	var row:HBoxContainer=page._strip(panel)
	var title:="塔防武器" if mode==2 else "车载武器"
	var label:=title+"  ·  %d / %d"%[on.size(),guns.size()] if guns.size() else title+"  ·  去装备"
	if mode==3:label="建材运输  ·  停用武器"
	var show:=_details.bind(page,work,rules,guns,on)
	var button:Button=page._act(row,"battle",show,label,"soft" if on.is_empty() else "primary")
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func _details(page,work:Dictionary,rules:Dictionary,guns:Array,on:Array):
	var team:int=page.team
	var defense:bool=page.board.mode==2
	var col:VBoxContainer=page._popup(("蓝队" if team==0 else "红队")+("  ·  塔防武器" if defense else "  ·  车载武器"))
	var own:bool=page.host.data.world_teams[team].is_empty()
	var summary:="跟随工坊作品" if own else "独立队伍作品"
	page._label(col,"%s    ·    %s    ·    %s"%[summary,W.MODES[rules.weapon],W.AIM[rules.aim]],18,"2262ba",true)
	for key in W.SPECS:
		var row:HBoxContainer=page._strip(col)
		_icon(row,key,70)
		var words:=UI.vbox(1)
		words.custom_minimum_size.x=280
		row.add_child(words)
		var spec:Dictionary=W.SPECS[key]
		var name_:String=spec.name
		if spec.get("damage",0)>0:name_+="  ·  %d 点伤害"%spec.damage
		page._label(words,name_,19,UI.NAVY,true)
		page._label(words,W.describe(key),16,"4a6281")
		var state:="已启用" if key in on else ("程序停用" if key in guns else "未装备")
		if key not in guns and work.parts.any(func(p):return p.kind==key):state="未通电"
		if defense and key=="shield_emitter":state="限车辆"
		if page.board.mode==3:state="任务停用"
		page._label(row,state,18,"098167" if key in on else "687f99",true)
	var note:="运输车自动瞄准，命中后减速并消耗耐久或体力。\n同类武器共用冷却，多种减速只取最强效果。"
	if defense:note="泡泡塔每击造成 24 点伤害，还能搭配已启用的炮。\n加强云会反击。点选受损的泡泡塔可原地维修。"
	if page.board.mode==3:note="建材运输时，车载武器和护盾暂停工作。"
	if not own:note+="\n本队使用独立作品。点「切换作品」可恢复跟随工坊。"
	elif not team and page.host.data.world_teams[1].is_empty() and not defense and page.board.mode!=3:
		note+="\n两队都在用工坊作品。可以给其中一队单独换车。"
	page._label(col,note,17,"465f7e")
	var actions:HBoxContainer=page._strip(col)
	page._button(actions,"切换作品",page._choose_work,"soft",0,53)
	if own:
		page._button(actions,"武器编程",func():page.host.go("code");page.host.page._set_category(1),"soft",0,53)
		page._button(actions,"工坊改装",func():page.host.go("build");page.host.page._select_category("武器"),"primary",0,53)
	else:page._button(actions,"返回布阵",page._close_popup,"primary",0,53)

func _init():
	add_theme_stylebox_override("panel",UI.pad(UI.box("ffffffee",18,"",1,7),14))
	add_child(_body)
	position=Vector2(18,237)
	custom_minimum_size.x=244
	hide()

func refresh(units:Array,index:int):
	if index<0:
		for u in units:
			if u.active and not u.weapons.is_empty():
				index=u.id
				break
	if index<0 or index>=units.size() or units[index].weapons.is_empty() or not units[index].active:
		hide()
		return
	show()
	var unit:Dictionary=units[index]
	if unit_id!=index or _meters.keys()!=unit.weapons:
		unit_id=index
		_rebuild(unit)
	_stats.text="已发射 %d 次    拦截 %d 次"%[unit.shots,unit.blocks]
	for key in unit.weapons:
		var ticks:int=unit.weapon_cool[key]
		var pair:Array=_meters[key]
		pair[0].value=W.SPECS[key].cooldown-ticks
		if unit.get("offline",false) or key in unit.get("disabled_weapons",[]):
			pair[0].value=0
			pair[1].text="停机" if unit.get("repair",0)>0 else "断联"
			pair[1].add_theme_color_override("font_color",Color("cf5333"))
			continue
		pair[1].text="就绪" if ticks==0 else "%.1f 秒"%(ticks*.1)
		pair[1].add_theme_color_override("font_color",Color("0b856c" if ticks==0 else "5c7190"))

func show_priority(unit:Dictionary,priority:String):
	_title.text=_heading(unit)+"  ·  "+(W.AIM[unit.aim] if priority.is_empty() else priority)

func _heading(unit:Dictionary)->String:
	return ("蓝队" if unit.team==0 else "红队")+("泡泡塔" if unit.kind==2 else "运输车")

func _rebuild(unit:Dictionary):
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_meters.clear()
	_title=UI.label(_heading(unit)+"  ·  "+W.AIM[unit.aim],17,UI.NAVY,true)
	_body.add_child(_title)
	for key in unit.weapons:
		var row:=UI.hbox(5)
		_body.add_child(row)
		_icon(row,key,49)
		var info:=UI.vbox(3)
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var line:=UI.hbox()
		info.add_child(line)
		var spec:Dictionary=W.SPECS[key]
		line.add_child(UI.label(spec.short,16,UI.NAVY,true))
		line.add_child(UI.spacer())
		var time:=UI.label("",16)
		line.add_child(time)
		var bar:=ProgressBar.new()
		bar.max_value=spec.cooldown
		bar.show_percentage=false
		bar.custom_minimum_size.y=7
		bar.add_theme_stylebox_override("background",UI.box("e4eef7",5))
		bar.add_theme_stylebox_override("fill",UI.box(spec.color,5))
		info.add_child(bar)
		_meters[key]=[bar,time]
	_stats=UI.label("",16,"456080")
	_body.add_child(_stats)
	reset_size()

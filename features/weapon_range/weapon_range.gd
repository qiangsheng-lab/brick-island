extends VBoxContainer
## A read-only preview until the player chooses to install a module.
signal chosen(weapon:String)
const UI=preload("res://shared/ui/ui.gd")
const W=preload("res://core/weapons/weapons.gd")
const B=preload("res://shared/rendering/bricks.gd")
const RangeStage=preload("res://features/weapon_range/weapon_range_stage.gd")
const FX=preload("res://shared/rendering/weapon_fx.gd")
const SHIELD="shield_emitter"
const TARGETS=["近靶","中靶","远靶"]
var host
var workshop
var parts:Array
var equipped:Array[int]
var pending:Array=[]
var kind:=""
var stage:=RangeStage.new()
var _screen:=SubViewportContainer.new()
var _view:=SubViewport.new()
var sound:=AudioStreamPlayer.new()
var _tabs:HBoxContainer
var _targets:HBoxContainer
var _panel:VBoxContainer
var _case:Label
var _count:Label
var _outcome:Label
var _fire_button:Button
var _charge:ProgressBar
var _delay:={}
var _hit_time:=-1.0
var _pending_hits:=0
var hits:=0
var blocks:=0

func open(controller,source:Array,initial:="",editor=null):
	host=controller
	workshop=editor
	parts=source
	name="WeaponRange"
	equipped=W.Mount.linked(parts)
	var root:VBoxContainer=host.popup("武器靶场",1236)
	root.add_child(self)
	add_theme_constant_override("separation",16)
	_tabs=UI.hbox(12)
	add_child(_tabs)
	var body:=UI.hbox(19)
	add_child(body)
	var left:=UI.vbox(12)
	body.add_child(left)
	var area:=Control.new()
	area.custom_minimum_size=Vector2(800,458)
	left.add_child(area)
	area.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	area.gui_input.connect(_aim_at)
	_screen.stretch=true
	_view.own_world_3d=true
	_view.msaa_3d=Viewport.MSAA_2X
	_screen.add_child(_view)
	_view.add_child(stage)
	stage.setup()
	_case=_badge(area,14,false)
	_count=_badge(area,-14,true)
	_targets=UI.hbox(11)
	left.add_child(_targets)
	var side:=UI.panel("f0f6ff",18,19)
	side.size_flags_horizontal=SIZE_EXPAND_FILL
	body.add_child(side)
	_panel=UI.vbox(10)
	side.add_child(_panel)
	add_child(sound)
	if not W.SPECS.has(initial):
		initial="bubble_cannon" if equipped.is_empty() else parts[equipped[0]].kind
	_choose(initial)

func _badge(parent:Control,x:int,right:bool)->Label:
	var card:=UI.panel("18385ee8",9,13)
	card.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(card)
	if right:
		card.set_anchors_preset(PRESET_TOP_RIGHT)
		card.grow_horizontal=GROW_DIRECTION_BEGIN
	card.position=Vector2(parent.custom_minimum_size.x+x if right else x,14)
	if right:card.offset_right=x
	return _text(card,"",17,"ffffff",true)

func _text(parent:Control,s:String,px:int,ink:String,bold:=false,wrap:=false)->Label:
	var label:=UI.label(s,px,ink,bold)
	if wrap:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x=290
	parent.add_child(label)
	return label

func _button(parent:Control,s:String,cb:Callable,style:String,h:=51,px:=18)->Button:
	var b:=UI.btn(s,cb,style,px)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.custom_minimum_size.y=h
	parent.add_child(b)
	return b

func _installed(key:String)->int:
	if workshop and workshop.selected.size()==1:
		var selected:int=workshop.selected[0]
		if selected in equipped and parts[selected].kind==key:return selected
	for i in equipped:
		if parts[i].kind==key:return i
	return -1

func _tabs_refresh():
	host._clear(_tabs)
	for key in W.SPECS:
		var spec:Dictionary=W.SPECS[key]
		var text:String=spec.name+("  ·  已装" if _installed(key)>=0 else "")
		var b:=_button(_tabs,text,_choose.bind(key),"primary" if kind==key else "soft",78,19)
		b.add_theme_font_override("font",UI.BOLD)
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_color_override("icon_"+state+"_color",Color.WHITE)
		b.icon=B.thumb(key)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width",77)
		b.expand_icon=true

func _choose(key:String):
	if _hit_time>0:return
	kind=key
	chosen.emit(key)
	var spec:Dictionary=W.SPECS[key]
	_tabs_refresh()
	_delay[key]=_delay.get(key,0.0)
	var id:=_installed(key)
	var displayed:=parts
	var hint:=""
	pending=[]
	if id>=0:
		_case.text="  我的模型  ·  已接通电池  "
	else:
		var plan:=W.Mount.suggest(parts,key,spec.color)
		if plan.error.is_empty():
			pending=plan.parts
			displayed=parts+pending
			id=displayed.size()-1
			_case.text="  试装预览  ·  作品未改动  "
		else:
			# Always allow an isolated test even on a blank build plate.
			displayed=[{"kind":"battery","x":-2,"y":0,"z":-2,"r":0,"c":"2370cf"},
				{"kind":key,"x":-1,"y":5,"z":-1,"r":0,"c":spec.color}]
			id=1
			_case.text="  示范台  ·  单件试用  "
			hint=plan.error
	stage.fx.reset()
	stage.strikes=[]
	stage.model(displayed,id)
	host._clear(_panel)
	_text(_panel,spec.name,26,UI.NAVY,true)
	_text(_panel,W.describe(kind),19,"195cba",true)
	_text(_panel,spec.tip,18,"45617e",false,true)
	_panel.add_child(UI.spacer())
	_outcome=_text(_panel,"",18,"156855",true,true)
	_outcome.custom_minimum_size.y=60
	_charge=ProgressBar.new()
	_charge.custom_minimum_size.y=10
	_charge.show_percentage=false
	_charge.max_value=1.0
	_charge.step=.001
	_charge.add_theme_stylebox_override("background",UI.box("dce7f3",6))
	_charge.add_theme_stylebox_override("fill",UI.box(spec.color,6))
	_panel.add_child(_charge)
	_fire_button=_button(_panel,"",_fire,"orange",62,22)
	_panel.add_child(UI.spacer())
	if hint.is_empty():
		if pending.is_empty():
			hint="已通电。推演时按「积木编程」里的武器模式自动工作。"
		elif workshop:
			hint="试一试再装车。自动安装后，可以在工坊撤销。"
		else:hint="这里只做试射。到「积木拼装」的武器栏就能安装。"
	_text(_panel,hint,16,"556e89",false,true)
	var actions:=UI.hbox(10)
	_panel.add_child(actions)
	if workshop:
		_button(actions,"手动放置",_manual,"white")
		if id>=0 and not pending.is_empty():
			_button(actions,"一键安装",_install,"primary")
		elif _installed(key)>=0:
			_button(actions,"去推演",host.go.bind("custom"),"primary")
		else:
			_button(actions,"返回拼装",host.close_dialog,"primary")
	else:
		var back:String={"experiments":"返回工程实验","studio":"返回首页","code":"返回编程"}.get(host.current,"返回")
		_button(actions,back,host._back,"primary")
	_select_target(stage.focus)
	_score()

func _score():
	_count.text="  命中 %d   ·   拦截 %d  "%[hits,blocks]

func _manual():
	host.close_dialog()
	workshop._prepare(kind,true)

func _install():
	if not workshop or pending.is_empty() or _hit_time>0:return
	if not workshop.install_weapon(pending):return
	equipped=W.Mount.linked(parts)
	_choose(kind)
	host.toast("已安装"+W.SPECS[kind].name+"，回到工坊可以撤销")

func _aim_at(event:InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var i:=stage.hit_test(event.position*Vector2(_view.size)/_screen.size)
		if i>=0:
			_select_target(i)
			_fire()

func _select_target(i:int):
	if _hit_time>0:return
	stage.pick(i)
	host._clear(_targets)
	for j in 3:
		var b:=_button(_targets,TARGETS[j]+"    "+String.num(stage.DISTANCES[j],1)+" 格",_select_target.bind(j),"dark" if i==j else "soft",56,19)
		b.add_theme_font_override("font",UI.BOLD)
	if kind==SHIELD:_outcome.text="选一块靶，让它发射泡泡，看看护盾怎样挡住它。"
	elif not _reachable():_outcome.text="目标超出射程。换近一点的靶，或试试冰晶减速炮。"
	else:_outcome.text=W.effect(kind)+"。点靶心也可以直接发射。"
	_outcome.add_theme_color_override("font_color",Color("116657" if _reachable() else "b04b12"))
	_ready_state()
	_redraw()

func _reachable()->bool:
	return kind==SHIELD or stage.DISTANCES[stage.focus]<=W.SPECS[kind].range

func _ready_state():
	var time:float=_delay[kind]
	_charge.value=1.0-time/(W.SPECS[kind].cooldown*.1)
	_fire_button.disabled=time>0 or not _reachable()
	if not _reachable():_fire_button.text="超出射程"
	elif time>0:_fire_button.text=("充能" if kind==SHIELD else "冷却")+"  %.1f 秒"%(ceilf(time*10)*.1)
	else:_fire_button.text="测试护盾" if kind==SHIELD else "发射"

func _fire():
	if _delay[kind]>0 or not _reachable():return
	_delay[kind]=W.SPECS[kind].cooldown*.1
	_pending_hits=stage.shoot(kind)
	_hit_time=FX.FLIGHT
	_outcome.text="泡泡飞来了！" if kind==SHIELD else "已发射，瞄准"+TARGETS[stage.focus]+"！"
	if host.sound_enabled():
		sound.stream=FX.sound(kind)
		sound.play()
	_ready_state()
	_redraw()

func _redraw():
	_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _process(dt:float):
	if kind.is_empty():return
	var running:bool=_delay[kind]>0
	for key in _delay:
		_delay[key]=maxf(0.0,_delay[key]-dt)
	if running:_ready_state()
	if stage.age<1.5:
		stage.advance(dt)
		_redraw()
	if _hit_time>0.0:
		_hit_time-=dt
		if _hit_time<=0:
			if kind==SHIELD:
				blocks+=1
				_outcome.text="拦截成功！等护盾充满，就能再次抵挡。"
			else:
				hits+=_pending_hits
				_outcome.text="击中 %d 块靶！"%_pending_hits+W.effect(kind)+"。"
			_score()

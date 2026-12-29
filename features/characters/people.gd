extends Control

const UI = preload("res://shared/ui/ui.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const Model = preload("res://shared/rendering/people_model.gd")
const ROLES = ["工程师","探险家","建筑师","驾驶员","守卫","指挥官","机器人"]
const ROLE_BONUS = {
	"工程师":"小队员装卸时间减半",
	"探险家":"小队员忽略泥地等路面减速",
	"建筑师":"建材运输中小队员提速 30%",
	"驾驶员":"运输车提速 15%",
	"守卫":"小队员泡泡减速时间减半",
	"指挥官":"全队提速 8%",
	"机器人":"小队员搬运时提速 25%"
}
const ROLE_ACTION = {
	"工程师":"操作","探险家":"攀爬","建筑师":"协作","驾驶员":"驾驶",
	"守卫":"奔跑","指挥官":"挥手","机器人":"搬运"
}
const HATS = ["飞行帽","棒球帽","工程帽","猫耳帽","王冠","卷发","短发","光头"]
const GEARS = ["泡泡环","能量盾","星光杖","重力环","无"]
const COLORS = ["168bf2","16bfb8","47bb63","ffbb22","ff762c","ed5350","605ce9","aa51cc","ff81ae","25334e","93a7bd","fffcf2"]
const SKIN = ["ffddbc","ffca94","e4a070","bd7751","864937","603b2f"]
const HAIR = ["513024","242334","ffc05f","cb5b37","7d42ba","e9eff9"]
const ENERGY = ["20ebdd","ffcc27","66dd34","ff7684","cf8fff","f5ffe7"]
const BACKS = ["dcf1f4","ffedc3","d5f1d8","2a3c69"]
const SHOTS = ["全景","近景","侧面","环绕"]
const DURATIONS = [0.25,0.5,0.75,1.0,1.5,2.0]
const DEFAULTS = {
	"nick":"小齿轮","role":"工程师","suit":"168bf2","trim":"ffbb22","skin":"ffca94",
	"hat":"飞行帽","hair":"513024","face":"微笑","gear":"泡泡环","energy":"20ebdd","pack":"工具箱",
	"sound":"气泡","length":"标准","tip":"基础",
	"frames":[{"pose":[0,0,0,0,0,0,8,8],"sec":.5},
			{"pose":[20,30,126,30,0,4,18,23],"sec":.5},
			{"pose":[8,72,86,5,-16,-4,5,18],"sec":.5}],
	"story":[{"action":"挥手","camera":1,"line":"各位队员，集合！","sec":2,"bg":0},
			{"action":"奔跑","camera":2,"line":"一起出发去水晶岛！","sec":3,"bg":2},
			{"action":"跳舞","camera":0,"line":"我们找到宝藏啦！","sec":3,"bg":1}]
}
const INK = "213453"
const SLATE = "607692"
const PRIMARY = "2867f6"
const BLANK = "f0f5fc"

var host
var actor: Dictionary
var active := 0
var slots: Array = []
var tab := 0
var frame := 0
var shot := 0
var action := "站立"
var editing := false
var shooting := false
var elapsed := 0.0
var auto_spin := false
var yaw := -.24
var dragging := false
var char_node
var on_stage := -1
var stage: Node3D
var camera: Camera3D
var preview: SubViewportContainer
var left: Control
var right: Control
var bubble: PanelContainer
var caption: Label
var bar: Control
var left_x := 337
var right_x := 451
var stage_color := BACKS[0]
var sound: AudioStreamPlayer
var name_tag: Label
var meter: ProgressBar
var _frame_label: Label

# Compact drawn portraits can be displayed without six extra 3D viewports.
class Portrait:
	extends Control
	var profile: Dictionary
	func _draw():
		var cap := Color(profile.suit)
		var detail := Color(profile.trim)
		var body := Color(profile.skin)
		var eyes := Color("1f3553")
		if profile.role == "机器人":
			body = Color("24384a")
			eyes = Color(profile.energy)
		var x := size.x * .5
		var y := size.y * .5 - 2
		draw_style_box(UI.box(profile.suit,4),Rect2(x-14,y+13,28,9))
		draw_style_box(UI.box(body.to_html(),9),Rect2(x-21,y-15,42,32))
		for s in [-1,1]:
			draw_circle(Vector2(x+s*8,y+3),2.4,eyes)
			draw_circle(Vector2(x+s*20,y+2),4.7,detail)
		draw_line(Vector2(x-3,y+9),Vector2(x,y+11),eyes,2,true)
		draw_line(Vector2(x+3,y+9),Vector2(x,y+11),eyes,2,true)
		if profile.hat in ["卷发","短发"]:
			cap = Color(profile.hair)
		if profile.hat != "光头":
			draw_style_box(UI.box(cap.to_html(),7),Rect2(x-23,y-19,46,15))
			draw_style_box(UI.box(cap.darkened(.12).to_html(),4),Rect2(x-24,y-9,48,6))
			draw_style_box(UI.box(detail.to_html(),3),Rect2(x-6,y-17,12,10))

static func make(data: Dictionary) -> Node3D:
	if not data.has("frames"):
		data = data.duplicate()
		data.frames = DEFAULTS.frames
	return Model.new().create(data)

func setup(h):
	host = h
	var saved: Dictionary = host.data.actor.duplicate(true)
	slots = saved.get("members",[])
	active = int(saved.get("active",0))
	saved.erase("members")
	saved.erase("active")
	saved.merge(DEFAULTS.duplicate(true),false)
	if slots.is_empty():
		slots = [saved]
		for options in [
			{"nick":"闪电","role":"探险家","suit":"ed5350","hat":"猫耳帽","gear":"星光杖","face":"眨眼","skin":"bd7751","pack":"喷气包"},
			{"nick":"小光","role":"机器人","suit":"16bfb8","hat":"棒球帽","gear":"能量盾","face":"开心","pack":"收讯器"}]:
			var alternate := DEFAULTS.duplicate(true)
			alternate.merge(options,true)
			slots.append(alternate)
	active = clampi(active,0,slots.size()-1)
	slots[active] = saved
	actor = slots[active]
	_save()
	_init_stage()
	left = _panel()
	right = _panel()
	_add_bar()
	resized.connect(_layout)
	_layout()
	_refresh_model()
	_redraw_panels()

func nav_state()->Dictionary:
	return {"tab":tab,"frame":frame,"shot":shot,"action":action,"pose":editing,
		"spin":auto_spin,"yaw":yaw,"actor":active}

func restore_nav(state:Dictionary):
	if state.actor!=active: return
	tab=state.tab
	frame=clampi(state.frame,0,actor.frames.size()-1)
	shot=clampi(state.shot,0,actor.story.size()-1)
	action=state.action
	editing=state.pose
	auto_spin=state.spin
	yaw=state.yaw
	_update_preview()
	_redraw_panels()

func cancel_tool()->bool:
	if not shooting: return false
	_play_story()
	return true

func _save():
	# The active profile is mirrored at the root for other game scenes.
	# The six editable slots themselves never contain a roster.
	var saved := actor.duplicate(true)
	saved.members = slots.duplicate(true)
	saved.active = active
	host.data.actor = saved
	host.save()

func _panel() -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",UI.box("ffffff",23,"",1,10))
	add_child(panel)
	return panel

func _place(parent, node, x, y, w, h):
	parent.add_child(node)
	UI.place(node,x,y,w,h)
	return node

func _text(parent, s, x, y, w, h, px := 18, bold := true, color := INK):
	return _place(parent, UI.label(s,px,color,bold), x,y,w,h)

func _field(parent, source:Dictionary, key:String, limit:int, x:int, y:int, w:int):
	var l := LineEdit.new()
	l.max_length = limit
	l.text = source[key]
	l.placeholder_text = "输入台词…" if key=="line" else "输入名字…"
	l.add_theme_font_size_override("font_size",20)
	l.add_theme_color_override("font_color",Color(INK))
	l.add_theme_color_override("font_placeholder_color",Color(SLATE))
	l.add_theme_color_override("caret_color",Color(PRIMARY))
	l.add_theme_stylebox_override("normal",UI.pad(UI.box(BLANK,13),9))
	l.add_theme_stylebox_override("focus",UI.pad(UI.box("ffffff",13,PRIMARY,2),9))
	l.text_changed.connect(func(value):
		source[key] = value
		if key=="nick":
			if on_stage==active:
				name_tag.text = value
		else:
			_set_caption(value)
		_save()
	)
	l.text_submitted.connect(func(_v): l.release_focus())
	_place(parent,l,x,y,w,52)

func _layout():
	var top := (size.y-772)*.5
	var cx := (left_x+size.x-right_x)*.5
	UI.place(left,22,top,297,772)
	UI.place(right,size.x-440,top,418,772)
	UI.place(preview,left_x,0,size.x-left_x-right_x,size.y)
	_cam(int(actor.story[shot].camera) if tab==3 else 0)
	UI.place(bubble,cx-239,top+7,478,54)
	UI.place(bar,cx-259,top+686,518,78)
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color(stage_color))
	var c := Vector2((left_x+size.x-right_x)*.5,size.y*.49)
	var unit := minf((size.x-left_x-right_x)*.485,size.y*.412)
	if unit < 5:
		return
	for i in 25:
		draw_circle(c,unit*(1.25-.031*i),Color(1,1,1,.012),true,-1,true)
	draw_arc(c,unit*.985,0,TAU,96,Color(1,1,1,.67),2,true)
	draw_arc(c,unit*.94,0,TAU,96,Color(1,1,1,.49),2,true)
	for i in range(8):
		var p := c + Vector2.from_angle(.1+i*.83) * unit*(.84 if i%2 else .96)
		var h := 6.0+i%3*4.0
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*h,p+Vector2(2,-2),p+Vector2.RIGHT*h,p+Vector2(2,2),p+Vector2.DOWN*h,p+Vector2(-2,2),p+Vector2.LEFT*h,p+Vector2(-2,-2)]),Color("ffffff"))
	for j in range(3):
		for k in range(4):
			draw_circle(c+Vector2(-unit+.048*unit*j,-unit*.82+.048*unit*k),2.5,Color("ffffff"))
			draw_circle(c+Vector2(unit-.048*unit*j,unit*.82-.048*unit*k),2.5,Color("ffffff"))

func _init_stage():
	preview = SubViewportContainer.new()
	add_child(preview)
	preview.stretch = true
	preview.mouse_default_cursor_shape = Control.CURSOR_DRAG
	preview.gui_input.connect(_drag)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	preview.add_child(view)
	stage = Node3D.new()
	view.add_child(stage)
	camera = Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	_cam(0)
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .84
	sky.environment = env
	stage.add_child(sky)
	for params in [[Vector3(-41,-29,0),1.03],[Vector3(-35,112,0),.7]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = params[0]
		light.light_energy = params[1]
		stage.add_child(light)
	# A layered, studded turntable with a printed contact shadow.
	_disc(Vector3(0,-.215,0),1.496,.14,"366c99")
	_disc(Vector3(0,-.152,0),1.557,.125,"51bddc")
	_disc(Vector3(0,-.072,0),1.582,.134,"fffef7")
	_disc(Vector3(0,-.005,0),1.412,.015,"d0e8ee")
	_disc(Vector3(0,.004,0),1.35,.01,"f5fdfb")
	var trim := Bricks.new()
	for i in 16:
		var a := i*TAU/16.
		trim._socket(Vector3(cos(a),0,sin(a))*1.196,Color("c7e6ef"),.112,.055)
	var sockets := MeshInstance3D.new()
	sockets.mesh = trim._finish()
	stage.add_child(sockets)
	for j in 6:
		var shadow = _disc(Vector3(.042,.011+j*.001,0),.854-j*.074,.002,Color("cbe1e7").lerp(Color("92afbc"),j*.14).to_html())
		shadow.scale.z = .64
	sound = AudioStreamPlayer.new()
	add_child(sound)
	bubble = UI.panel("ffffff",9,24)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bubble)
	caption = UI.label("",20,INK,true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.clip_text = true
	bubble.add_child(caption)

func _disc(p:Vector3, radius:float, height:float, color:String):
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 64 if radius>1 else 20
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .65
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = p
	stage.add_child(node)
	return node

func _cam(shot_type:int):
	# Anchor screen coverage to the 812-point artboard on taller 4:3 screens.
	var framing := 4.15 if shot_type==1 else (5.90 if action=="跳跃" else 5.28)
	camera.size = framing * maxf(1.0, size.y/812.)
	var y := 1.23
	if shot_type==1:
		y=1.69
	elif action=="跳跃":
		y=1.62
	camera.position = Vector3(0,y+2.4,10)
	camera.look_at(Vector3(0,y,0))

func needs_resume()->bool:
	return shooting

func release_input():
	dragging=false

func _drag(e):
	if shooting:return
	if e is InputEventMouseButton:
		dragging=e.pressed and not e.canceled
	elif e is InputEventMouseMotion and dragging:
		yaw += e.relative.x*.012
		if auto_spin:
			auto_spin=false
			_redraw_bar()

func _shot_actor() -> int:
	var i := int(actor.story[shot].get("member",-1))
	return i if i>=0 and i<slots.size() else active

func _refresh_model():
	_spawn_actor(_shot_actor() if tab==3 else active)
	_update_preview()

func _spawn_actor(which:int):
	on_stage=which
	if char_node:
		stage.remove_child(char_node)
		char_node.queue_free()
	char_node = make(slots[which])
	stage.add_child(char_node)

func _update_preview():
	stage_color = BACKS[0]
	var which := _shot_actor() if tab==3 else active
	if which!=on_stage:
		_spawn_actor(which)
	var view := 0
	if tab==3:
		var clip:Dictionary = actor.story[shot]
		action = clip.action
		view = int(clip.camera)
		stage_color = BACKS[int(clip.bg)]
		yaw = [0.0,-.22,1.235,-.6][view]
		_set_caption(clip.line)
	else:
		bubble.hide()
	char_node.rotation.y = yaw
	if editing:
		char_node.act("pose")
		char_node.pose(actor.frames[frame].pose)
	else:
		char_node.act(action)
	_cam(view)
	_redraw_bar()
	queue_redraw()

func _set_caption(s:String):
	caption.text = s
	bubble.visible = not s.is_empty()

func _process(dt:float):
	if not char_node:return
	if shooting:
		elapsed += dt
		if elapsed >= actor.story[shot].sec:
			elapsed = 0.0
			shot += 1
			if shot == actor.story.size():
				shot = 0
				shooting = false
				host.toast("放映结束")
			_redraw_right()
			_update_preview()
		if is_instance_valid(meter):
			meter.value = elapsed / actor.story[shot].sec
		if actor.story[shot].camera==3:
			yaw += TAU*dt / actor.story[shot].sec
	elif auto_spin:
		yaw += dt*.65
	char_node.rotation.y = yaw

func _clear(parent:Node):
	for n in parent.get_children():
		parent.remove_child(n)
		n.queue_free()

func _redraw_panels():
	_redraw_left()
	_redraw_right()

func _redraw_left():
	_clear(left)
	_text(left,"我的小队",20,16,163,42,25)
	_text(left,"%s / 6" % slots.size(),224,15,60,40,17,true,SLATE)
	for i in 6:
		var enabled := i<slots.size()
		var cell := UI.btn("" if enabled else "＋", _select.bind(i),"soft",25)
		var bg:String = "e8f1ff" if enabled else "f5f8fc"
		if enabled: bg = Color(slots[i].suit).lerp(Color.WHITE,.87).to_html()
		cell.add_theme_stylebox_override("normal",UI.box(bg,15,PRIMARY if i==active else "",3))
		_place(left,cell,20+i%3*89,71+floori(i/3.)*78,79,69)
		if enabled:
			var avatar := Portrait.new()
			avatar.profile=slots[i]
			avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(cell,avatar,0,0,79,69)
	_text(left,"队员名字",20,235,225,30)
	_field(left,actor,"nick",8,20,273,257)
	_text(left,"职业",20,342,150,30)
	_place(left, UI.action("play",_demo_role,"演示动作","flat",16,16),150,333,127,42)
	for i in ROLES.size():
		var role:String = ROLES[i]
		_place(left,UI.btn(role,_choose_prop.bind("role",role),"primary" if role==actor.role else "soft",18),20+(i%2)*133,381+floori(i/2.)*57,124 if i!=6 else 257,48)
	_text(left,ROLE_BONUS[actor.role],23,617,260,30,16,false,SLATE)
	_place(left, UI.action("code",host.go.bind("code"),"编写行为","soft",23,18),20,653,257,46)
	_place(left, UI.action("battle",host.go.bind("custom"),"去布阵","orange",23,19),20,707,257,49)

func _demo_role():
	tab=2
	shooting=false
	yaw=-.35
	auto_spin=false
	_act(Model.ACTIONS.find(ROLE_ACTION[actor.role]))

func _select(i):
	if i==active:return
	if i>=slots.size():
		i=slots.size()
		var new_member := actor.duplicate(true)
		new_member.nick = "新队员"+str(i+1)
		slots.append(new_member)
		host.toast("已复制队员，试试新的造型")
	active=i
	actor=slots[active]
	frame=0
	shot=0
	shooting=false
	_save()
	_refresh_model()
	_redraw_panels()

func _add_bar():
	bar = _panel()

func _redraw_bar():
	_clear(bar)
	var current: Dictionary = slots[on_stage]
	name_tag=_text(bar,current.nick,18,7,185,34,20)
	name_tag.clip_text=true
	_text(bar,current.role,18,39,150,28,16,false,SLATE)
	_place(bar,UI.action("back",_turn.bind(-PI/4),"","soft"),203,14,50,50)
	_place(bar,UI.action("rotate",_rotate,"停止" if auto_spin else "旋转","primary" if auto_spin else "soft",21,17),261,14,105,50)
	_place(bar,UI.action("next",_turn.bind(PI/4),"","soft"),374,14,50,50)
	_place(bar,UI.action("reset",_turn.bind(0),"","soft"),448,14,50,50)

func _turn(amount):
	if shooting:return
	auto_spin=false
	yaw = yaw+amount if amount!=0 else 0.0
	_redraw_bar()

func _rotate():
	if shooting:return
	auto_spin=not auto_spin
	_redraw_bar()

func _choose_prop(key,value):
	if host.has_method("earn"): host.earn("people")
	actor[key]=value
	_save()
	_refresh_model()
	_redraw_panels()

func _tab(i:int):
	tab = i
	editing=false
	action="站立"
	shooting=false
	yaw=-.24
	auto_spin=false
	_update_preview()
	_redraw_right()

func _redraw_right():
	_clear(right)
	var tabs := ["造型","装备","动作","导演"]
	for i in tabs.size():
		_place(right,UI.btn(tabs[i],_tab.bind(i),"primary" if i==tab else "flat",20),18+i*97,16,90,50)
	var line := ColorRect.new()
	line.color=Color("e7edf7")
	_place(right,line,19,79,379,2)
	match tab:
		0:_looks()
		1:_gear()
		2:_motion()
		3:_director()

func _buttons(y:float, labels:Array, current_value, callback:Callable, cols:=4, height:=45, font_size:=17):
	var step := 385./cols
	for i in labels.size():
		var selected: bool = current_value==i if current_value is int else current_value==labels[i]
		var style := "primary" if selected else "soft"
		var b := UI.btn(str(labels[i]),callback.bind(i),style,font_size)
		_place(right,b,20+(i%cols)*step,y+floori(float(i)/cols)*(height+8),step-7,height)

func _choices(y:float,key:String,opts:Array,cols:=4):
	_buttons(y,opts,actor[key],func(i):_choose_prop(key,opts[i]),cols)

func _swatches(y:int,key:String,palette:Array):
	for i in palette.size():
		var c:String = palette[i]
		var selected:bool = c==actor[key]
		var b := UI.btn("",_choose_prop.bind(key,c))
		var box := UI.box(c,15,"d8e4ee" if c=="fffcf2" else "",1)
		b.add_theme_stylebox_override("normal",box)
		b.add_theme_stylebox_override("pressed",UI.box(c,15,INK,3))
		b.add_theme_stylebox_override("hover",UI.box(c,15,"8ba8d0",2))
		if selected:
			b.icon = UI.icon("ok",24)
			b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			for a in ["icon_normal_color","icon_hover_color","icon_pressed_color"]:
				b.add_theme_color_override(a,Color(INK) if Color(c).get_luminance()>.61 else Color.WHITE)
		_place(right,b,21+i%6*64,y+floori(i/6.)*54,55,46)

func _looks():
	_text(right,"头饰与发型",20,92,300,34)
	_choices(133,"hat",HATS)
	_text(right,"表情",20,243,300,32)
	_choices(281,"face",["微笑","开心","眨眼","惊讶","专注"],5)
	_text(right,"服装颜色",20,338,300,32)
	_swatches(376,"suit",COLORS)
	_text(right,"配色",20,488,300,32)
	_swatches(527,"trim",["ffbb22","fffcf2","20ebdd","f46970","213453","a78df8"])
	_text(right,"发色",20,580,300,32)
	_swatches(618,"hair",HAIR)
	_text(right,"肤色",20,672,300,32)
	_swatches(709,"skin",SKIN)

func _gear():
	_text(right,"随身装备",20,91,300,36)
	_choices(133,"gear",GEARS,3)
	var note:String={
		"泡泡环":"轻轻挥手，把泡泡带到舞台上。",
		"能量盾":"泡泡减速时间减半，与守卫能力不叠加。",
		"星光杖":"让手中的星星跟着舞步闪动。",
		"重力环":"两层彩色的能量轨道环绕晶核。",
		"无":"空出双手，专心练习动作。"
	}[actor.gear]
	_text(right,note,20,242,380,30,17,false,SLATE)
	_text(right,"背包",20,284,380,30)
	_choices(323,"pack",["工具箱","收讯器","喷气包","无"])
	_text(right,"能量色",20,379,300,30)
	_swatches(418,"energy",ENERGY)
	_text(right,"装备大小",20,481,380,30)
	_choices(518,"length",["迷你","标准","加大"],3)
	_text(right,"装饰块",20,572,380,30)
	_choices(609,"tip",["基础","星翼","挂坠","流光"])
	_text(right,"试演音效",20,670,100,30)
	_place(right,UI.action("sound",_hear,"试听","soft",19,16),306,660,93,40)
	_buttons(710,["气泡","钟声","电子","无"],actor.sound,func(i):
		_choose_prop("sound",["气泡","钟声","电子","无"][i])
		_hear()
	)

func _hear():
	if host.has_method("sound_enabled") and not host.sound_enabled():
		host.toast("音效已关闭，可在设置中开启")
		return
	if actor.sound=="无":
		sound.stop()
		return
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate=22050
	var data := PackedByteArray()
	var samples := 10500
	data.resize(2*samples)
	var phase := 0.0
	for i in samples:
		var t := float(i)/samples
		var freq := 430.0
		match actor.sound:
			"气泡":freq = 405.0 + 700.0 * fmod(t*3.0,1.0)
			"钟声":freq = 784.0
			"电子":freq = [380.0,570.0,760.0][mini(2,int(t*3))]
		phase += TAU*freq/22050
		var out := sin(phase)*.24 + sin(phase*2.03)*.059
		data.encode_s16(i*2,roundi(32800*out*(1.-t)*minf(1.,t*60)))
	sample.data = data
	sound.stream=sample
	sound.play()

func _timeline(y,items,idx,select,duplicate,remove):
	for i in items.size():
		_place(right,UI.btn(str(i+1),select.bind(i),"primary" if idx==i else "soft",17),20+45*i,y,40,42)
	var add := UI.action("plus",duplicate,"","soft",22)
	add.disabled=items.size()>=6
	_place(right,add,302,y,44,42)
	var trash := UI.action("delete",remove,"","soft",22)
	trash.disabled=items.size()<=1
	_place(right,trash,354,y,44,42)

func _motion():
	_buttons(93,Model.ACTIONS,"" if editing else action,_act,4,39)
	_text(right,"关键帧",20,238,80,42)
	var play := UI.action("play",_act.bind(11),"播放我的动作","orange",18,16)
	_place(right,play,232,238,166,42)
	_timeline(291,actor.frames,frame,_edit_frame,_add_frame,_delete_frame)
	_frame_label = _text(right,"第 %d 帧   ·   拖动关节，自动保存" % [frame+1],20,343,380,33,16,false,SLATE)
	for i in Model.JOINTS.size():
		var y := 375+i*35
		var q: int = int(actor.frames[frame].pose[i])
		_text(right,Model.JOINTS[i],20,y,85,34,16,false)
		var value = _text(right,"%d°" % q,343,y,56,34,16,true,SLATE)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.step=1
		slider.min_value=[-70,-105,-105,-85,-85,-35,0,0][i]
		slider.max_value=[70,175,175,105,105,35,130,130][i]
		slider.value=q
		slider.scrollable=false
		slider.add_theme_stylebox_override("slider",UI.pad(UI.box("dce8f7",4),4))
		slider.add_theme_stylebox_override("grabber_area",UI.pad(UI.box(PRIMARY,4),4))
		slider.add_theme_stylebox_override("grabber_area_highlight",UI.pad(UI.box(PRIMARY,4),4))
		slider.value_changed.connect(_adjust.bind(i,value))
		_place(right,slider,108,y+2,225,31)
	_text(right,"到下一帧用时",20,660,300,37)
	var secs := []
	for n in DURATIONS:secs.append(str(n))
	_buttons(704,secs,DURATIONS.find(float(actor.frames[frame].sec)),_frame_duration,6,47,16)
	_text(right,"秒",367,660,30,37,16,false,SLATE)

func _adjust(v,index,l):
	if not editing:
		editing=true
		char_node.act("pose")
	actor.frames[frame].pose[index]=v
	l.text="%d°"%int(v)
	char_node.pose(actor.frames[frame].pose)
	_save()

func _frame_duration(i):
	actor.frames[frame].sec = DURATIONS[i]
	_save()
	_redraw_right()

func _edit_frame(i):
	frame=i
	editing=true
	_update_preview()
	_redraw_right()

func _act(i):
	action = Model.ACTIONS[i]
	editing=false
	char_node._time=0
	_update_preview()
	_redraw_right()

func _add_frame():
	if actor.frames.size()>=6:return
	actor.frames.insert(frame+1,actor.frames[frame].duplicate(true))
	_save()
	_edit_frame(frame+1)

func _delete_frame():
	if actor.frames.size()<=1:return
	actor.frames.remove_at(frame)
	_save()
	_edit_frame(maxi(frame-1,0))

func _director():
	_text(right,"镜头 %d / %d"%[shot+1,actor.story.size()],20,91,180,47,20)
	_place(right,UI.action("play",_play_story,"停止放映" if shooting else "放映短片","dark" if shooting else "orange",20,17),246,91,152,47)
	_timeline(150,actor.story,shot,_select_shot,_add_shot,_delete_shot)
	meter=ProgressBar.new()
	meter.show_percentage=false
	meter.max_value=1.
	meter.step=.001
	meter.add_theme_stylebox_override("background",UI.box("e4eef9",4))
	meter.add_theme_stylebox_override("fill",UI.box("ff772e",4))
	_place(right,meter,20,205,378,6)
	var clip:Dictionary = actor.story[shot]
	_text(right,"台词",20,219,92,32)
	var speaker:String=slots[_shot_actor()].nick
	var b:=UI.action("next",_speaker,"出镜  "+speaker,"soft",16,16)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	b.tooltip_text="切换到下一位队员"
	_place(right,b,160,214,237,39)
	_field(right,clip,"line",21,20,257,378)
	_text(right,"动作",20,318,370,32)
	_buttons(355,Model.ACTIONS,clip.action,func(i):_edit_shot("action",Model.ACTIONS[i]),4,39)
	_text(right,"机位",20,496,370,32)
	_buttons(531,SHOTS,int(clip.camera),func(i):_edit_shot("camera",i))
	_text(right,"布景",20,583,370,32)
	_buttons(619,["晴空","暖阳","草地","夜晚"],int(clip.bg),func(i):_edit_shot("bg",i))
	_text(right,"镜头时长",20,671,370,32)
	_buttons(707,["1 秒","2 秒","3 秒","4 秒","5 秒"],int(clip.sec)-1,func(i):_edit_shot("sec",i+1),5,45,16)

func _speaker():
	var next:=(_shot_actor()+1)%slots.size()
	_edit_shot("member",-1 if next==active else next)

func _edit_shot(prop,value):
	actor.story[shot][prop]=value
	_save()
	_select_shot(shot)

func _select_shot(i):
	shot=i
	shooting=false
	elapsed=0.0
	_update_preview()
	_redraw_right()

func _add_shot():
	if actor.story.size()>=6:return
	actor.story.insert(shot+1,actor.story[shot].duplicate(true))
	_save()
	_select_shot(shot+1)

func _delete_shot():
	if actor.story.size()<=1:return
	actor.story.remove_at(shot)
	_save()
	_select_shot(maxi(shot-1,0))

func _play_story():
	shooting=not shooting
	auto_spin=false
	elapsed=0.0
	if shooting:
		shot=0
		_hear()
	_update_preview()
	_redraw_right()

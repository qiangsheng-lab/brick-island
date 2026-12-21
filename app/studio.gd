extends VBoxContainer
## One rotatable model shared by the current work and its saved versions.
## Selecting a version only reads it. _t("preview.copy") goes through the vault.
const UI=preload("res://shared/ui/ui.gd")
const Assembly=preload("res://core/building/assembly_grid.gd")

signal previewed(index:int)

var host
var blank:Button
var rotation_hint:HBoxContainer
var heading:Label
var details:Label
var tag:Label
var open:Button
var prev:Button
var next:Button
var canvas:Control
var view:SubViewport
var camera:Camera3D
var turntable:Node3D
var work:Dictionary
var index:=0
var yaw:=.65
var pitch:=.43
var diameter:=1.0
var height:=1.0
var dragging:=false
var idle:=0.0

func _t(key:String)->String:
	return host.words.text(key)

func setup(controller,start:=0):
	host=controller
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",12)
	canvas=Control.new()
	canvas.size_flags_vertical=SIZE_EXPAND_FILL
	canvas.clip_contents=true
	add_child(canvas)
	canvas.custom_minimum_size=Vector2(570,355)
	canvas.draw.connect(_sky)
	canvas.resized.connect(_reframe)
	canvas.gui_input.connect(_drag)
	canvas.mouse_default_cursor_shape=CURSOR_DRAG
	_stage()
	var bar:=UI.hbox(8)
	canvas.add_child(bar)
	bar.mouse_filter=MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.offset_left=20
	bar.offset_right=-21
	bar.offset_top=16
	tag=UI.label("",18,"275998",true)
	bar.add_child(tag)
	bar.add_child(UI.spacer())
	rotation_hint=UI.hbox(8)
	rotation_hint.mouse_filter=MOUSE_FILTER_IGNORE
	bar.add_child(rotation_hint)
	rotation_hint.add_child(_icon("rotate",21,"426b94"))
	rotation_hint.add_child(UI.label(_t("preview.rotate"),17,"426b94"))
	blank=UI.action("plus",_open,_t("preview.start"),"soft",26,21)
	canvas.add_child(blank)
	blank.custom_minimum_size=Vector2(228,66)
	blank.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_MINSIZE)
	prev=UI.action("back",_turn.bind(-1),"","white",30)
	next=UI.action("next",_turn.bind(1),"","white",30)
	for arrow in [prev,next]:
		canvas.add_child(arrow)
		arrow.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT if arrow==prev else PRESET_CENTER_RIGHT)
		arrow.offset_left=16 if arrow==prev else -76
		arrow.offset_right=76 if arrow==prev else -16
		arrow.offset_top=-30
		arrow.offset_bottom=30
		arrow.tooltip_text=_t("preview.prev") if arrow==prev else _t("preview.next")
		arrow.accessibility_name=arrow.tooltip_text
	var bottom:=UI.hbox(12)
	add_child(bottom)
	var summary:=UI.vbox(2)
	summary.size_flags_horizontal=SIZE_EXPAND_FILL
	summary.size_flags_vertical=SIZE_SHRINK_CENTER
	bottom.add_child(summary)
	heading=UI.label("",25,UI.NAVY,true)
	details=UI.label("",17,"577192")
	for line in [heading,details]:
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		line.clip_text=true
		summary.add_child(line)
	open=UI.action("build",_open,_t("preview.continue"),"orange",26,21)
	open.add_theme_font_override("font",UI.BOLD)
	open.size_flags_vertical=SIZE_SHRINK_CENTER
	open.custom_minimum_size=Vector2(172,64)
	bottom.add_child(open)
	preview(start)

func _icon(key:String,dim:int,tint:String)->TextureRect:
	var image:=TextureRect.new()
	image.texture=UI.icon(key,dim)
	image.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	image.modulate=Color(tint)
	image.mouse_filter=MOUSE_FILTER_IGNORE
	return image

func _sky():
	var s:=canvas.size
	canvas.draw_style_box(UI.box("cdeaff",20),Rect2(Vector2.ZERO,s))
	for y in range(68,int(s.y)-22,33):
		for x in range(34,int(s.x)-23,33):
			canvas.draw_circle(Vector2(x,y),2,Color("ffffff93"),true,-1,true)
	for step in 3:
		var center:=Vector2(s.x*.5,s.y*.76)
		var r:=minf(s.x*.46,s.y*.60)*(1.0-step*.21)
		canvas.draw_arc(center,r,PI,TAU,128,Color("ffffff75"),2,true)

func _stage():
	var container:=SubViewportContainer.new()
	canvas.add_child(container)
	container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	container.stretch=true
	container.mouse_filter=MOUSE_FILTER_IGNORE
	view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	container.add_child(view)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("e3f0ff")
	camera.environment.ambient_light_energy=.75
	view.add_child(camera)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,11,0)
	sun.light_energy=.85
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=290
	sun.shadow_normal_bias=.55
	view.add_child(sun)

func _disc(r:float,y:float,h:float,tint:String):
	var obj:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	mesh.radial_segments=96
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(tint)
	mesh.material=mat
	obj.mesh=mesh
	obj.position.y=y
	turntable.add_child(obj)

func preview(i:int):
	var versions:Array=host.saved_versions()
	index=posmod(i,1+versions.size())
	prev.visible=not versions.is_empty()
	next.visible=prev.visible
	work=host.data if index==0 else versions[index-1].work
	tag.text=_t("library.current") if index==0 else _t("preview.saved")
	if prev.visible: tag.text+="    %d / %d"%[index+1,versions.size()+1]
	heading.text=work.title
	details.text=_t("preview.count")%work.parts.size()
	if index>0:details.text+="    ·    "+versions[index-1].stamp
	else:details.text+="    ·    "+work.world.get("name","双岛争夺赛")
	open.text=_t("preview.copy") if index else (_t("recent.build") if work.parts.is_empty() else _t("preview.continue"))
	open.icon=UI.icon("copy" if index else "build",26)
	blank.visible=work.parts.is_empty()
	blank.text=_t("preview.blank") if index else _t("preview.start")
	rotation_hint.visible=not blank.visible
	if turntable: turntable.free()
	turntable=Node3D.new()
	view.add_child(turntable)
	var bounds:=Assembly.bounds(work.parts)
	diameter=maxf(Vector2(bounds.size.x,bounds.size.z).length()*1.15,1)
	height=bounds.size.y*Assembly.UNIT+.25
	if work.parts.is_empty():
		diameter=12
		height=2
	_disc(diameter*.48,-diameter*.045,diameter*.042,"3079da")
	_disc(diameter*.5,-diameter*.013,diameter*.026,"bfd2e2")
	turntable.add_child(host.vehicle(work.parts))
	yaw=.65
	pitch=.43
	idle=.8
	_reframe()
	previewed.emit(index)

func _turn(delta:int):
	preview(index+delta)

func _open():
	if index>0:host.restore(index-1)
	elif host.current=="build":host.close_dialog()
	else:host.go("build")

func _reframe():
	canvas.queue_redraw()
	if not turntable or canvas.size.x<=0 or canvas.size.y<=0: return
	camera.size=maxf(diameter*canvas.size.y/(canvas.size.x*.79),(height*cos(pitch)+diameter*(sin(pitch)+.07))*1.11)
	var target:=Vector3.UP*(height*.5-diameter*.027)
	camera.look_at_from_position(target+Vector3(0,sin(pitch),cos(pitch))*155,target)
	turntable.rotation.y=-yaw

func _drag(e:InputEvent):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		dragging=e.pressed
		idle=2.6
	elif e is InputEventMouseMotion and dragging:
		yaw-=e.relative.x*.009
		pitch=clampf(pitch+e.relative.y*.006,.18,.97)
		_reframe()

func _process(dt:float):
	if dragging or blank.visible: return
	idle-=dt
	if idle<=0:
		yaw+=dt*.23
		turntable.rotation.y=-yaw

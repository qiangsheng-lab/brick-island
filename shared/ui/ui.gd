extends RefCounted

const NAVY = "213453"
const BLUE = "2867f6"

static func box(bg:String="ffffff",radius:int=18,border:String="",thickness:int=1,shadow:int=0)->StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.set_corner_radius_all(radius)
	s.corner_detail = 12
	s.anti_aliasing = true
	if border != "":
		s.border_color = Color(border)
		s.set_border_width_all(thickness)
	if shadow > 0:
		s.shadow_size = shadow
		s.shadow_color = Color("253e691b")
		s.shadow_offset = Vector2(0,round(shadow*0.48))
	return s

static func pad(s:StyleBoxFlat, amount:float)->StyleBoxFlat:
	s.set_content_margin_all(amount)
	return s

static func panel(bg:String="ffffff",padding:int=16,radius:int=20)->PanelContainer:
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",pad(box(bg,radius,"",1,10),padding))
	return p

static func label(text:String,size:int=19,color:String=NAVY,bold:bool=false)->Label:
	var l:=Label.new()
	l.text=text
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color",Color(color))
	l.add_theme_font_size_override("font_size",size)
	if bold:
		l.add_theme_font_override("font",BOLD)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

static func skin(b:Button,style:String="white",size:int=19):
	var bg:String = {"primary":BLUE,"orange":"ff7428","dark":NAVY,"soft":"e8f1ff","flat":"ffffff00","white":"ffffff"}.get(style,"ffffff")
	var c:String = "ffffff" if style in ["primary","orange","dark"] else (BLUE if style=="soft" else NAVY)
	var n:=box(bg,13)
	var h:=box("e4efff" if style in ["white","flat","soft"] else Color(bg).lightened(0.095).to_html(),13)
	var p:=box("d2e4fc" if style in ["white","flat","soft"] else Color(bg).darkened(0.08).to_html(),13)
	var d:=box("edf1f6",13)
	b.begin_bulk_theme_override()
	for s in [n,h,p,d]:
		s.content_margin_left=10
		s.content_margin_right=10
		s.content_margin_top=5
		s.content_margin_bottom=5
	b.add_theme_stylebox_override("normal",n)
	b.add_theme_stylebox_override("hover",h)
	b.add_theme_stylebox_override("pressed",p)
	b.add_theme_stylebox_override("disabled",d)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for prop in ["font_color","font_hover_color","font_pressed_color","font_focus_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
		b.add_theme_color_override(prop,Color(c))
	b.add_theme_color_override("font_disabled_color",Color("96a5bb"))
	b.add_theme_color_override("icon_disabled_color",Color("96a5bb"))
	b.add_theme_font_size_override("font_size",size)
	b.end_bulk_theme_override()

static func btn(text:String,callback:Callable,style:String="white",size:int=19)->Button:
	var b:=Button.new()
	b.text=text
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_constant_override("h_separation",7)
	skin(b,style,size)
	if callback.is_valid():
		b.pressed.connect(callback)
	return b

static func place(node:Control,x:float,y:float,w:float,h:float):
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)

const BOLD = preload("res://assets/bold.otf")
const PATHS = {
"tank":"M5 14h14a3 3 0 0 1 0 6H5a3 3 0 0 1 0-6z M4 14l2-4h11l3 4 M8 10V6l3-2h4l2 3v3 M17 7h5 M6 17h.1 M12 17h.1 M18 17h.1",
"build":"M3 7l8-4h2l8 4v10l-8 4h-2l-8-4z M3 8l8 4h2l8-4M12 12v9 M8 7.5l2.5-1.4h3L16 7.5l-2.5 1.4h-3z",
"lab":"M9 3h6M10 3v6l-6 9q-1 3 2 3h12q3 0 2-3l-6-9V3 M8 13h8M11 16h.1M14 18h.1",
"people":"M4 11V8q0-4 4-4h8q4 0 4 4v8q0 4-4 4H8q-4 0-4-4z M9 4V2h6v2 M9 10v1 M15 10v1 M9 15q3 3 6 0 M8 20v2h8v-2",
"code":"M8 7l-5 5 5 5M16 7l5 5-5 5M14 3l-4 18",
"map":"M2 6l7-3 6 3 7-3v15l-7 3-6-3-7 3z M9 3v15M15 6v15",
"battle":"M5 22V3m0 1q5-3 9 0 4 2 7 0v10q-4 2-8 0-5-2-8 0",
"folder":"M3 5q0-1 2-1h5l3 3h6q2 0 2 2v9q0 2-2 2H5q-2 0-2-2z M3 10h18",
"save":"M4 3h13l4 4v13q0 1-1 1H4q-1 0-1-1V4q0-1 1-1z M7 3v6h9V3 M7 21v-8h10v8",
"undo":"M8 5l-5 5 5 5 M3 10h10q8 0 8 9",
"redo":"M16 5l5 5-5 5 M21 10h-10q-8 0-8 9",
"move":"M12 2v20 M2 12h20 M9 5l3-3 3 3 M5 9l-3 3 3 3 M19 9l3 3-3 3 M9 19l3 3 3-3",
"rotate":"M20 4v6h-6 M20 10a8.3 8.3 0 1 0-1 7",
"copy":"M10 9h9q2 0 2 2v8q0 2-2 2h-9q-2 0-2-2v-8q0-2 2-2 M5 16q-2 0-2-2V5q0-2 2-2h9q2 0 2 2v1",
"flip":"M12 2v2m0 3v3m0 4v3m0 3v2 M8 6v12H2zM16 6v12h6z",
"delete":"M3 6h18M9 6V3h6v3 M5 6l1 13q0 2 2 2h8q2 0 2-2l1-13 M10 10v7M14 10v7",
"eye":"M2 12Q12-3 22 12 12 27 2 12z M15 12a3 3 0 1 0-6 0 3 3 0 0 0 6 0",
"reset":"M3 9V4h5M16 4h5v5M3 15v5h5M16 20h5v-5 M15 12a3 3 0 1 0-6 0 3 3 0 0 0 6 0",
"multi":"M3 7V3h4 M17 3h4v4 M3 17v4h4 M17 21h4v-4 M7 12l3 3 7-7",
"hand":"M7 11V5a1.5 1.5 0 0 1 3 0v5-7a1.5 1.5 0 0 1 3 0v7-6a1.5 1.5 0 0 1 3 0v7-4a1.5 1.5 0 0 1 3 0v8q0 7-7 7-4 0-6-4l-3-6q0-3 3-1l1 1",
"down":"M6 9l6 6 6-6",
"next":"M9 6l6 6-6 6",
"home":"M3 10L12 3l9 7v10H15v-7H9v7H3z",
"back":"M15 6l-6 6 6 6",
"close":"M6 6l12 12 M6 18L18 6",
"plus":"M5 12h14M12 5v14",
"minus":"M5 12h14",
"help":"M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0 M9 9q0-3 3-3t3 3q0 2-2 3t-1 2 M12 17v.1",
"play":"M6 4q0-2 2-1l13 8q2 1 0 2L8 21q-2 1-2-1z",
"ok":"M4 12l5 5L20 6",
"pencil":"M4 15L16 3q1-1 2 0l3 3q1 1 0 2L9 20l-6 1zM14 5l5 5",
"grid":"M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
"search":"M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0M15 15l6 6",
"sound":"M3 9h4l5-5v16l-5-5H3z M16 8q4 4 0 8 M19 5q7 7 0 14",
"settings":"M3 6h4m4 0h10M3 18h10m4 0h4 M11 6a2 2 0 1 0-4 0 2 2 0 1 0 4 0M17 18a2 2 0 1 0-4 0 2 2 0 1 0 4 0 M3 12h8m4 0h6M15 12a2 2 0 1 0-4 0 2 2 0 1 0 4 0",
"palette":"M12 2a10 10 0 1 0 0 20q3 0 2-3t2-3h2q4 0 4-5 0-9-10-9 M6 12h.4m1.6-5h.4m5-1h.4m3 4h.4",
"bolt":"M14 2L4 14h7l-1 8 10-12h-7z",
"star":"M12 2l3 7 7 1-5 5 1 7-6-4-6 4 1-7-5-5 7-1z",
"cube":"M3 7l9-5 9 5v10l-9 5-9-5zM3 7l9 5 9-5M12 12v10",
"layers":"M2 7l10-5 10 5-10 5zM2 12l10 5 10-5 M2 17l10 5 10-5"
}
static var icons:Dictionary={}

static func icon(key:String,dim:int=24,solid:=false)->Texture2D:
	var id:=key+str(dim)+("_solid" if solid else "")
	if not icons.has(id):
		var img:=Image.new()
		var src:String='<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 24 24"><path fill="%s" stroke="white" stroke-width="2.15" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % [dim,dim,"white" if key=="play" or solid else "none",PATHS[key]]
		img.load_svg_from_string(src,3)
		img.resize(dim,dim,Image.INTERPOLATE_LANCZOS)
		icons[id]=ImageTexture.create_from_image(img)
	return icons[id]

static func action(key:String,callback:Callable,text:String="",style:String="flat",dim:int=24,size:int=19)->Button:
	var b:=btn(text,callback,style,size)
	b.icon=icon(key,dim)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	if text.is_empty():
		for prop in ["normal","pressed","hover","disabled"]:
			b.get_theme_stylebox(prop).set_content_margin_all(3)
	return b

static func hbox(gap:int=8)->HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	return h

static func vbox(gap:int=8)->VBoxContainer:
	var h:=VBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	return h

static func spacer()->Control:
	var c:=Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c

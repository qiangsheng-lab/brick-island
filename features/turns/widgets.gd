extends RefCounted
const FieldSelector=preload("res://features/battle/field_selector.gd")
const UI=preload("res://shared/ui/ui.gd")
const NAVY="183555"
const FAINT="4d6788"
const SEA="07775b"
const CORAL="b34332"
const GOLD="a45c0a"
const BLUE="215acf"

static func clear(node:Control):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func row(node:Control,gap:=9)->HBoxContainer:
	var h:=UI.hbox(gap)
	node.add_child(h)
	return h

static func column(node:Control,gap:=8)->VBoxContainer:
	var v:=UI.vbox(gap)
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.add_child(v)
	return v

static func text(node:Control,title:String,dim:=19,col:=NAVY,bold:=false)->Label:
	# Attach to the app theme before shaping CJK text. Otherwise Godot
	# searches system fonts once per control on every order.
	var l:=UI.label("",dim,col,bold)
	node.add_child(l)
	l.text=title
	return l

static func wrap(node:Control,title:String,dim:=18,col:=FAINT,bold:=false)->Label:
	var l:=text(node,title,dim,col,bold)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return l

static func gap(node:Control):
	var blank:=UI.spacer()
	blank.size_flags_vertical=Control.SIZE_EXPAND_FILL
	node.add_child(blank)

static func block(node:Control,color:="eef5ff",inset:=13,r:=14)->PanelContainer:
	var card:=UI.panel(color,inset,r)
	card.add_theme_stylebox_override("panel",UI.pad(UI.box(color,r),inset))
	node.add_child(card)
	return card

static func field_sizes(node:Control,current:int,action:Callable):
	var sizes:=FieldSelector.new()
	node.add_child(sizes)
	sizes.setup(current,action,true)

static func button(node:Control,title:String,action:Callable,style:="soft",h:=53,dim:=19,icon:="",w:=0)->Button:
	var b:=UI.btn("",action,style,dim)
	b.add_theme_font_override("font",UI.BOLD)
	b.custom_minimum_size=Vector2(w,h)
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if not w:b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if icon!="":
		b.icon=UI.icon(icon,dim+3)
		b.add_theme_constant_override("h_separation",7)
	node.add_child(b)
	b.text=title
	return b

static func button_text(node:Control,title:String,hint:String,action:Callable,selected:=false,h:=76)->Button:
	var b:=button(node,title+"\n"+hint,action,"primary" if selected else "soft",h,18)
	b.tooltip_text=title
	b.accessibility_name=title
	b.accessibility_description=hint
	return b

static func centered(node:Control,title:String,dim:=19,col:=NAVY)->Label:
	var l:=text(node,title,dim,col,true)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return l

static func caption(b:Button,name:String):
	b.accessibility_name=name
	b.tooltip_text=name

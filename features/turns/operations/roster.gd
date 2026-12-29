extends Button
## Wide selection targets independent of tank spacing or camera position.
const Orders=preload("res://core/turns/operations/orders.gd")
const UI=preload("res://shared/ui/ui.gd")
const Squad=Orders.Squad
const ROLE=["tank","bolt","battle","cube","plus"]
var role:int
var hp:int
var state:String
var selected:bool

func _init(id:int,life:int,description:String,active:bool):
	role=id
	hp=life
	state=description
	selected=active
	focus_mode=FOCUS_NONE
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	accessibility_name="蓝队"+Squad.NAMES[id]
	tooltip_text=accessibility_name
	accessibility_description="耐久 %d，%s"%[life,state]
	custom_minimum_size=Vector2(144,74)
	size_flags_horizontal=SIZE_EXPAND_FILL
	for kind in ["normal","hover","pressed","focus","disabled"]:add_theme_stylebox_override(kind,StyleBoxEmpty.new())

func _write(at:Vector2,label:String,dim:int,ink:String):
	draw_string(UI.BOLD,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,dim,Color(ink))

func _draw():
	var tone:="1c56c4" if selected else ("deecff" if is_hovered() else "f0f6fc")
	var rect:=Rect2(Vector2.ZERO,size)
	draw_style_box(UI.box(tone,12),rect)
	var slot:=Vector2(30,30)
	draw_circle(slot,19,Color("407be0" if selected else "d8e8ff"))
	var color:="ffffff" if selected else "174ab2"
	draw_texture_rect(UI.icon(ROLE[role],23),Rect2(slot-Vector2.ONE*12,Vector2.ONE*24),false,Color(color))
	_write(Vector2(58,26),Squad.NAMES[role],18,"ffffff" if selected else "14375c")
	_write(Vector2(58,49),state+"  "+str(hp),15,"d8edff" if selected else "466886")
	var track:=Rect2(13,58,size.x-26,7)
	draw_style_box(UI.box("103886" if selected else "cedae8",4),track)
	track.size.x*=float(hp)/Squad.HEALTH[role]
	if hp>0:draw_style_box(UI.box("ffa642" if hp*2<=Squad.HEALTH[role] else ("61ffd3" if selected else "19ae86"),4),track)

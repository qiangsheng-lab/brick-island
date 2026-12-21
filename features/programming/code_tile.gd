extends Control
## A puzzled instruction with a large parameter target. The containing editor
## handles the drag gesture so the same path works on touch and desktop.
const VM = preload("res://core/programming/code_vm.gd")
const UI = preload("res://shared/ui/ui.gd")
const FONT = preload("res://assets/sans.otf")

var row:Array
var source:int
var color:Color
var owner_editor
var selected := false
var active := false
var is_header := false
var library := false
var core_width := 255.0
var field := Rect2()
var value := ""
var caption := ""
var units := ""
var box:StyleBoxFlat
var indent := 0

func prepare(editor, data:Array, from:int, width:float, nest:int=0):
	owner_editor = editor
	row = data
	source = from
	is_header = from == -2
	library = from == -1
	core_width = width
	indent = nest
	var op:String = data[0]
	var def:Array = VM.BLOCKS[op] if not is_header else [0,data[1]]
	color = Color("E18C09") if is_header else Color(VM.COLORS[def[0]])
	caption = def[1]
	if def.size() > 2:
		value = VM.OPTIONS[op][data[1]] if VM.OPTIONS.has(op) else str(data[1])
		units = def[5]
		var a := 24.0 if is_header else (18.0 if library else 20.0)
		var start := FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,int(a)).x+36.0
		var w := maxf(58.0,FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,int(a)).x+22)
		if library and data.size()>2:
			w -= 13
			start -= 5
		field = Rect2(start,8,w,37)
	custom_minimum_size = Vector2(width,56 if library or is_header else 53)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	box = UI.box(color.to_html(),10)
	if owner_editor != null:
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	return self

func _gui_input(event):
	if owner_editor == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		owner_editor.grab_tile(self,event.position)
		accept_event()

func _text(pos:Vector2, txt:String, fs:int, ink:Color=Color.WHITE):
	draw_string(FONT,pos,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)
	draw_string(FONT,pos+Vector2(0.45,0),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)

func _draw():
	var height := size.y-1
	var w := size.x
	var x := 0.0
	if not library:
		for d in indent:
			draw_rect(Rect2(d*23,0,8,height+3),Color("EEC976"))
		x += indent*23
		w = minf(core_width, size.x-x)
	if row[0] == "end":
		w -= 28
	var hovered := get_rect().has_point(get_local_mouse_position()+position) and owner_editor!=null
	var tint := color.lightened(0.09) if hovered else color
	var shadow := tint.darkened(0.18)
	var rect := Rect2(x,0,w,height-2)
	if selected or active:
		var ring := Color("FFB423") if active else Color("173256")
		draw_style_box(UI.box(ring.to_html(),13),rect.grow(4))
		draw_style_box(UI.box("FFFFFF",12),rect.grow(2))
	box.bg_color = shadow
	draw_style_box(box,Rect2(x,3,w,height-1))
	box.bg_color = tint
	draw_style_box(box,rect)
	if not library and not is_header:
		draw_style_box(UI.box(shadow.to_html(),5), Rect2(x+25,-3,35,9))
	if is_header:
		draw_line(Vector2(x+20,16),Vector2(x+20,38),Color.WHITE,2.3,true)
		draw_colored_polygon(PackedVector2Array([Vector2(x+20,16),Vector2(x+39,22),Vector2(x+20,29)]),Color.WHITE)
	elif library:
		draw_line(Vector2(w-33,26),Vector2(w-19,26),Color.WHITE,2.0,true)
		draw_line(Vector2(w-26,19),Vector2(w-26,33),Color.WHITE,2.0,true)
	elif row[0]!="end" and row[0]!="else":
		for i in 2:
			for j in 3:
				draw_circle(Vector2(x+w-28+7*i,19+7*j),2.1,Color("FFFFFFAD"))
	if not library:
		var tx:float = x+25+(23 if VM.opens(row[0]) or row[0]=="else" else 0)
		draw_style_box(UI.box(shadow.to_html(),4),Rect2(tx,height-3,35,9))
		draw_style_box(UI.box(tint.to_html(),4),Rect2(tx,height-6,35,10))
	var fs := 18 if library else 20
	_text(Vector2(x+(51 if is_header else 20),34),caption,fs)
	if value != "":
		var f := Rect2(field.position+Vector2(x,0),field.size)
		draw_style_box(UI.box(shadow.to_html(),18),f.grow(1))
		draw_style_box(UI.box("FFFFFF",18),f)
		var tw := FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		_text(Vector2(f.position.x + (f.size.x-tw)*0.5,34),value,fs,tint.darkened(0.24))
		_text(Vector2(f.end.x+10,34),units,fs)
		if row.size()>2:
			var second := Rect2(f.end.x+fs+16,8,fs*4+17,37)
			draw_style_box(UI.box("FFFFFF",18),second)
			var reaction:String = VM.REACTIONS[row[2]]
			tw = FONT.get_string_size(reaction,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			_text(Vector2(second.position.x+(second.size.x-tw)*0.5,34),reaction,fs,tint.darkened(0.24))
	if active:
		draw_circle(Vector2(x+w-54,height*0.5),6.5,Color("FFD55B"))

extends Button
## The board receives only the information visible in this phase of the game.
const UI=preload("res://shared/ui/ui.gd")
const Atlas=preload("res://features/hide_seek/seek_map.gd")
const LAND=[0,1,2,3,2,3,0,1,3,1,0,2]
const GRASS=["c6ee8e","d2f290","ffe09a","b9eaa7"]
const EDGE=["77be62","80bf53","dfa951","62ba72"]
var tile:Texture2D
var kitty:Texture2D
var coord:String
var index:int
var clue:Variant=null
var active:=false
var near:=false
var source:=false
var goal:=false
var destination:=false
var answer:=false
var flash:=0.0

func _init():
	focus_mode=Control.FOCUS_NONE
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for style in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		add_theme_stylebox_override(style,StyleBoxEmpty.new())

func pop():
	flash=1.0
	var anim:=create_tween()
	anim.tween_method(func(v:float): flash=v;queue_redraw(),1.0,0.0,.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _picture(tex:Texture2D,area:Rect2,tint:=Color.WHITE):
	if not tex:return
	var ratio:=minf(area.size.x/tex.get_width(),area.size.y/tex.get_height())
	var s:=tex.get_size()*ratio
	draw_texture_rect(tex,Rect2(area.get_center()-s*.5,s),false,tint)

func _pill(txt:String,r:Rect2,bg:String,ink:String,sz:int):
	draw_style_box(UI.box(bg,12),r)
	draw_string(UI.BOLD,r.position+Vector2(0,r.size.y*.5+sz*.37),txt,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,sz,Color(ink))

func _draw():
	var open:=clue!=null
	var frame:=Rect2(0,0,size.x,size.y-5)
	var col:=Color("d5e9c8" if open else GRASS[LAND[index]])
	if is_pressed():col=col.darkened(.04)
	elif is_hovered() and not disabled: col=col.lightened(.12)
	draw_style_box(UI.box("499974" if open else EDGE[LAND[index]],22),Rect2(Vector2(0,5),frame.size))
	draw_style_box(UI.box(col.to_html(),22),frame)
	if not open:
		var socket:=Atlas.socket()
		var count:=(frame.size/Vector2(38,32)).round().max(Vector2.ONE)
		var spacing:=frame.size/count
		for row in int(count.y):
			for col_index in int(count.x):
				var center:=(Vector2(col_index,row)+Vector2(.5,.5))*spacing
				if center.x<68 and center.y<48: continue # Coordinate tag.
				draw_texture_rect(socket,Rect2(center-Vector2(9,6),Vector2(18,14)),false,Color("ffffff60"))
	_picture(tile,frame.grow(-13),Color(1,1,1,.31 if open else 1.0))
	_pill(coord,Rect2(11,10,48,32),"ffffffed","355656",19)
	if kitty:
		var area:=frame.grow(-14) if open else Rect2(frame.size*Vector2(.49,.43),frame.size*Vector2(.50,.55))
		_picture(kitty,area.grow(sin(flash*PI)*9.0))
		if open or answer:
			_pill("找到啦" if open else "藏在这",Rect2(size.x-87,9,77,32),"098768" if open else "d86617","ffffff",17)
	if open:
		var r:=Rect2(frame.end-Vector2(86,57),Vector2(76,48))
		draw_style_box(UI.box("2766eb" if clue else "e6eff6",18,"ffffff",3),r)
		var paw:=Color.WHITE if clue else Color("536e8b")
		var c:=r.position+Vector2(24,23)
		for pt in [Vector2(-10,-3),Vector2(-4,-9),Vector2(4,-9),Vector2(10,-3)]:
			draw_circle(c+pt,3.5,paw,true,-1,true)
		for pt in [Vector2(0,3),Vector2(-4,7),Vector2(4,7)]:
			draw_circle(c+pt,5.8,paw,true,-1,true)
		draw_string(UI.BOLD,r.position+Vector2(39,34),str(clue),HORIZONTAL_ALIGNMENT_CENTER,30,27,paw)
	if goal:
		var c:=frame.get_center()
		draw_circle(c,39,Color.WHITE,true,-1,true)
		draw_circle(c,34,Color("fb8519"),true,-1,true)
		draw_line(c-Vector2(15,0),c+Vector2(15,0),Color.WHITE,6,true)
		draw_line(c-Vector2(0,15),c+Vector2(0,15),Color.WHITE,6,true)
	elif destination:
		_pill("搬到这里",Rect2(frame.end-Vector2(115,47),Vector2(104,38)),"d95a14","ffffff",19)
	if active or near or goal or source:
		var color:="ff8620" if goal or source else ("ffffff" if active else "2676ee")
		draw_style_box(UI.box("00000000",22,color,5),frame)
		draw_style_box(UI.box("00000000",17,"2973ed" if active else "ffffffad",2),frame.grow(-5))

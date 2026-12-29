extends Control
## Original socket-faced advisers with different helmets and silhouettes.
const UI=preload("res://shared/ui/ui.gd")
var advisor:int
var side:int
var points:int

func _init(id:int,team:int,amount:=-1):
	advisor=id
	side=team
	points=amount
	custom_minimum_size=Vector2(70,70)
	mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_vertical=SIZE_SHRINK_CENTER

func _box(x:float,y:float,w:float,h:float,c:String,r:int):
	draw_style_box(UI.box(c,r),Rect2(x,y,w,h))

func _draw():
	var hue:String=["23a6ff","ff744f"][side]
	var dark:String=["224fb9","b94242"][side]
	var highlight:String=["7ce9ff","ffcb88"][side]
	var accent:String=["ffe056","d0e7ff","77ffc2"][advisor]
	draw_circle(Vector2(35,35),33,Color(dark))
	draw_arc(Vector2(35,35),32,0,TAU,50,Color(highlight),2,true)
	_box(18,44,34,17,dark,7)
	_box(14,17,42,39,hue,12)
	_box(11,24,48,32,highlight,10)
	_box(14,24,42,29,hue,9)
	_box(16,28,38,22,"163156",9)
	for i in [0,1]:
		_box(24+17*i,33,5,8,highlight,3)
		draw_circle(Vector2(26+17*i,34),1.6,Color.WHITE)
		_box(8+i*48,31,6,14,dark,3)
	draw_arc(Vector2(35,39),5,.24,2.88,12,Color("ffffff"),2.3,true)
	_box(12,22,46,5,accent,3)
	match advisor:
		0:
			for s:int in [-1,1]:
				for j in 2:
					var p:=Vector2(35+s*17,20+j*4)
					var wing:=PackedVector2Array([p,p+Vector2(s*(11-j*4),-9+j*3),p+Vector2(s*8,1),p+Vector2(0,3)])
					draw_colored_polygon(wing,Color(accent))
			draw_colored_polygon(PackedVector2Array([Vector2(35,6),Vector2(42,20),Vector2(28,20)]),Color(accent))
		1:
			_box(20,11,30,11,dark,4)
			for i in 3:_box(20+i*11,9,8,9,accent,2)
			_box(32,12,6,12,accent,2)
		2:
			_box(25,7,20,17,accent,6)
			_box(33,9,4,12,"007f68",1)
			_box(29,13,12,4,"007f68",1)
	if points>=0:
		for j in 5:_box(7+12*j,61,9,6,"ffcf48" if j<points else "466689",3)

extends Node2D
## Side elevation, facing right. The parent moves the chassis over the two
## contact points (-32, 0) and (32, 0) in truck-local pixels.
const Socket=preload("res://features/bridge/bridge_socket.gd")
const RADIUS:=11.5
const CARGO=["12aed5","14bc86","fb664a","4c80e7","ee476d","9363e3"]
var _wheels:Array[Node2D]=[]
var _units:=0
var _angle:=0.0

func configure(load_units:int,travel:float):
	var amount:=clampi(load_units,0,40)
	if amount!=_units:
		_units=amount
		queue_redraw()
	_angle=travel/RADIUS
	for wheel in _wheels: wheel.rotation=_angle

func _ready():
	# Only the rims and tread rotate. All geometry stays cached as the truck rolls.
	for x in [-32,32]:
		var wheel:=Node2D.new()
		wheel.position=Vector2(x,-RADIUS)
		wheel.rotation=_angle
		wheel.draw.connect(_rim.bind(wheel))
		add_child(wheel)
		_wheels.append(wheel)

func _box(x:float,y:float,w:float,h:float,tint:String,r:int=0):
	var rect:=Rect2(x,y,w,h)
	if r==0:
		draw_rect(rect,Color(tint))
	else:
		var style:=StyleBoxFlat.new()
		style.set_corner_radius_all(r)
		style.bg_color=Color(tint)
		draw_style_box(style,rect)

func _face(tint:String,points:Array):
	var p:=PackedVector2Array()
	for i in range(0,points.size(),2): p.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(p,Color(tint))

func _stud(x:float,y:float,tint:Color):
	Socket.paint(self,Vector2(x,y),3.2,tint,true)

func _cargo():
	# A block per unit through twelve. Heavy cargo consolidates into reinforced
	# crates, with an additional tie-down at each filled stack.
	var count:=mini(_units,12)
	var offset:=0
	for row in range(4):
		var cols:=mini(3,count-offset)
		if cols<=0: break
		var y:=-28.0-(row+1)*8.35
		for j in cols:
			var x:=-23.5-cols*8.4+16.8*j
			var grade:=clampi((_units-12+11-offset-j)/12,0,3)
			var paint:=Color(CARGO[(j+row*2)%CARGO.size()] if grade==0 else ["","ef554b","a253de","dd364e"][grade])
			var top:=paint.lightened(.35).to_html(false)
			_face(paint.darkened(.3).to_html(false),[x,y+1,x+16.6,y+1,x+16.6,y+7,x+15,y+8.5,x+1.6,y+8.5,x,y+7])
			_face(paint.to_html(false),[x,y+1,x+15,y+1,x+15,y+6,x+13.8,y+7,x+1.6,y+7,x,y+6])
			_face(top,[x,y+1,x+1.6,y-1,x+15,y-1,x+16.6,y+1,x+15,y+1.6,x+1.6,y+1.6])
			_stud(x+4.2,y-.8,paint)
			_stud(x+12.2,y-.8,paint)
			if grade>0:
				_box(x+6.2,y+.2,4,7.7,"38476a")
				_box(x+7,y+2,2.5,3,"ffce49")
		offset+=cols

func _driver():
	# Helmet, little builder and steering column, clipped by the door below.
	_box(16,-38,13,10,"1575bf",3)
	_box(23,-36,10,4,"29a5e7",2)
	_face("183856",[33,-29,34.6,-37.6,36.5,-36.7,36,-29])
	_box(29.4,-36,4,4,"ffbc60",2)
	_box(16,-47,13.7,11.5,"db8131",4)
	_box(17.4,-47,12.5,10.5,"ffcf71",4)
	draw_circle(Vector2(27,-42.1),1.05,Color("37304a"),true,-1,true)
	draw_arc(Vector2(27.8,-40.2),1.6,.42,2.6,8,Color("97442e"),.9,true)
	_box(14.8,-51.3,14.9,6.2,"e84429",4)
	_box(18,-51.3,10,4.7,"ff613a",3)
	_box(22,-52,2.5,5.4,"ff9959",1)
	_box(14,-46.9,18.7,2.5,"c7391d",1)
	_box(14,-47.3,18.7,1.6,"ff8860",1)

func _cab():
	# Cab surround and deep blue front pane.
	_face("ab631b",[7,-18,7,-53,37,-53,45,-32,50,-31,50,-17])
	_face("ffbc0d",[7,-21,7,-54,37,-54,45,-32,49,-31,49,-19])
	_face("d27716",[32,-53,37,-53,45,-32,38,-32])
	_face("145584",[34,-52,37,-52,44,-32,38,-32])
	_face("60d8ff",[35,-51,36.8,-51,42.6,-33,39,-33])
	_box(10,-53,26,24,"184268",3)
	_box(11,-51.5,24,21.5,"58caf3",2)
	_face("adeafa",[11,-50,20,-50,11,-39])
	_face("279edc",[12,-31,35,-46,35,-31])
	_driver()
	# Pillars and the transverse roof slab with two exposed studs.
	_box(6,-56,33,4.5,"b76613",2)
	_box(5,-57,34,4,"ffb410",2)
	_box(5,-57.5,34,1.8,"fff18c",1)
	_stud(13,-59,Color("ffb10e"))
	_stud(22,-59,Color("ffb10e"))
	_box(30,-61,6.2,4,"ff6a17",2)
	_box(30.8,-61,3.5,2.2,"ffbc40",1)
	_box(29,-58.5,8,1.6,"394664",1)
	# Door, mirror, front hood and lamp.
	_box(7,-31,41,12,"f69708",1)
	_box(9,-31,28,11,"cf7511",1)
	_box(10,-31,26,10,"ffbf13",1)
	_box(10,-31,26,1.3,"ffed78")
	_box(12,-28.8,6,2.5,"754019",1)
	_box(37,-35.6,3,7,"234565",1)
	_box(35.4,-39.5,6,7.8,"163957",2)
	_box(36.4,-38.7,4,4.7,"86d8ed",1)
	_box(40,-30,10,12,"e28611",2)
	_box(40,-31,10,8.4,"ffc52a",1)
	_box(40,-31,10,1.4,"fff4a1",1)
	_box(45,-28,6.8,6,"634638",1)
	_box(46,-27.4,6,4.3,"ffffda",1)
	_box(46,-21,4,3,"a13926",1)

func _draw():
	# Dark steel chassis and battery box behind the wheels.
	_box(-51,-22,101,10,"173752",2)
	_box(-50,-21,98,3.2,"44627d",1)
	_box(-14,-19,27,12,"213d57",2)
	_box(-13,-18,25,9,"7694a9",2)
	_box(-13,-18,25,2,"c6dce8",1)
	for x in [-9,-5,-1,3,7]: _box(x,-15,2.4,4,"304e64",1)
	_box(-54,-18,10,6,"1f415c",1)
	_box(-55,-18,10,2,"a4bed1",1)
	_box(42,-18,13,7,"24415a",2)
	_box(43,-18,12,3,"a8c3d6",1)
	_box(49,-14.7,5.5,2.1,"ffb220",1)
	_cargo()
	# Load bed, vertical ends and black hazard stripes.
	_box(-53,-30,59,10,"b35d16",1)
	_box(-53,-30,59,7.6,"ffae09",1)
	_box(-53,-30.5,59,1.8,"fff38e",1)
	for x in [-53,2]:
		_box(x,-36,4,12,"d47912",1)
		_box(x,-36,3.6,9,"ffbb1c",1)
		_box(x,-36.3,4,1.8,"ffed80",1)
	_box(-54,-25,4,5.8,"eb3c29",1)
	_box(-54,-25,4,2,"ffa389",1)
	for x in [-16,-9,-2]:
		_face("4a382b",[x,-23,x+3,-28,x+6,-28,x+3,-23])
	_cab()
	for x in [-32,32]:
		# Raised guards and tread. Their centers remain fixed on the axles.
		_face("743d17",[x-16,-12,x-16,-19,x-10,-26,x+9,-26,x+16,-19,x+16,-12])
		_face("f49012",[x-16,-15,x-16,-20,x-10,-26,x+9,-26,x+16,-20,x+16,-15])
		_box(x-10,-26,20,2.3,"ffe278",1)
		var center:=Vector2(x,-RADIUS)
		draw_circle(center,RADIUS,Color("14263e"),true,-1,true)
		draw_circle(center,9.3,Color("304258"),true,-1,true)
		draw_circle(center,7.7,Color("0c1c31"),true,-1,true)
		draw_circle(center,6.45,Color("9eb6cc"),true,-1,true)
		draw_arc(center,5.9,3.55,5.94,15,Color("eef9ff"),1.1,true)
		draw_circle(center,4.8,Color("57718b"),true,-1,true)
		draw_circle(center,3.1,Color("ffba1d"),true,-1,true)

func _rim(wheel:Node2D):
	for i in 12:
		var angle:=i*TAU/12.0
		var axis:=Vector2.from_angle(angle)
		wheel.draw_line(axis*9.4,Vector2.from_angle(angle+.075)*11.1,Color("536075"),1.7,true)
		if i%2==0: wheel.draw_circle(axis*4.3,.95,Color("e7f6ff"),true,-1,true)
	wheel.draw_circle(Vector2(0,-1.1),1.4,Color("ffe881"),true,-1,true)

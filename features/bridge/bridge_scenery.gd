extends Control
## A toy valley behind the build surface. The bridge and truck own the foreground.
## Coordinates are in a 1000 × 600 frame. Only the deck thickness is in screen pixels.
const Socket=preload("res://features/bridge/bridge_socket.gd")
const BANK:=130.0
const DECK:=252.0
const WATER:=481.5
const THEMES=[
	# Sky, horizon, peaks, hills, pale mist, grass, rock, water, deep water.
	["71cafa","e2f8ff","a6d6ea","8ed2bb","e4f8f9","79ce45","c9915e","65d9ef","269ad9"],
	["ffb396","fff1cb","f1c49c","edb386","fff1d9","dab441","d57549","68d7db","2da4bf"],
	["8dbbf4","f0fbff","b5cfe9","96bdd8","e8f5ff","e0f6ff","8298bf","85e3f7","329fd4"],
	["697aca","ffdecb","bcb3db","aeb4d4","f3eafb","73bb9d","9780a7","80bbed","4c70bc"]
]
var _level:=0
var _span:=4
var _theme:Array=THEMES[0]

func _init():
	mouse_filter=MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func configure(level_index:int,n:int):
	_level=posmod(level_index,THEMES.size())
	_theme=THEMES[_level]
	_span=n
	queue_redraw()

func _c(i:int)->Color:
	return Color(_theme[i])

func _gradient(y:float,end:float,upper:Color,lower:Color):
	draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(1000,y),Vector2(1000,end),Vector2(0,end)]),
		PackedColorArray([upper,upper,lower,lower]))

func _quad(x:float,y:float,w:float,h:float,tone:Color):
	draw_rect(Rect2(x,y,w,h),tone)

func _shape(pts:Array,tone:Color):
	var polygon:=PackedVector2Array()
	for i in range(0,pts.size(),2):
		polygon.append(Vector2(pts[i],pts[i+1]))
	draw_colored_polygon(polygon,tone)

func _oval(x:float,y:float,w:float,h:float,tone:Color):
	var pts:=PackedVector2Array()
	for i in 20:
		pts.append(Vector2(x+w*cos(i*TAU/20),y+h*sin(i*TAU/20)))
	draw_colored_polygon(pts,tone)

func _pill(x:float,y:float,w:float,h:float,tone:Color):
	if tone.a<1:
		draw_line(Vector2(x,y),Vector2(x+w,y),tone,h,true)
		return
	draw_circle(Vector2(x+h/2,y),h/2,tone,true,-1,true)
	_quad(x+h/2,y-h/2,w-h,h,tone)
	draw_circle(Vector2(x+w-h/2,y),h/2,tone,true,-1,true)

func _cloud(x:float,y:float,s:float):
	var light:=Color("fff2ed") if _level in [1,3] else Color("f8fdff")
	var dark:=light.lerp(_c(0),.15)
	_pill(x+4*s,y+4*s,162*s,22*s,dark)
	for ball in [[33,13,17],[64,25,28],[96,20,22],[125,12,16]]:
		draw_circle(Vector2(x+ball[0]*s,y-ball[1]*s),ball[2]*s,light,true,-1,true)
	_pill(x,y-1*s,164*s,22*s,light)
	_pill(x+123*s,y+18*s,28*s,5*s,light)
	_pill(x+170*s,y+2*s,17*s,7*s,light)

func _sky():
	_gradient(0,238,_c(0),_c(1))
	_quad(0,238,1000,WATER-238,_c(1))
	var sun:=Vector2([734,265,660,777][_level],[84,108,77,73][_level])
	for i in range(3,0,-1):
		draw_circle(sun,36+i*13,Color("fffbd117"),true,-1,true)
	draw_circle(sun,35,Color("fff6e1") if _level==3 else Color("ffed8e"),true,-1,true)
	draw_circle(sun-Vector2(0,3),32,Color("fff9c9"),true,-1,true)
	if _level==3:
		for i in 26:
			var pos:=Vector2(10+(i*137)%977,10+(i*29)%111)
			draw_circle(pos,1+i%2,Color("ffedd7cd"),true,-1,true)
			if i%3==0:
				draw_line(pos-Vector2(0,4),pos+Vector2(0,4),Color("fffce2"),1.0,true)
				draw_line(pos-Vector2(4,0),pos+Vector2(4,0),Color("fffce2"),1.0,true)
	for puff in [[-45,79,.84],[165,110,.58],[397,74,1.04],[801,109,.61],[929,56,.92]]:
		_cloud(puff[0]+(_level%2)*43,puff[1]+(_level%3)*7,puff[2])
	for j in 3:
		var p:=Vector2(327+24*j,67+[10,0,5][j])
		draw_polyline(PackedVector2Array([p+Vector2(-6,-3),p,p+Vector2(6,-4)]),Color("45668d90"),2,true)

func _mountains():
	for info in [[20,123,193],[184,139,196],[338,118,203],[575,151,227],[788,132,179],[923,103,184]]:
		var x:float=info[0]+14*(_level%2)
		var y:float=info[1]-(20 if _level==2 else 0)
		var r:float=info[2]
		var tint:=_c(2)
		if _level==1:
			# Flat sandstone mesas with a step on each terrace.
			_shape([x-r,309,x-r*.44,y+72,x-r*.32,y+72,x-r*.25,y,x+r*.12,y,x+r*.15,y+36,x+r*.3,y+36,x+r*.4,y+89,x+r,309],tint)
			_shape([x-r*.05,y,x+r*.12,y,x+r*.15,y+36,x+r*.3,y+36,x+r*.4,y+89,x+r,309,x+r*.2,309],tint.darkened(.055))
		else:
			_shape([x-r,307,x-r*.44,y+57,x-r*.31,y+55,x,y,x+r,307],tint)
			_shape([x,y,x+r,307,x+r*.1,307,x+r*.19,y+82,x+r*.06,y+57],tint.darkened(.055))
			_shape([x-r*.24,y+43,x,y,x+r*.21,y+(307-y)*.21,x+12,y+28,x-5,y+41,x-13,y+30],tint.lightened(.81 if _level==2 else .61))
	# Haze lowers contrast behind the sockets and the moving test truck.
	_gradient(158,284,Color(_c(4),0),_c(4))
	_quad(0,284,1000,WATER-284,_c(4))
	for i in 2:
		var col:=_c(3).lerp(_c(4),.15+i*.19)
		for j in 6:
			var x:=j*204-43*i
			var y:=220+75*i+int(sin((j+_level)*1.74)*19)
			_oval(x,y+100,183,106,col)
	_gradient(183,378,Color(_c(4),0),_c(4))
	_quad(0,378,1000,WATER-378,_c(4))

func _river():
	_gradient(WATER,600,_c(7),_c(8))
	_quad(0,WATER,1000,4,_c(7).lightened(.47))
	# Scatter small highlights evenly, keeping them fixed through resizes.
	var rng:=RandomNumberGenerator.new()
	rng.seed=70*_span+_level
	for i in 32:
		var x:=125*(i%8)+rng.randf_range(-10,67)
		var y:=WATER+14+floorf(i/8.0)*28+rng.randf_range(0,15)
		var light:=Color("ffffff66") if i%3 else Color("2879bb42")
		_pill(x,y,19+(i*21)%46,3+i%3,light)
		if i%4==0: _pill(x+9,y+8,15,3,light)
	for i in 5:
		var p:=Vector2(161+i*169,511+i*43%79)
		draw_line(p-Vector2(4,0),p+Vector2(4,0),Color("ebffff"),2,true)
		draw_line(p-Vector2(0,4),p+Vector2(0,4),Color("ebffff"),2,true)

func _stud(x:float,y:float,r:float,col:Color):
	Socket.paint(self,Vector2(x,y-r*.44),r,col,true)

func _pine(x:float,y:float,s:float):
	_quad(x-5*s,y-30*s,10*s,30*s,Color("986341"))
	_quad(x+1*s,y-30*s,5*s,30*s,Color("714737"))
	for i in 3:
		var shade:=Color(["168a73","27b373","72cf54"][i])
		if _level==2: shade=Color(["459eaf","9ed9e9","f5ffff"][i])
		elif _level==1: shade=Color(["b45435","ec7822","ffad33"][i])
		elif _level==3: shade=Color(["276177","308b8f","56b3a0"][i])
		var r:=(28-i*5)*s
		var a:=y-(14+i*20)*s
		_shape([x-r,a,x,a-40*s,x+r,a,x,a+7*s],shade)
		_shape([x+r,a,x,a-40*s,x,a+7*s],shade.darkened(.23))
		_shape([x-r,a,x,a+7*s,x+r,a,x+r,a+4*s,x,a+12*s,x-r,a+4*s],shade.darkened(.30))
	_stud(x,y-91*s,4*s,Color("aff089") if _level!=2 else Color.WHITE)

func _house(x:float,y:float):
	var roof:=Color("ed6041") if _level!=3 else Color("4c6ac4")
	var glass:=Color("ffdf67") if _level==3 else Color("6cd1f8")
	_quad(x-30,y-45,60,45,Color("fff0c5"))
	_quad(x+12,y-45,18,45,Color("efbc84"))
	_quad(x-14,y-20,12,20,Color("916239"))
	_quad(x+14,y-69,11,26,Color("c54f39"))
	_stud(x+19,y-69,5,Color("fcd992"))
	_shape([x-35,y-42,x-10,y-69,x+34,y-42],Color("fff0c5"))
	_shape([x-10,y-69,x+11,y-69,x+35,y-42,x+15,y-42],roof)
	_shape([x-37,y-42,x-10,y-72,x+15,y-42,x+9,y-41,x-10,y-64,x-31,y-41],roof)
	_quad(x+13,y-42,22,5,roof.darkened(.26))
	for i in 3: _stud(x+9+i*7,y-56,2.8,roof)
	for pt in [[-10,-48],[3,-27],[-23,-27],[22,-26]]:
		_quad(x+pt[0]-5,y+pt[1]-6,10,12,Color("7b573e"))
		_quad(x+pt[0]-3,y+pt[1]-4,6,8,glass)

func _bank(right:bool):
	var edge:=1000.0-BANK if right else BANK
	var x:=edge if right else 0.0
	var surface:=DECK-12*600/size.y
	var base:=DECK+12*600/size.y
	var turf:=_c(5)
	var stone:=_c(6)
	# House and trees sit beyond the road, so the full width is driveable.
	_pine(x+(103 if right else 13),surface-21,1.12)
	_pine(x+(118 if right else 43),surface-22,.76)
	if right:_house(x+67,surface-19)
	else:_pine(x+77,surface-18,.62)
	_quad(x,surface-20,130,23,turf)
	_quad(x,surface-20,130,4,turf.lightened(.26))
	for i in 6:_stud(x+11+i*21,surface-18,6,turf)
	# Foam and reflection at the foot of the stone embankments.
	_oval(edge,WATER+6,42,6,Color("eeffffc8"))
	_quad(x,WATER,130,9,Color("2677a970"))
	for i in 4:
		_pill(x+i*27+5,WATER+17+i%2*7,38,5,Color("2677a956"))
	var h:=(WATER-base)/6.0
	_quad(x,base,130,WATER-base,stone.darkened(.3))
	for j in 6:
		var y:=base+h*j
		for i in 3:
			var w:=float([49,43,38][(i+j)%3])
			var px:=float(x)
			for k in i: px+=[49,43,38][(k+j)%3]
			var fill:=stone.lightened(.035*((i*2+j*3)%5))
			_quad(px+.8,y+1,w-1.6,h-2,fill)
			_quad(px+1,y+1,w-2,3,fill.lightened(.13))
			_quad(px+1,y+h-5,w-2,4,fill.darkened(.11))
			if (i+j)%3==1:
				_quad(px+8,y+12,12,5,fill.darkened(.10))
				_quad(px+20,y+19,7,5,fill.darkened(.10))
	_quad(x,base,130,20,turf.darkened(.2))
	_quad(x,base,130,15,turf)
	# A concrete bearing and a striped cap frame each endpoint.
	var bx:=edge if right else edge-28
	for j in 6:
		_quad(bx,base+j*h+1,28,h-2,Color("91a3b3"))
		_quad(bx,base+j*h+1,7,h-2,Color("becbd1"))
		_quad(bx+21,base+j*h+1,7,h-2,Color("708599"))
	_quad(bx-2,base,32,14,Color("496580"))
	_quad(bx-3,WATER-16,34,14,Color("708aa1"))
	_quad(x,surface,130,base-surface,Color("536585"))
	_quad(x,surface,130,4,Color("a7bed0"))
	_quad(x,base-5,130,5,Color("374e6d"))
	for j in 3: _quad(x+6+j*43,surface+6,28,3,Color("fff3b4"))
	_quad(bx,surface+3,28,base-surface-4,Color("354966"))
	for j in 2:
		_shape([bx+2+j*12,base-3,bx+8+j*12,surface+5,bx+14+j*12,surface+5,bx+8+j*12,base-3],Color("ffbe38"))
	if right:
		_quad(x+19,surface-118,4,116,Color("446787"))
		_quad(x+15,surface-8,12,8,Color("97b2ca"))
		draw_circle(Vector2(x+21,surface-119),4,Color("ffae13"),true,-1,true)
		for j in 3:
			for i in 5:_quad(x+23+i*7,surface-114+j*7,7,7,Color("ffffff") if (i+j)%2 else Color("234467"))

func _draw():
	if size.x<=0 or size.y<=0:return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1000,600))
	_sky()
	_mountains()
	_river()
	_bank(false)
	_bank(true)
	draw_set_transform(Vector2.ZERO)

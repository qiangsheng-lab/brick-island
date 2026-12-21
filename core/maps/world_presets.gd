extends RefCounted
## New maps are ordinary editable boards. Coordinates describe one bank in
## a 32-cell sketch, reflected across the crystal for equal travel distances.
const Sim = preload("res://core/simulation/world_sim.gd")
const NAMES:Array = ["雪岭山口","月牙绿洲","雨林浅溪","积木海港","双桥峡谷","星夜古城"]
const TIPS:Array = [
	"绕过山石，爬上积雪的山口",
	"沿着月牙湖畔寻找沙漠塔",
	"冒雨走浅滩，或绕去走桥",
	"穿过码头，沿栈桥登上小岛",
	"从峡谷两侧下坡，选桥过河",
	"沿路灯绕过护城河，穿城门"
]
const WEATHER = [4,0,3,1,5,2]

static func create(index:int,n:int=32) -> Dictionary:
	assert(index>=0 and index<NAMES.size())
	assert(n in [32,64,128])
	var board:=Sim.create_map(n,true)
	board.name=NAMES[index]
	board.weather=WEATHER[index]
	var c:=n>>1
	var s:=n>>5
	var mid:=c*n+c
	board.marks=[mid-12*s,mid+12*s,mid]
	board.units=[]
	for kind in 3:
		for side in [-1,1]:
			var offset:int=[9,9,10][kind]*side+[0,-2,2][kind]*n
			board.units.append([0 if side<0 else 1,kind,mid+offset*s])
	var rng:=RandomNumberGenerator.new()
	rng.seed=4637+index
	for row in n:
		var z:=(row-c)/float(s)
		for col in c+1:
			var x:=col/float(s)
			# One decoration sample per sketch cell, even at 128 × 128.
			# Hills, shorelines and roads scale with the map.
			var r:=rng.randf() if col%s==0 and row%s==0 else 1.0
			var tile:=0
			match index:
				0:tile=_snow(x,z,r)
				1:tile=_oasis(x,z,r)
				2:tile=_forest(x,z,r)
				3:tile=_harbor(x,z,r)
				4:tile=_canyon(x,z,r)
				5:tile=_city(x,z,r)
			var a:=row*n+c
			board.tiles[a-col]=tile
			if col<c:board.tiles[a+col]=tile
	return board

static func _snow(x:float,z:float,r:float) -> int:
	var d:=absf(z)
	var lake:=Vector2(x-11,(d-10)*1.25).length()
	if lake<3.5:return Sim.ICE
	var ridge:=clampf((8.2-x)*.59-maxf(0.0,d-4.0)*.32,0.0,4.0)
	var peak:=maxf(0.0,5.8-Vector2(x-4,d-8).length())
	var h:=clampi(floori(maxf(ridge,peak)),0,5)*20
	# Two bends flank a rocky outcrop on the approach to the summit.
	if d<=.5 and x>=4 and x<=5:return h+9
	if ((d<=.55 and (x<=2 or (x>=7 and x<=13)))
		or (d<=2 and (absf(x-2)<=.5 or absf(x-7)<=.5))
		or (absf(d-2)<=.5 and x>=2 and x<=7)):
		return h+3
	if d<3.5 and x<14:return h+4
	if r<.28 and peak>2:return h+9
	if r<1.0 and x==10 and d==4:return h+11
	if r<.15 and x>6 and d>4:return h+8
	return h+4

static func _oasis(x:float,z:float,r:float) -> int:
	# Cutting one circle from another leaves a crescent with a green rim.
	var shore:=maxf(Vector2(x,z+2.6).length()-7.54,5.65-Vector2(x,z-.5).length())
	if shore<0:return 0
	if x<=1.5 and absf(z)<=1.5:return 2
	var dune:=maxf(4.0-Vector2((x-9)*.8,z-10).length(),3.4-Vector2(x-12,z+11).length())
	var h:=maxi(0,floori(dune))*20
	if r<1.0 and ((x==9 and z in [-6.0,4.0]) or (x==3 and z==5)):return h+14
	if ((x>=8 and x<=13 and absf(z)<=.5) or (absf(x-8)<=.5 and z>=-12 and z<=3)
		or (x<=8 and (absf(z-3)<=.5 or absf(z+12)<=.5))
		or (x<=.5 and z>=0 and z<=3)):
		return h+3
	if shore<1.75:return 7 if r<.25 and x<8 else 1
	if dune>2.5 and r<.22:return h+9
	return h+2

static func _forest(x:float,z:float,r:float) -> int:
	var d:=absf(z)
	var stream:=absf(x-4.7-sin(z*.57)*1.1)
	var crossing:=absf(d-4)<=.7 and x<=9
	if stream<=1.25:
		if d<=1.2:return Sim.SHALLOW
		return 6 if crossing else 0
	if crossing or (x<.6 and d<=4) or (absf(x-9)<.6 and d<=4):return 3
	if d<=.55 and x<=13:return 5 if stream<=2.2 else 3
	if x<=14 and (d<3 or (x>=9 and x<=11 and d==3)):return 1
	if stream<1.9:return 5
	var h:=clampi(floori((x+d-17)*.35),0,3)*20
	var grove:=sin(x*.7)+cos(z*.83)>-.25
	if r<(.34 if grove else .075):return h+8
	if r<.39 and not grove:return h+7
	return h+1

static func _harbor(x:float,z:float,r:float) -> int:
	# Both quays have a long pier, a short pier and a street of gabled
	# houses. The northern market island has its own bridge to the depot.
	var port:=x>=8 and x<=14 and z>=-9 and z<=10
	var market:=x<=3 and z>=-10 and z<=-6
	var depot:=x+absf(z)<=4.5
	if port or market or depot:
		if r<1.0:
			if x==12 and z in [-7.0,-4.0,4.0,7.0]:return 11
			if x==2 and z==-9:return 11
			if x==8 and z in [-6.0,4.0,8.0]:return 12
		if ((absf(x-9)<=.5 and z>=-8 and z<=8)
			or ((absf(z)<=.6 or absf(z+7)<=.6) and x<=13)
			or (x<=.5 and z>=-9 and z<=0)):
			return 3
		if x>13 or z>9:return 2
		return 7 if r<.18 and z>3 else 1
	if (absf(z)<=1 and x<8) or (absf(z+7)<=.6 and x<8) or (x<=.6 and z>=-6 and z<=-4):
		return 6
	if ((absf(z-6)<=.7 and x>=4) or (absf(z-9)<=.7 and x>=6)) and x<8:
		return 12 if r<1.0 and x in [4.0,6.0] and x+z in [10.0,15.0] else 3
	var shoal:=Vector2(x-2,z-12).length()
	if shoal<2.25:return 2 if shoal>=1.5 else (7 if r<.4 else 1)
	return 0

static func _canyon(x:float,z:float,r:float) -> int:
	var d:=absf(z)
	var bank:=6.6+.5*sin(z*.92)
	var island:=x+d*.24<=2.8 and d<7
	if x<bank and not island:
		return 6 if absf(d-4)<=1.0 else 0
	var h:=clampi(floori((x-5)/3),0,3)
	if d>5:
		var mesa:=Vector2(x-11,d-11).length()
		h=clampi(h+maxi(0,floori(5.0-mesa)),0,5)
	if island:h=0
	if ((x>=9 and x<=13 and d<=.5) or (absf(x-9)<=.6 and d<=4)
		or (absf(d-4)<=.5 and x<=9) or (x<=.5 and d<=4)):
		return 20*h+3
	if not island and r<.14 and d>5:return h*20+9
	if not island and x<=10 and (d<=5 or absf(x-9+sin(z))<.9):return h*20+Sim.GRAVEL
	return h*20+(5 if h in [1,3,5] else 2)

static func _city(x:float,z:float,r:float) -> int:
	var d:=absf(z)
	var radius:=maxf(x,d)
	if radius>=5 and radius<=6:
		return 6 if x<=1 else 0
	if radius==4:
		if x<2:return 3
		if x==2 and r<1.0:return 13
		return 10
	if r<1.0:
		if x in [3.0,7.0] and d in [3.0,7.0]:return 12
		if x==1 and d==9:return 12
		if x in [3.0,6.0,10.0,13.0] and d==11:return 11
		if x==12 and d in [4.0,7.0]:return 11
	if ((x>=9 and x<=13 and d<=.5) or (absf(x-9)<=.5 and d<=12)
		or (absf(d-8)<=.5 and x<=14) or (x<.6 and d<=12) or (d<=.6 and x<=2)):
		return 3
	if d>=13 or x>=14:return 8 if r<.2 else 1
	return 7 if r<.12 and d>=3 else 1

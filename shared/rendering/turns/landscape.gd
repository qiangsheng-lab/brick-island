extends RefCounted
## A diorama of the three sampled routes. Surfaces, parapets and scenery
## share vertex colours and a single mesh; no physics bodies or textures.
const B=preload("res://shared/rendering/bricks.gd")
const Land=preload("res://core/turns/field.gd").Land
const WIDTH:=30.0
const HEIGHT:=18.0
const PITCH:=.62
const STEP:=9.82
const PALETTES=[
	["8fd669","69af41","e6cb8a","bd8e52"],
	["9dce66","739b4d","dbc398","93775e"],
	["88cf83","49a672","f3bd78","9c5a3e"],
	["68c885","389963","eac887","97724a"],
	["ffce79","e8a149","ffe7a0","ba723f"],
	["e1f6ff","89cdec","b6e6fb","6799bd"]]
const PINE=["08714c","119761","49bf6d"]
const BARK=Color("80573a")
const WHITE=Color("f3ffff")
const GOLD=Color("ffb120")

static func _pine(b:B,p:Vector3,h:float,snow:bool):
	b._drum(p+Vector3.UP*h*.21,.14*h,.44*h,BARK,Vector3.UP,6)
	for j in 3:
		var y:=p+Vector3.UP*h*(.52+j*.3)
		var r:=h*(.69-j*.115)
		b._drum(y,r,h*.61,Color(PINE[j]),Vector3.UP,7,.08)
		if snow:b._drum(y+Vector3.UP*h*.10,r*.77,h*.52,WHITE,Vector3.UP,7,.06)

static func _castle(b:B,p:Vector3,c:Color):
	b._slab(p+Vector3.UP*.61,Vector3(1.18,1.56,1.26),Color("c8c5bc"),.14)
	b._slab(p+Vector3.UP*1.24,Vector3(1.42,.25,1.52),Color("fff5d0"),.12)
	b._slab(p+Vector3.UP*1.44,Vector3(1.24,.24,1.34),c,.07)
	b._box(p+Vector3(0,.58,.63),Vector3(.24,.52,.07),B.INK)
	for i in [-1,1]:
		for j in [-1,1]:
			b._slab(p+Vector3(.44*i,1.7,.5*j),Vector3(.41,.44,.42),Color("fff5d0"))
	b._drum(p+Vector3.UP*2.4,.045,1.72,BARK)
	b._drum(p+Vector3.UP*3.3,.115,.17,GOLD)
	var toward:=signf(-p.x)
	b._box(p+Vector3(.55*toward,2.87,0),Vector3(1.08,.60,.07),c)
	b._box(p+Vector3(.47*toward,2.87,.05),Vector3(.27,.27,.03),WHITE,Basis(Vector3.BACK,PI/4))

static func _leaf(b:B,p:Vector3,grass:Color,salt:int):
	for j in 3:
		var a:=(j-1)*.54
		b._box(p+Vector3(a*.2,.115,0),Vector3(.12,.37,.12),grass,Basis(Vector3.BACK,-a))
	if salt%4==0:
		b._box(p+Vector3.UP*.34,Vector3(.19,.2,.19),GOLD if salt%8==0 else WHITE)

static func _hill(b:B,p:Vector3,r:float,snow:bool):
	var base:=Color("78a4bd" if snow else "868692")
	b._drum(p+Vector3.UP*.29*r,r,r*.8,base,Vector3.UP,7,r*.74)
	b._drum(p+Vector3.UP*.9*r,r*.74,r*.6,base.lightened(.16),Vector3.UP,7,r*.47)
	b._drum(p+Vector3.UP*1.27*r,r*.47,r*.19,WHITE if snow else Color("a4d270"),Vector3.UP,7,r*.45)

static func _landmark(b:B,p:Vector3,land:int,j:int):
	match land:
		Land.HILL:_hill(b,p,.62+.15*(j%4),false)
		Land.ICE:
			if j%2:_hill(b,p,.65+.18*(j%3),true)
			else:_pine(b,p,.86+.24*(j%3),true)
		Land.SAND:
			if j%2:
				b._slab(p+Vector3.UP*.37,Vector3(.7,1.1,.73),Color("d98244"),.14)
				b._slab(p+Vector3.UP*.98,Vector3(.69,.17,.72),Color("ffdf8d"),.09)
			else:
				b._slab(p+Vector3.UP*.48,Vector3(.31,1.11,.28),Color("47a76c"),.12)
				b._box(p+Vector3(.18,.39,0),Vector3(.52,.21,.21),Color("349359"))
				b._box(p+Vector3(.4,.61,0),Vector3(.19,.48,.19),Color("349359"))
		_:
			if land==Land.WOOD or j%2==0:_pine(b,p,.75+(j%4)*.21,false)
			else:_hill(b,p,.41,false)

static func _road(b:B,z:float,land:int,lane:int,seed_:int):
	var c:Array=PALETTES[land]
	var top:=Color(c[0])
	var leaves:=Color(c[1])
	var stripe:=Color(c[2])
	var base:=Color(c[3])
	for s:int in [-1,1]:
		var edge:=Vector3(s*8.9,0,z)
		# Each side is an island. The route is the only part that spans
		# the channel, leaving clear water beneath bridges and flags.
		b._slab(edge+Vector3.DOWN*.85,Vector3(12.83,1.17,6.93),base,.74)
		b._slab(edge+Vector3.DOWN*.36,Vector3(13.07,.45,7.04),leaves,.78)
		b._slab(edge+Vector3.DOWN*.175,Vector3(13.03,.28,6.99),top,.79)
		b._slab(edge+Vector3.DOWN*.052,Vector3(12.87,.10,3.31),stripe,.3)
		for j in 11:
			var px:=s*(3.25+j*1.08)
			var point:=Vector3(px,-.01,z+2.9)
			if j%3==1 or land==Land.ICE:
				b._socket(point,top.lightened(.06),.21,.08)
			elif land!=Land.SAND:
				_leaf(b,point,leaves.darkened(.12),j+seed_+lane)
			else:b._slab(point+Vector3.UP*.04,Vector3(.54,.19,.26),leaves,.11)
			if (j+lane+seed_)%3==2 or land==Land.WOOD:
				_landmark(b,Vector3(px,0,z-2.87),land,seed_+j)
			for side in [-1,1]:
				b._slab(Vector3(px,-.022,z+1.64*side),Vector3(1.04,.15,.21),stripe.lightened(.19),.06)
		for j in 9:
			var x:=s*(3.36+j*1.29)
			b._box(Vector3(x,.005,z+.17*sin(j)),Vector3(.66,.023,.086),stripe.lightened(.25))
		var color:=Color("1675fb" if s==-1 else "f55146")
		_castle(b,Vector3(s*14.04,.0,z-.72),color)
		for i in 3:
			b._slab(Vector3(s*(13.36+i*.5),.08,z+1.95),Vector3(.39,.22,.26),color)
	if land==Land.WATER:
		for j in 9:
			b._slab(Vector3((j-4)*.626,-.1,z),Vector3(.584,.235,3.65),stripe if j%2 else stripe.darkened(.09),.09)
		for s:int in [-1,1]:
			b._box(Vector3(0,.15,z+1.75*s),Vector3(5.78,.25,.22),base)
			for v in [-1,1]:
				b._slab(Vector3(v*2.71,-.39,z+1.77*s),Vector3(.47,1.94,.46),base,.1)
				b._drum(Vector3(v*2.71,.62,z+1.77*s),.28,.13,GOLD)
	else:
		b._slab(Vector3(0,-.56,z),Vector3(6,1.04,5.15),leaves,.7)
		b._slab(Vector3(0,-.25,z),Vector3(6.2,.38,5.18),top,.64)
		b._slab(Vector3(0,-.15,z),Vector3(5.45,.30,3.25),stripe,.18)
		for j in 6:
			b._socket(Vector3((j-2.5)*.87,-.06,z+2.14),top,.22,.12)

static func build(field:Dictionary)->ArrayMesh:
	var b:=B.new()
	var night:bool=field.weather in [1,2]
	var water:=Color("278fb0" if night else "31bddd")
	b._box(Vector3(0,-1.64,0),Vector3(40,.17,43),water)
	var rand:=RandomNumberGenerator.new()
	rand.seed=156+field.index
	for i in 285:
		var x:=rand.randf_range(-15.1,15.1)
		var z:=rand.randf_range(-17.7,15.8)
		b._box(Vector3(x,-1.53,z),Vector3(rand.randf_range(.13,1.24),.028,.068),water.lightened(rand.randf_range(.08,.52)))
	for lane in 3:
		_road(b,STEP*(lane-1),field.land[lane],lane,int(field.index)+lane)
	return b._finish()

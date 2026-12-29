extends RefCounted
## Hand-shaped landscapes for the history challenges. Terrain and decoration
## are deterministic so a new attempt starts on exactly the same field.
const Modes = preload("res://core/simulation/game_modes.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Large=preload("res://core/maps/campaign_landscapes.gd")
const Expedition=preload("res://core/maps/campaign_expeditions.gd")
const NAMES=["井陉之战","官渡之战","赤壁之战","定军山之战","街亭之战","淝水之战"]
const MODES=[
	Modes.Id.CAPTURE, Modes.Id.CRYSTAL, Modes.Id.DEFENSE,
	Modes.Id.CAPTURE, Modes.Id.CRYSTAL, Modes.Id.DEFENSE
]
const WEATHER=[0,0,1,0,0,5]
const N:=Sim.QUICK_FIELD

static func deployment(n:int)->Rect2i:
	if n==Sim.EXPEDITION_FIELD:return Rect2i(17,48,16,33)
	return Rect2i(5,12,4,9) if n==N else Rect2i(9,24,8,17)

static func create(index:int,n:int=Sim.DEFAULT_FIELD)->Dictionary:
	assert(index>=0 and index<NAMES.size())
	assert(n in Sim.FIELD_SIZES)
	var board:=Sim.create_map(n,true)
	board.battlefield=index
	board.name=NAMES[index]
	board.mode=MODES[index]
	board.weather=WEATHER[index]
	board.units=[]
	if n!=N:
		if n==Sim.EXPEDITION_FIELD:Expedition.build(board,index)
		else:Large.build(board,index)
		_reserve_scenery(board)
		return board
	board.marks=[16*N+3,16*N+28,16*N+16]
	# Make the turn at the edge of the blue deployment zone. A
	# unit choosing the opposite lane can turn before reaching the goal.
	var turn:=7 if board.mode==Modes.Id.DEFENSE else 8
	var rng:=RandomNumberGenerator.new()
	rng.seed=199+index
	for z in N:
		for x in N:
			var r:=rng.randf()
			var tile:=1
			match index:
				0:tile=_pass(x,z,r)
				1:tile=_fields(x,z,r)
				2:tile=_river(x,z,r)
				3:tile=_summit(x,z,r)
				4:tile=_spring(x,z,r)
				5:tile=_marsh(x,z,r)
			# Leave a flat, unobstructed space by the castles, including
			# the wide tracked vehicle's footprint. All three lanes depart here.
			if z>=12 and z<=20 and ((x>=2 and x<=8) or (x>=23 and x<=29)):
				tile=2 if index==4 else 1
				if z==16 or x in [turn,24] or (z in [12,20] and x>=turn and x<=24):
					tile=3
			board.tiles[z*N+x]=tile
	_scenery(board,index)
	_reserve_scenery(board)
	return board

# Jingxing. A river bends behind the blue camp. The central gorge cuts
# between rocky spurs, and two hill tracks cross above it.
static func _pass(x:int,z:int,r:float)->int:
	var d:=absi(z-16)
	var bank:=1.6+maxf(0.0,d-5)*.41+sin(z*.64)*.8
	if x<bank:return 0
	if x<bank+1.0:return 2
	var side:=mini(x,32-x)
	if d<=5:
		var h:=clampi(side-9,0,2) if d>=3 else 0
		if x>=15 and x<=17:h=clampi(d-2,0,2)
		if d==0:return Sim.GRAVEL if side in [11,12] else 3
		if d==4:return h*20+3
		if d==2 and side>=9 and side<=13:return 20+(9 if side in [9,12] else 10)
		return h*20+(Sim.GRAVEL if d<=1 else 1)
	var hill:=minf(Vector2(x-14,z-6).length(),Vector2(x-21,z-27).length())
	var level:=clampi(floori(minf(6.9-hill*.67,(d-4)*.86)),0,5)
	if level>=4:return level*20+(9 if r<.21 else Sim.GRAVEL)
	if r<.18 and side>6:return level*20+8
	return level*20+(5 if level==2 else 1)

# Guandu. Irrigation ditches divide golden strips of farmland from
# ploughed earth. The short supply road uses fords; the side roads have bridges.
static func _fields(x:int,z:int,r:float)->int:
	var d:=absi(z-16)
	if x in [11,21]:
		if d==4:return 6
		if d<=1:return Sim.SHALLOW
		return 0
	if d==4 or d==0 or (x==16 and d>=5 and d<=8):return 3
	if d<=6:
		if d==2 and x in [13,14,18,19]:return 10
		if d==1 and (x<11 or x>21):return 5
		if d==5 and x in [13,19]:return 7
		return 1
	if z in [4,27]:return 6 if x in [5,16,26] else 0
	if x in [5,16,26]:return 3
	if x in [0,1,30,31] or z in [0,31]:return 8 if r<.34 else 1
	if d==7:return 7 if r<.35 else 1
	if x in [4,10,15,20,25,29]:return 1
	return 5 if (x+floori(z/5.0))%3==0 else 2

# Chibi. Three strings of pontoons link the two banks to fortified islets.
# The upper and lower pontoons do not join in the middle of the river.
static func _river(x:int,z:int,r:float)->int:
	var d:=absi(z-16)
	var delta:=absi(x-16)
	if d<=5 and x>=8 and x<=23:
		var island:=(delta<=1 and d<=1) or (delta<=2 and d>=3)
		if d in [0,4]:return 3 if island else 6
		if island:return 1
		return 0
	var bank:=mini(x,31-x)+maxf(0.0,d-5)*.4+sin(z*.51+x*.32)*1.2
	if bank>7:return 0
	if bank>5.7:return 2
	if d>7 and bank<3.5:
		var ledge:=clampi(floori((3.5-bank)*.9),0,3)*20
		return ledge+(8 if r<.22 else 5)
	return 8 if r<.15 and d>6 else 1

# Dingjun. The objective sits on a three-step mesa. To the north the
# road hugs a steeper crest; the gentler southern trail circles a lake.
static func _summit(x:int,z:int,r:float)->int:
	var side:=mini(x,32-x)
	var d:=absi(z-16)
	var h:=clampi((side-8)>>1,0,3)
	if d<=5:
		if z<=13 and side>=13:h+=1
		elif z>=19 and side>=10:h-=1
		if d==0:return h*20+(Sim.GRAVEL if side in [10,11] else 3)
		if d==4:return h*20+3
		if d==2 and side in [11,13]:return h*20+9
		if d==2 and side==12:return h*20+10
		return h*20+(Sim.GRAVEL if h==3 else 1)
	var lake:=Vector2((x-13)*.65,z-27).length()
	if lake<3.3:return 0
	if lake<4.3:return 2
	var peak:=minf(Vector2(x-17,z-6).length(),Vector2(x-26,z-5).length())
	h=clampi(floori(6-peak*.62) if z<16 else 1,0,5)
	if h>=4:return h*20+(9 if r<.2 else 4)
	if r<.16:return h*20+8
	return h*20+(7 if r<.27 else 1)

# Jieting. A spring descends from the dry hillside into a shallow basin.
# Two small bridges on the northern causeway bypass the muddy shoreline.
static func _spring(x:int,z:int,r:float)->int:
	var dx:=absi(x-16)
	var dy:=z-16
	var pool:=Vector2((x-16)*.8,z-19).length()
	if dx<=1 and absi(dy)<=1:return 1 if dy!=0 else 3
	if dy==0 and dx<=8:return Sim.SHALLOW if dx in [4,5] else 3
	if dy==4 and dx<=8:return 6 if pool<4.8 else 3
	if x==16 and dy>=2 and dy<4:return 6
	if dy==-4 and dx<=8:return 6 if dx in [4,5] else 3
	if x==16 and dy in [-3,-2]:return 3
	if (dx in [4,5] and dy>=-6 and dy<=2) or pool<4.8:return 0
	if pool<6:return 7 if r<.18 else 1
	if dy>=-5 and dy<=-1 and dx<=7:return 5 if dy==-1 else 2
	var hill:=minf(Vector2((x-15)*.56,z-4).length(),Vector2(x-26,z-25).length())
	var h:=clampi(floori(5.8-hill*.8),0,5)
	if h>=3 and r<.22:return h*20+9
	if h==1 or h==4:return h*20+5
	return h*20+2

# Fei River. Two channels meander around a central island. The western
# bridge detours upstream; the eastern bridge detours downstream.
static func _marsh(x:int,z:int,r:float)->int:
	var d:=absi(z-16)
	var bend:=sin((z-16)*.54)*2.1
	var bank:=absf(x-16-bend)
	if z==16 and x>=8 and x<=23:
		return Sim.SHALLOW if absi(x-16) in [3,4] else 3
	if d<=6 and x>=9 and x<=23:
		# Opposite bends keep the two cloud routes separate until camp.
		var u:=x if z<16 else 32-x
		if d==6 and u<=14:return 6 if u>=10 and u<=13 else 3
		if d==5 and u in [9,14]:return 3
		if d==4:
			if u>=10 and u<=13:return 0
			if u in [18,19]:return Sim.SHALLOW
			return 3
		if d==2 and u>=10 and u<=21:return 0
		if u>=10 and u<=13:return 0
		if u>=18 and u<=20:return 0
		return 5 if r<.26 and absi(x-16)>1 else 1
	if bank<5.1:return 0
	if bank<6.6:return Sim.SHALLOW
	if bank<7.5:return 5
	var grove:=cos(x*.6)+sin(z*.7)>0
	if d>5 and grove and r<.34:return 8
	return 7 if r<.16 else 1

# The renderer and the movement grid share these exact footprints. A ship
# floats on water; permanent structures occupy one or four solid land cells.
static func _scenery(board:Dictionary,index:int):
	var plans:=[
		[["tower",10,9,0],["tower",20,21,1],["tent",6,22,0],["tent",26,8,1],["banner",9,11,0],["banner",22,21,1]],
		[["tower",7,9,0],["tower",23,21,1],["granary",13,8,0],["granary",18,8,1],["granary",13,23,0],["granary",18,23,1],["banner",10,13,0],["banner",22,19,1]],
		[["tower",5,9,0],["tower",25,21,1],["tent",3,22,0],["tent",26,8,1],["banner",14,11,0],["banner",18,21,1],["junk",11,5,0],["junk",18,8,1],["junk",22,3,1],["junk",10,25,0],["junk",16,28,0],["junk",21,24,1]],
		[["tower",10,9,0],["tower",20,9,1],["tent",5,22,0],["tent",24,23,1],["banner",12,14,0],["banner",20,14,1],["banner",14,18,0],["banner",18,18,1]],
		[["tower",7,9,0],["tower",23,9,1],["tent",6,22,0],["tent",26,25,1],["granary",2,10,0],["granary",28,10,1],["banner",9,13,0],["banner",23,21,1]],
		[["tower",6,9,0],["tower",24,21,1],["tent",3,22,0],["tent",26,8,1],["banner",9,19,0],["banner",22,13,1],["junk",14,5,0],["junk",17,25,1]]
	]
	board.scenery=plans[index]

static func _reserve_scenery(board:Dictionary):
	var n:=int(board.n)
	for item in board.scenery:
		var x:int=item[1]
		var z:int=item[2]
		if item[0]=="junk":
			for j in range(-1,2):
				for i in range(-1,2):board.tiles[(z+j)*n+x+i]=0
		else:
			var level:int=int(board.tiles[z*n+x]/20.0)
			var span:=1 if item[0]=="banner" else 2
			for j in span:
				for i in span:board.tiles[(z+j)*n+x+i]=level*20+Sim.BUILDING

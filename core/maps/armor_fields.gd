extends RefCounted
## Mirror terrain, including the small details, across x=15.5. Each formation
## occupies a three-cell-wide strip on each side of its capture marker.
const Modes = preload("res://core/simulation/game_modes.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const NAMES=["松涛浅滩","赤沙油田","极光冰港"]
const LANES=[8,16,24]
const N=32
const MID=15.5

static func create(index:int)->Dictionary:
	assert(index>=0 and index<NAMES.size())
	var board:=Sim.create_map(N,true)
	board.name=NAMES[index]
	board.armor=true
	board.armor_index=index
	board.mode=Modes.Id.FREE
	board.weather=[0,1,4][index]
	board.units=[]
	board.marks=[16*N+1,16*N+30,16*N+16]
	for z in N:
		for x in N/2:
			var tile:=3
			match index:
				0:tile=_ford(x,z)
				1:tile=_oilfield(x,z)
				2:tile=_harbor(x,z)
			# Flat command pads, three objective pads, and two launch
			# strips on each bank. No structures on the vehicle paths.
			if x<2 and absi(z-16)<=2:tile=3
			if (x>=14 or (x>=2 and x<=7)) and z in LANES:tile=3
			if x in [4,5,6,7] and z in [12,20]:tile=3
			board.tiles[z*N+x]=tile
			board.tiles[z*N+N-1-x]=tile
	return board

# Twin streams meet a broad stone causeway in the middle lane. On the
# flanks, shallow gravel bars are the only way through the river.
static func _ford(x:int,z:int)->int:
	if z>=13 and z<=19 and x>=7:return Sim.GRAVEL if x==13 and z==16 else 3
	var bank:=absf(x-(9.7+sin(z*.54)*.86))
	if bank<1.64:
		if z<=4 or z>=28 or z%4==0:return 0
		return Sim.SHALLOW
	if bank<2.42:return 2
	if z<=4 or z>=28:
		var depth:=4-z if z<=4 else z-28
		var ridge:=clampi(depth+1-absi(x-5)/3,0,4 if z<=4 else 2)
		if x>=13:ridge=mini(2,depth)
		if ridge>=3 and x in [3,7] and z==0:return 20*ridge+9
		if (3*x+5*z)%7 in [0,2] and (z<=4 or z==31):return 20*ridge+8
		return 20*ridge+1
	if z in [12,20]:
		if x in [2,14]:return 8
		if x==0:return 9
		return 1
	if x<2:return 1
	if z%4==2:return 5 if x in [6,7,12] else 3
	return 1 if (x+z*2)%7 else 5

# Red-brown sandstone ledges shelter a pair of oil wells and striped
# storage tanks. Black gravel marks the main haul road and its turnouts.
static func _oilfield(x:int,z:int)->int:
	if z<=4 or z>=28:
		if x in [5,6,7,8] and z<=3:return 3
		if x in [11,12,13,14] and z>=29:return 3
		var h:=clampi((5-z if z<=4 else z-27)-absi(x-2)/5,0,4 if z<=4 else 2)
		if x>=12 and z<=3:h+=1
		if z in [4,28] and x%3==0:return 2
		return h*20+(5 if h%2==1 else 2)
	if z in [12,20]:
		if x in [1,2,3,12,13]:return 25
		if x in [4,11,14]:return 5
		return 2
	if x<2:return 2
	if absi(z-16)<4:
		if absi(z-16)==2:return 3
		if x in [5,6,12,13] or absi(z-16)==3:return 5
		return Sim.GRAVEL
	var rut:=sin(x*.65+z*.35)
	if z%4==2:return Sim.GRAVEL if rut>0 else 5
	if (x in [7,8,9] and rut<-.1) or (x>=14 and z%4==0):return 5
	return 2

# A reinforced central quay and two ice shelves, with open leads left
# between the lanes. Reserve solid concrete for the cranes and containers.
static func _harbor(x:int,z:int)->int:
	if z<=4 or z>=28:
		if x<=3:
			var h:=clampi((5-z if z<=4 else z-27)-x/2,0,4 if z<=4 else 2)
			return 20*h+(9 if x==1 and z in [1,30] else 4)
		if x<=8 and z<=3:return 3
		if x<=9 and z>=29:return 3
		if z in [4,28] or (x+z)%5==0:return Sim.ICE
		return 0
	if z in [12,20] and x>=8:return 0
	if x<2:return 4
	if z>=13 and z<=19:
		if absi(z-16)==3:return Sim.GRAVEL
		return 3 if z%4==2 or x in [8,9,13,14] else 4
	var shore:=9+roundi(sin(z*.92))
	if x>=shore:return Sim.ICE
	return 3 if z%4==2 else 4

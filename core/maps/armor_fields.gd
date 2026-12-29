extends RefCounted
## Mirror terrain, including the small details, across the centre. Each formation
## occupies a three-cell-wide strip on each side of its capture marker.
const Modes = preload("res://core/simulation/game_modes.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Expedition=preload("res://core/maps/armor_expeditions.gd")
const NAMES=["松涛浅滩","赤沙油田","极光冰港"]
const LANES = [8,16,24]
const LARGE_LANES = [19,32,45]

static func lanes(n: int) -> Array:
	if n==Sim.EXPEDITION_FIELD:return Expedition.LANES
	return LANES if n == Sim.QUICK_FIELD else LARGE_LANES

static func tracks(n: int) -> Array:
	var rows := []
	var gap := 2 if n == Sim.QUICK_FIELD else 3
	for z in lanes(n):
		rows.append(z-gap)
		rows.append(z+gap)
	return rows

static func dividers(n: int) -> Array:
	if n==Sim.EXPEDITION_FIELD:return [48,80]
	return [12,20] if n == Sim.QUICK_FIELD else [25,39]

static func launch(n: int, rear: bool) -> int:
	if n == Sim.EXPEDITION_FIELD: return 11 if rear else Expedition.REAR
	if n == Sim.QUICK_FIELD: return 3 if rear else 6
	return 6 if rear else 10

static func create(index: int, n: int = Sim.DEFAULT_FIELD) -> Dictionary:
	assert(index>=0 and index<NAMES.size())
	assert(n in Sim.FIELD_SIZES)
	var board:=Sim.create_map(n,true)
	board.name=NAMES[index]
	board.armor=true
	board.armor_index=index
	board.mode=Modes.Id.FREE
	board.weather=[0,1,4][index]
	board.units=[]
	var mid := (n/2)*n
	var base := 1 if n == Sim.QUICK_FIELD else (7 if n == Sim.EXPEDITION_FIELD else 3)
	board.marks=[mid+base,mid+n-1-base,mid+n/2]
	var pads := lanes(n)
	var barriers := dividers(n)
	for z in n:
		for x in n/2:
			var tile:=3
			if n == Sim.EXPEDITION_FIELD:
				tile=Expedition.tile(index,x,z)
			elif n == Sim.QUICK_FIELD:
				match index:
					0:tile=_ford(x,z)
					1:tile=_oilfield(x,z)
					2:tile=_harbor(x,z)
				if x<2 and absi(z-16)<=2:tile=3
				if (x>=14 or (x>=2 and x<=7)) and z in pads:tile=3
				if x in [4,5,6,7] and z in barriers:tile=3
			else:
				tile=_landscape(index,x,z)
				if x in [1,2,3,4] and absi(z-32)<=2:tile=3
				if (x>=30 or (x>=5 and x<=12)) and z in pads:tile=3
				if x in [7,8,9,10,11] and z in barriers:tile=3
			board.tiles[z*n+x]=tile
			board.tiles[z*n+n-1-x]=tile
	return board

# The long courses have six three-cell-wide tracks. Banks, escarpments
# and port buildings only occupy the gaps between them and the rear areas.
static func _landscape(index:int,x:int,z:int)->int:
	var d:=absi(z-32)
	var crossing:=absi(d-10)<=1 or absi(d-16)<=1
	var center:=d<=4
	var seed_value:=(x*19+z*13+x*z*7)%43
	match index:
		0:
			var brook:=absf(x-19.3-sin(z*.36)*1.5)
			if center and x>=12:
				return Sim.GRAVEL if x in [14,24] and d>0 else 3
			if brook<2.4:
				return Sim.SHALLOW if crossing else 0
			if brook<3.3:return 2
			if d>=19:
				var hill:=clampi(floori((d-18)*.53-absf(x-9)*.24),0,5)
				if seed_value<7:return 20*hill+8
				if hill>=4:return 20*hill+(9 if seed_value<14 else 4)
				return hill*20+1
			if crossing or center:
				if x in [14,15,16,23,24]:return 5
				return 3 if d in [3,10,16] and x>=5 else 1
			if d in [6,13] and x in [13,14,25,26]:return 8
			return 7 if seed_value<3 else 1
		1:
			# Two stepped mesas above the oil road, with separate level
			# pads for the drill towers, pipes and striped storage tanks.
			if z>=5 and z<=10 and x>=9 and x<=16:return 3
			if z>=53 and z<=58 and x>=20 and x<=28:return 3
			if z in [25,39] and x>=19 and x<=24:return 3
			if d>=19:
				var peak:=minf(Vector2(x-4,z-7).length(),Vector2(x-27,z-57).length())
				var h:=clampi(floori(minf((d-18)*.7,7-peak*.48)),0,5)
				return h*20+(5 if h%2 else 2)
			if center:
				if d==3:return 3
				return Sim.GRAVEL if d<=1 else 5
			if crossing:
				if x in [5,6,7,9,10,11]:return 3
				if x in [13,14,18,19,24,25]:return Sim.GRAVEL
				return 5 if sin(x*.52+z*.32)<-.35 else 2
			if d in [6,13] and x in [15,16,23,24]:return 25
			return 2 if (x+z)%5 else 5
		2:
			# Ice roads separated by open water. Keep the loading platforms
			# level, even on the snowy slopes behind the port.
			if z>=5 and z<=10 and x>=8 and x<=20:return 3
			if z>=53 and z<=58 and x>=7 and x<=15:return 3
			if x<6 and d>=19:
				var h:=clampi((d-17-x)/2,0,5)
				return 20*h+(9 if h>=3 and seed_value<6 else 4)
			if center:return 3 if d<=1 or d==3 or x in [15,16,25,26] else 4
			if x<15:return 3 if crossing and d in [10,16] else 4
			if crossing:return Sim.ICE if x>16+roundi(sin(z*.4)*2) and x<29 else 4
			if d<=18 and x>=28:return 4
			if d>=19 and (seed_value<5 or d>=29):return Sim.ICE
			return 0
	return 1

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

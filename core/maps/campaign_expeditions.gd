extends RefCounted
## 128-cell campaign theatre. The inner roads still meet the original route
## orders at ±16. The outer crossings lead to the two distant objectives,
## supply depots and individual muster points in the new theatre.
const Sim=preload("res://core/simulation/world_sim.gd")
const N:=Sim.EXPEDITION_FIELD
const C:=N/2
const WING:=N/4
const GATE:=10
const JUNCTION:=20
const SEEDS:=[714,268,872,677,127,545]

static func build(board:Dictionary,index:int):
	board.marks=[C*N+GATE,C*N+N-GATE,C*N+C]
	var rng:=RandomNumberGenerator.new()
	rng.seed=SEEDS[index]
	var defense:bool=board.mode==Sim.Modes.Id.DEFENSE
	for z in N:
		var dy:=z-C
		var d:=absi(dy)
		for x in N:
			var dx:=absi(x-C)
			var side:=C-dx
			var r:=rng.randf()
			var tile:=1
			# Leave a full apron around the gates, deployment rectangle
			# and the point at which defence paths converge.
			var turn:=JUNCTION if defense else 32
			if d<=17 and side>=5 and side<=turn+1:
				tile=2 if index==4 else 1
				if d<=1 or absi(side-turn)<=1 or (d==16 and side>=15):tile=3
			else:
				match index:
					0:tile=_gorge(x,dy,r)
					1:tile=_farms(x,dy,r)
					2:tile=_strait(x,dy,r)
					3:tile=_ridge(x,dy,r)
					4:tile=_basin(x,dy,r)
					5:tile=_estuary(x,dy,r)
			if not defense and dx==0 and d in [5,6] and tile%20==3:tile=tile-3+Sim.GRAVEL
			board.tiles[z*N+x]=tile
	board.scenery=_outposts(board,index)

# Terraced cones and saddles change height by at most one level per edge.
static func _hill(x:float,y:float,height:float,grade:float)->int:
	return clampi(floori(height-Vector2(x,y).length()*grade),0,5)

# The upper and lower field roads split again at the watchtowers. Short
# transverse routes also let a convoy switch fronts after leaving camp.
static func _road(side:int,d:int)->bool:
	# Narrow the paint at each fork. An equal-cost diagonal approach
	# would send the original single-file planner past the last turn.
	if side>=31 and (d<=1 or d in [16,17] or (d==15 and side<58)):return true
	if absi(d-WING)<=1 and side>=16:return true
	if d<=WING and (absi(side-32)<=1 or side==C):return true
	return (d>=WING and d<=51 and side in [20,44]) or (d==51 and side>=20)

# Jingxing: a winding river behind the gate, two fortified mouths, a
# scree-filled gorge and twin ridge paths skirting the peaks.
static func _gorge(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var river:=2.4+maxf(0,d-19)*.29+sin(dy*.23)*1.25
	if x<river:return 0
	if x<river+1.7:return 2
	var peak:=maxi(_hill((x-49)*.72,dy+44,7,.38),_hill((x-84)*.75,dy-45,7,.37))
	var ridge:=clampi(mini((side-33)/2,(d-3)/2),0,3)
	var h:=maxi(peak,mini(ridge,maxi(0,(30-d)/2)))
	if d<=1 and dx in [10,11,12,13,14]:return Sim.GRAVEL
	if _road(side,d):return h*20+3
	if d in [6,7] and dx in [7,8,9,10,11,15,16,17,18,19,20,21]:
		return h*20+(9 if dx in [7,11,15,21] else 10)
	if h>=4:return h*20+(9 if r<.11 else (4 if h==5 else Sim.GRAVEL))
	if d<=3 and side>32:return Sim.GRAVEL
	if d>19 and r<.16 and cos(x*.27)+sin(dy*.29)>.1:return h*20+8
	return h*20+(7 if r<.06 else 1)

# Guandu: four granary districts with two sets of canals. The northern
# and southern bypasses cross dry bridges while the central ford floods.
static func _farms(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var canal:=dx in [18,19,20] or d in [42,43] or (side in [12,13] and d>=20)
	if canal:
		if d<=1:return Sim.SHALLOW
		if _road(side,d) or absi(d-32)<=1 or (side in [7,8] and d>32):return 6
		return 0
	if _road(side,d) or (d>=22 and side%12==8) or (d in [24,56] and side>=3):return 3
	if side<5 or d>59:return 8 if r<.13 else 1
	if d<=17:
		if d in [7,8] and dx in [8,9,10,14,15]:return 10
		return 5 if d in [2,3] else (7 if r<.04 else 1)
	if side%6==0 or d%8==5:return 1
	return 5 if (side/6+d/8)%3==0 else 2

# Chibi: staggered river islands. Five separate strings of pontoons
# permit a fleet to cross, regroup on shore or transfer between islets.
static func _strait(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var bank:=24.+sin(dy*.18)*3.2+sin(dy*.43)*1.8
	var shore:=side<=bank or side<=22
	var isle:=(dx<=4 and d<=3) or (dx<=8 and absi(d-16)<=4)
	isle=isle or (d>=26 and d<=38 and dx<=20-d/16) or (d>=49 and d<=53 and dx<=5)
	var road:=(side>=19 and (d<=1 or absi(d-16)<=1 or absi(d-WING)<=1))
	road=road or (side>=63 and d<=51) or (absi(side-20)<=1 and d<=51) or (d==51 and side>=20)
	if road:return 3 if shore or isle else 6
	if not shore and not isle:return 0
	if isle:return 2 if d in [26,38] else 1
	if side>=bank-1.4:return 2
	var h:=clampi(mini((d-19)/3,(16-side)/3),0,4)
	return h*20+(8 if d>=21 and r<.14 else (5 if r<.21 else 1))

# Dingjun: the central road climbs a mesa. A northern pass rises another
# level. A longer southern road skirts a lake below the plateau.
static func _ridge(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var lake:=Vector2((x-57)*.61,dy-42).length()
	if lake<6.8:return 0
	if lake<8.2:return 2
	var h:=clampi(mini((side-33)/3,(30-d)/2),0,4)
	if dy<=-6:h=maxi(h,_hill((x-68)*.55,dy+16,6,.4))
	if dy>6:h=mini(h,clampi(5-(dy-6)/3,2,4))
	h=maxi(h,maxi(_hill(x-37,dy+47,7,.33),_hill(x-88,dy+48,7,.35)))
	if d<=1 and dx in [13,14,15,21]:return h*20+Sim.GRAVEL
	if _road(side,d):return h*20+3
	if d in [8,9] and dx in [5,6,7,10,11,12,13,14]:return h*20+(9 if dx in [5,7,10,14] else 10)
	if h>=4:return h*20+(9 if r<.065 else (4 if dy<0 else Sim.GRAVEL))
	if d>20 and r<.13 and cos(x*.32-dy*.22)>-.3:return h*20+8
	return h*20+(7 if r<.14 else 1)

# Jieting: an upland spring feeds two streams and a reservoir below the
# main road. A dry northern trail and a southern viaduct bypass the mud.
static func _basin(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var pool:=Vector2((x-C)*.69,dy-15).length()
	var wet:=(dx>=15 and dx<=19 and dy>=-28 and dy<=15) or pool<12.1
	wet=wet or (dx<=19 and dy in [-28,-27,-26])
	if wet:
		if d<=1:return Sim.SHALLOW
		return 6 if _road(side,d) else 0
	if d<=2 and dx<=3:return 3
	var h:=maxi(_hill((x-56)*.58,dy+49,7,.36),_hill(x-100,dy-51,7,.35))
	if _road(side,d):return h*20+3
	if d<=3 and side>=33:return 5
	if pool<14.2 or (dx>=13 and dx<=21 and dy<=14 and dy>=-29):return 1 if r>.15 else 7
	if h>=3 and r<.09:return h*20+9
	return h*20+(5 if h in [1,4] or r<.04 else 2)

# Fei River: opposing meanders. Approaches break in opposite directions,
# crossing the western channel upstream and the eastern one downstream.
static func _estuary(x:int,dy:int,r:float)->int:
	var d:=absi(dy)
	var dx:=absi(x-C)
	var side:=C-dx
	var u:=x if dy<0 else N-x
	if d<=1:
		return Sim.SHALLOW if dx>=12 and dx<=18 else 3
	if side>=22 and d<=25:
		if d in [15,16,17] and (u<=30 or u>=53):return Sim.SHALLOW if u in [78,79,80,81] else 3
		if d>=15 and d<=23 and (absi(u-29)<=1 or absi(u-54)<=1):return 3
		if d in [21,22,23] and u>=29 and u<=54:return 6 if u>=33 and u<=50 else 3
		if d<=4 and dx<6:return 1
		if (d>=5 and d<=11 and dx<38) or (u>=33 and u<=50) or (u>=78 and u<=81):return 0
		return 5 if r<.19 else 1
	var bank:=absf(x-C-sin(dy*.145)*8.)
	var isle:=absi(d-WING)<=5 and dx<=19
	var crossing:=absi(d-WING)<=1 or d==51
	if crossing and side>=19:return 6 if bank<15 and not isle else 3
	if absi(side-20)<=1 and d<=51:return 3
	if side>=63 and d>=25 and d<=51:return 3 if isle else 6
	if bank<14 and not isle:return 0
	if bank<17 and not isle:return Sim.SHALLOW
	if r<.12 and d>18 and sin(x*.34)+cos(dy*.37)>.1:return 8
	return 5 if r<.22 else (7 if r<.31 else 1)

# The scenery generator checks each entire footprint before the shared
# reservation pass. A boat never excavates a shore, road or tower site.
static func _outposts(board:Dictionary,index:int)->Array:
	var result:=[]
	for team in 2:
		for flank in [-1,1]:
			var bank:int=C+flank*WING
			for at in [["tent",13,21],["tower",24,27],["banner",18,30],["tower",24,44],["tent",29,46]]:
				_place(board,result,at[0],at[1],C+flank*at[2],team)
			if index in [1,4]:
				for dx in [37,51]:
					_place(board,result,"granary",dx,bank+flank*4,team)
					_place(board,result,"granary",dx,bank-flank*5,team)
			if index in [0,3]:
				_place(board,result,"tower",43,C+flank*11,team)
				_place(board,result,"banner",57,C+flank*3,team)
			if index in [2,5]:
				for at in [[36,6],[45,12],[54,9],[53,45],[60,57]]:
					_place(board,result,"junk",at[0],C+flank*at[1],team)
	return result

static func _place(board:Dictionary,props:Array,kind:String,x:int,z:int,team:int):
	var ship:=kind=="junk"
	if team:x=N-x-(1 if kind not in ["banner","junk"] else 0)
	var span:=1 if kind=="banner" else 2
	for y in range(-1 if ship else 0,span):
		for i in range(-1 if ship else 0,span):
			var cell:int=board.tiles[(z+y)*N+x+i]
			if ship and cell!=0:return
			if not ship and cell%20 not in [1,2,4,5,7,8,Sim.GRAVEL]:return
	props.append([kind,x,z,team])

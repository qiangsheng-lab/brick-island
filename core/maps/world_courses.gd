extends RefCounted
## Editable, repeatable drives. Each course is a regular free world:
## the team drives to the crystal, unloads at its castle and sets out again.
const Modes = preload("res://core/simulation/game_modes.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const NAMES:Array=["林间连弯","雪岭爬坡","黄沙泥潭","海湾连桥"]
const TIPS:Array=["观察连弯中两侧履带的快慢","滑过冰湖，翻越五层雪岭","驶过碎石和沙地，涉水穿泥潭","黄昏连过三座木桥，听桥面声"]
const N:=32

static func create(index:int)->Dictionary:
	var board:=Sim.create_map(N,true)
	board.name=NAMES[index]
	board.mode=Modes.Id.FREE
	var rng:=RandomNumberGenerator.new()
	rng.seed=6741+index
	match index:
		0:_forest(board,rng)
		1:_ridge(board,rng)
		2:_oasis(board,rng)
		3:_bay(board,rng)
	return board

# Keep a flat apron around both castles and the crystal. The vehicle starts
# three squares east of the blue castle, clear of the towers and the gate.
static func _depots(board:Dictionary,blue:Vector2i,red:Vector2i,crystal:Vector2i):
	board.marks=[]
	for center in [blue,red,crystal]:
		var id:int=center.x+N*center.y
		board.marks.append(id)
		for dz in range(-2,3):
			for dx in range(-2,3):
				var near:=id+dz*N+dx
				if absi(dx)<=1 and absi(dz)<=1:board.tiles[near]=3
				elif board.tiles[near]==8:board.tiles[near]=4 if board.weather==4 else 1
	board.units=[[0,0,board.marks[0]+3]]

# The central strip is cheapest for A*. Give the wheels one clear verge
# on each side, and keep trees and other solid props off both verges.
static func _road(board:Dictionary,points:Array[Vector2i],verge:int):
	for i in range(1,points.size()):
		var p:=points[i-1]
		var end:=points[i]
		assert(p.x==end.x or p.y==end.y)
		var step:=(end-p).sign()
		for j in range(absi(end.x-p.x)+absi(end.y-p.y)+1):
			for dz in range(-1,2):
				for dx in range(-1,2):
					var id:=(p.y+dz)*N+p.x+dx
					if board.tiles[id]!=3:board.tiles[id]=verge
			board.tiles[p.y*N+p.x]=3
			p+=step

static func _forest(board:Dictionary,rng:RandomNumberGenerator):
	# Four alternating inlets rule out shortcuts through the woods.
	for z in N:
		for x in N:
			var shore:=minf(
				minf(Vector2(x-4,z-5).length()-4.4,Vector2(x-12,z-23).length()-4.7),
				minf(Vector2(x-20,z-7).length()-4.8,Vector2(x-28,z-26).length()-4.3))
			var v:=rng.randf()
			var tile:=8 if v<.16 else (7 if v<.26 else 1)
			if shore<1.0:tile=2
			if shore<0:tile=0
			if (x>=11 and x<=13 and z>=10) or (x>=19 and x<=21 and z<=22):tile=0
			board.tiles[z*N+x]=tile
	_road(board,[Vector2i(2,16),Vector2i(8,16),Vector2i(8,8),Vector2i(16,8),
		Vector2i(16,24),Vector2i(24,24),Vector2i(24,16),Vector2i(29,16)],2)
	_road(board,[Vector2i(29,7),Vector2i(29,16)],1)
	_depots(board,Vector2i(2,16),Vector2i(29,7),Vector2i(29,16))

static func _ridge(board:Dictionary,rng:RandomNumberGenerator):
	board.weather=4
	for z in N:
		for x in N:
			var height:=clampi(mini(x-10,24-x),0,5)
			var flank:=absi(z-16)
			var tile:=4
			if flank>=4:
				var peak:=minf(Vector2(x-10,z-6).length(),Vector2(x-22,z-25).length())
				height=maxi(height,clampi(6-floori(peak),0,5))
				var r:=rng.randf()
				if peak<1.6 or r<.045:tile=9
				elif height<3 and r<.18:tile=8
				if height==0 and flank>6 and x<2.0+sin(z*.5)*1.5:tile=Sim.ICE
			elif height==0:tile=3
			if Vector2(x-8,(z-16)*.35).length()<2.35 and height==0:tile=Sim.ICE
			board.tiles[z*N+x]=height*20+tile
	_road(board,[Vector2i(28,8),Vector2i(28,16)],4)
	for x in [4,26]:
		for z in [12,20]:
			for dz in range(-1,2):
				for dx in range(-1,2):board.tiles[(z+dz)*N+x+dx]=4
			board.tiles[z*N+x]=11
	# Paired lamps mark the edges of the snowy track at each change of grade.
	for x in [11,15,19,23]:
		for z in [14,18]:
			var id:int=z*N+x
			board.tiles[id]=board.tiles[id]-4+12
	# These peaks occupy the optional north/south battle waypoints. Even
	# a vehicle carrying a battle program must cross the frozen lake.
	for z in [12,20]:
		board.tiles[z*N+16]=5*20+9
	_depots(board,Vector2i(2,16),Vector2i(28,8),Vector2i(29,16))

static func _oasis(board:Dictionary,rng:RandomNumberGenerator):
	# The floodplain spans the board. A single ford leads from the dunes
	# to the mud flats, so the planner cannot take an easier dry route.
	for z in N:
		for x in N:
			var delta:=absi(z-16)
			var shift:=0 if delta<=4 else roundi(sin(z*.43)*1.8)
			var bank:=x-shift
			var tile:=2
			if bank>=14 and bank<=17:
				tile=Sim.SHALLOW if delta<=1 else 0
			elif bank>=18:
				tile=5 if bank<=24 else 1
				if delta>2 and rng.randf()<.11:tile=8
				elif tile==1 and delta>2 and rng.randf()<.18:tile=7
			elif delta>=4:
				var dune:=minf(Vector2(x-5,z-6).length(),Vector2(x-7,z-25).length())
				tile=2+20*clampi(4-floori(dune),0,4)
				var pool:=Vector2(x-12,z-5).length()
				if pool<2.9:tile=7 if (x+z)%3==0 else 1
				if pool<1.9:tile=Sim.SHALLOW
			board.tiles[z*N+x]=tile
	_road(board,[Vector2i(2,16),Vector2i(4,16)],2)
	for z in range(15,18):
		for x in range(5,9):board.tiles[z*N+x]=Sim.GRAVEL
	_road(board,[Vector2i(26,16),Vector2i(29,16),Vector2i(29,7)],1)
	for z in [13,19]:
		board.tiles[z*N+9]=14
		board.tiles[z*N+26]=12
	_depots(board,Vector2i(2,16),Vector2i(29,7),Vector2i(29,16))

static func _bay(board:Dictionary,rng:RandomNumberGenerator):
	board.weather=1
	var islands:=[Vector2(2,23),Vector2(16,23),Vector2(16,9),Vector2(29,7),Vector2(5,6),Vector2(27,25)]
	var radii:=[6.0,4.2,4.2,6.0,3.9,3.7]
	for z in N:
		for x in N:
			var shore:=INF
			for i in islands.size():
				shore=minf(shore,Vector2(x,z).distance_to(islands[i])-radii[i])
			var tile:=0
			if shore<0:tile=2
			if shore< -1.2:tile=7 if rng.randf()<.18 else 1
			board.tiles[z*N+x]=tile
	_road(board,[Vector2i(2,23),Vector2i(16,23),Vector2i(16,9),Vector2i(28,9),Vector2i(28,3)],2)
	for offset in range(-1,2):
		for x in range(8,13):board.tiles[(23+offset)*N+x]=6
		for z in range(13,20):board.tiles[z*N+16+offset]=6
		for x in range(20,24):board.tiles[(9+offset)*N+x]=6
	for p in [Vector2i(3,20),Vector2i(5,26),Vector2i(14,25),Vector2i(18,21),
			Vector2i(14,7),Vector2i(18,7),Vector2i(25,6),Vector2i(5,6),Vector2i(27,25)]:
		board.tiles[p.y*N+p.x]=11
	for p in [Vector2i(6,21),Vector2i(14,21),Vector2i(18,11),Vector2i(25,11)]:
		board.tiles[p.y*N+p.x]=12
	_depots(board,Vector2i(2,23),Vector2i(28,3),Vector2i(28,9))

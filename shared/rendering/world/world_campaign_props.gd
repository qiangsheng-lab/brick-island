extends Node3D
## Built with WorldStage's terrain meshes. All the small buildings and boats
## share a single set of batches, independent of the number of camps.
const Sim=preload("res://core/simulation/world_sim.gd")
const ROOF=["205ba6","ae3531"]
const TIMBER="79402d"
const GOLD="ffcb54"
const LINEN="fff0c3"

func setup(board:Dictionary):
	var stage=get_parent()
	stage.clear(self)
	if not board.has("battlefield"):return
	for prop in board.get("scenery",[]):
		var x:=int(prop[1])
		var z:=int(prop[2])
		var team:=int(prop[3])
		var p:Vector3=stage.cell(z*int(board.n)+x)
		# Ships sit on deep water. The other props use reserved, impassable
		# cells, with a 2×2 footprint except for the single-tile standards.
		match str(prop[0]):
			"junk":_ship(stage,p,team)
			"banner":_banner(stage,p,team)
			"tower":_tower(stage,p+Vector3(.5,0,.5),team)
			"tent":_tent(stage,p+Vector3(.5,0,.5),team)
			"granary":_granary(stage,p+Vector3(.5,0,.5),team)
	stage.finish(self)

# Gate houses replace the ordinary blue/red castle at the same coordinates.
# The caller flushes them along with the other landmarks.
static func castle(stage,p:Vector3,team:int):
	var ink:String=Sim.HUES[team]
	stage.piece(p+Vector3.UP*.54,Vector3(2.68,1.08,1.92),"a5b3c7")
	stage.piece(p+Vector3.UP*.13,Vector3(2.8,.26,2.04),"7488a4")
	stage.piece(p+Vector3.UP*1.09,Vector3(2.84,.23,2.04),ink)
	stage.piece(p+Vector3.UP*1.52,Vector3(2.05,.66,1.35),LINEN)
	for sign_ in [-1,1]:
		stage.piece(p+Vector3(0,.47,.99*sign_),Vector3(.92,.96,.13),"3b3041")
		stage.piece(p+Vector3(0,.96,sign_),Vector3(1.17,.13,.18),GOLD)
		stage.piece(p+Vector3(0,1.56,.7*sign_),Vector3(1.68,.4,.06),ROOF[team])
		for x in [-.96,-.41,.41,.96]:
			stage.piece(p+Vector3(x,1.52,.72*sign_),Vector3(.14,.72,.14),"bc4632")
		for x in [-1,1]:
			stage.piece(p+Vector3(x*1.21,1.37,.84*sign_),Vector3(.34,.34,.34),"f5f2dc")
			stage.piece(p+Vector3(x*.53,.45,sign_),Vector3(.12,.9,.12),TIMBER)
	_roof(stage,p+Vector3.UP*1.89,team,1.0)
	_pennant(stage,p+Vector3.UP*2.53,team)

static func _roof(stage,p:Vector3,team:int,s:float):
	# Tiled, stepped eaves, upturned corners and a capped ridge.
	stage.piece(p,Vector3(3.02,.14,2.12)*s,GOLD)
	for i in 4:
		var w:=3.17-.39*i
		var d:=2.24-.53*i
		stage.piece(p+Vector3.UP*(.12+i*.16)*s,Vector3(w,.18,d)*s,ROOF[team] if i%2==0 else Sim.HUES[team])
	stage.piece(p+Vector3.UP*.7*s,Vector3(2.28,.19,.25)*s,GOLD)
	for dx in [-1,1]:
		stage.piece(p+Vector3(1.07*dx,.82,0)*s,Vector3(.19,.21,.25)*s,GOLD)
		for dz in [-1,1]:
			stage.piece(p+Vector3(1.47*dx,.26,.99*dz)*s,Vector3(.4,.18,.36)*s,Sim.HUES[team])
			stage.piece(p+Vector3(1.59*dx,.38,1.09*dz)*s,Vector3(.18,.19,.18)*s,GOLD,1)

static func _pennant(stage,p:Vector3,team:int):
	var ink:String=Sim.HUES[team]
	stage.piece(p+Vector3.UP*1.02,Vector3(.13,2.11,.13),TIMBER,1)
	stage.piece(p+Vector3.UP*2.13,Vector3(.23,.26,.23),GOLD,1)
	stage.piece(p+Vector3(.64,1.52,0),Vector3(1.23,.96,.09),ink)
	stage.piece(p+Vector3(.59,1.52,0),Vector3(.48,.53,.12),LINEN)
	for sign_ in [-1,1]:
		stage.piece(p+Vector3(1.36,1.52+sign_*.35,0),Vector3(.44,.26,.09),ink)
		stage.piece(p+Vector3(.09,1.52+sign_*.43,0),Vector3(.22,.11,.13),GOLD)

static func _tower(stage,p:Vector3,team:int):
	stage.piece(p+Vector3.UP*.2,Vector3(1.85,.4,1.85),"798ca0")
	stage.piece(p+Vector3.UP*.56,Vector3(1.6,.4,1.6),"aebac3")
	stage.piece(p+Vector3.UP*1.03,Vector3(1.41,.77,1.41),LINEN)
	stage.piece(p+Vector3.UP*1.46,Vector3(1.83,.21,1.83),ROOF[team])
	stage.piece(p+Vector3.UP*1.9,Vector3(1.19,.7,1.19),"544052")
	for dx in [-1,1]:
		for dz in [-1,1]:
			stage.piece(p+Vector3(.71*dx,1.48,.71*dz),Vector3(.18,1.68,.18),"bc4632")
		stage.piece(p+Vector3(0,1.9,.72*dx),Vector3(.13,.72,.13),GOLD)
		stage.piece(p+Vector3(.72*dx,1.9,0),Vector3(.13,.72,.13),GOLD)
	_roof(stage,p+Vector3.UP*2.28,team,.72)

static func _banner(stage,p:Vector3,team:int):
	var ink:String=Sim.HUES[team]
	stage.piece(p+Vector3.UP*.14,Vector3(.86,.28,.86),"64778b")
	stage.piece(p+Vector3.UP*.34,Vector3(.58,.23,.58),GOLD)
	stage.piece(p+Vector3.UP*1.57,Vector3(.12,2.36,.12),TIMBER,1)
	stage.piece(p+Vector3.UP*2.83,Vector3(.22,.32,.22),GOLD,2)
	stage.piece(p+Vector3.UP*2.55,Vector3(1.15,.12,.11),GOLD)
	stage.piece(p+Vector3.UP*1.97,Vector3(.88,1.11,.16),ink)
	stage.piece(p+Vector3.UP*2.05,Vector3(.43,.43,.18),LINEN)
	for dx in [-1,0,1]:
		stage.piece(p+Vector3(dx*.31,1.34,0),Vector3(.24,.43-.18*absf(dx),.16),ink)

static func _tent(stage,p:Vector3,team:int):
	stage.piece(p+Vector3.UP*.36,Vector3(1.68,.74,1.58),LINEN)
	stage.piece(p+Vector3.UP*.21,Vector3(1.72,.18,1.62),ROOF[team])
	stage.piece(p+Vector3(0,.36,.83),Vector3(.69,.74,.09),"564147")
	for dx in [-1,1]:
		stage.piece(p+Vector3(.49*dx,.37,.85),Vector3(.21,.74,.12),"d6a45b")
	for i in 4:
		stage.piece(p+Vector3.UP*(.84+.24*i),Vector3(1.96-.43*i,.25,1.86-.26*i),Sim.HUES[team] if i==0 else LINEN)
		for dz in [-1,1]:
			stage.piece(p+Vector3(0,.84+.24*i,dz*(.92-.13*i)),Vector3(.24,.26,.11),Sim.HUES[team])
	stage.piece(p+Vector3.UP*1.74,Vector3(.29,.19,1.27),ROOF[team])
	for dz in [-1,1]:stage.piece(p+Vector3(0,1.86,dz*.46),Vector3(.23,.13,.23),GOLD,1)

static func _granary(stage,p:Vector3,team:int):
	stage.piece(p+Vector3.UP*.2,Vector3(1.71,.4,1.71),TIMBER,1)
	stage.piece(p+Vector3.UP*.88,Vector3(1.57,1.17,1.57),"e9ab45",1)
	for i in 8:
		var a:=TAU*i/8
		stage.piece(p+Vector3(sin(a)*.77,.92,cos(a)*.77),Vector3(.12,1.22,.12),"b36532",0,a)
	for y in [.47,1.27]:stage.piece(p+Vector3.UP*y,Vector3(1.69,.13,1.69),TIMBER,1)
	stage.piece(p+Vector3.UP*1.49,Vector3(1.97,.12,1.97),"af632d",1)
	stage.piece(p+Vector3.UP*1.98,Vector3(2.08,.96,2.08),"ffce4a",2)
	stage.piece(p+Vector3.UP*2.38,Vector3(.36,.26,.36),Sim.HUES[team],1)

static func _ship(stage,p:Vector3,team:int):
	var ink:String=Sim.HUES[team]
	var yaw:=.23 if team==0 else -.21
	var frame:=Basis(Vector3.UP,yaw)
	var bow:=1 if team==0 else -1
	stage.piece(p+Vector3.UP*.08,Vector3(2.23,.32,1.0),TIMBER,0,yaw)
	stage.piece(p+Vector3.UP*.29,Vector3(2.66,.18,1.16),"cf7034",0,yaw)
	stage.piece(p+Vector3.UP*.43,Vector3(2.8,.16,1.25),"f9bc65",0,yaw)
	for side in [-1,1]:
		stage.piece(p+frame*Vector3(0,.55,.57*side),Vector3(2.6,.18,.11),TIMBER,0,yaw)
		stage.piece(p+frame*Vector3(side*1.25,.58,0),Vector3(.32,.18,1.24),ink,0,yaw)
		for j in 3:
			stage.piece(p+frame*Vector3(.59*(j-1),.035,.84*side),Vector3(.44,.025,.082),"a7faff",0,yaw)
	stage.piece(p+frame*Vector3(-.94*bow,.72,0),Vector3(.62,.46,.85),LINEN,0,yaw)
	stage.piece(p+frame*Vector3(-.94*bow,1,0),Vector3(.81,.14,1),ROOF[team],0,yaw)
	# Battened sail, bowed by offsetting each cloth panel in the wind.
	stage.piece(p+Vector3.UP*1.75,Vector3(.12,2.55,.12),TIMBER,1)
	for i in 5:
		var w:=1.56-i*.115
		var center:=p+frame*Vector3(.18*bow,1.23+i*.34,.09+.16*sin(i*PI*.25))
		stage.piece(center,Vector3(w,.36,.11),ink if i==0 or i==4 else LINEN,0,yaw)
		stage.piece(center+Vector3.UP*.16,Vector3(w+.16,.06,.15),"9e5428",0,yaw)
	stage.piece(p+frame*Vector3(-.37*bow,2.94,0),Vector3(.8,.31,.1),ink,0,yaw)
	stage.piece(p+Vector3.UP*3.13,Vector3(.16,.16,.16),GOLD,1)

static func objective(stage):
	if int(stage.board.mode)==1:
		# A neutral standard with a swallowtail and a sun emblem.
		stage.piece(Vector3(0,.66,0),Vector3(.8,.23,.8),TIMBER,1)
		stage.piece(Vector3(0,1.98,0),Vector3(.15,2.69,.15),TIMBER,1)
		stage.piece(Vector3(0,3.44,0),Vector3(.31,.43,.31),GOLD,2)
		stage.piece(Vector3(.78,2.58,0),Vector3(1.58,1.23,.13),"ffad16")
		for dy in [-1,1]:
			stage.piece(Vector3(1.73,2.58+dy*.43,0),Vector3(.56,.36,.13),"ffad16")
			stage.piece(Vector3(.79,2.58+dy*.56,0),Vector3(1.63,.11,.15),"ff6e21")
		stage.piece(Vector3(.77,2.58,0),Vector3(.65,.65,.18),LINEN)
	elif int(stage.board.mode)==0:
		if int(stage.board.battlefield)==1:
			for dx in [-1,1]:_sack(stage,Vector3(dx*.46,.56,0),1.1)
			_sack(stage,Vector3(0,1.36,0),.94)
		else:_flask(stage,Vector3.UP*.56,1.92)
	stage.finish(stage._crystals)

# Cargo uses the same silhouette as the pickup on the central pedestal.
static func cargo(stage):
	if int(stage.board.battlefield)==1:_sack(stage,Vector3.UP*2.13,.94)
	else:_flask(stage,Vector3.UP*2.13,.94)

static func _sack(stage,p:Vector3,s:float):
	stage.piece(p+Vector3.UP*.33*s,Vector3(.8,.66,.8)*s,"ffb339",1)
	stage.piece(p+Vector3.UP*.31*s,Vector3(.82,.25,.82)*s,LINEN,1)
	stage.piece(p+Vector3.UP*.74*s,Vector3(.39,.21,.39)*s,TIMBER,1)
	stage.piece(p+Vector3.UP*.88*s,Vector3(.62,.14,.62)*s,GOLD,1)

static func _flask(stage,p:Vector3,s:float):
	stage.piece(p+Vector3.UP*.33*s,Vector3(.81,.65,.81)*s,"0096ec",1)
	stage.piece(p+Vector3.UP*.56*s,Vector3(.83,.18,.83)*s,"40e5ff",1)
	stage.piece(p+Vector3.UP*.72*s,Vector3(.39,.18,.39)*s,"00b9f2",1)
	stage.piece(p+Vector3.UP*.86*s,Vector3(.5,.15,.5)*s,GOLD,1)
	for sign_ in [-1,1]:
		stage.piece(p+Vector3(.42*sign_,.47,0)*s,Vector3(.18,.39,.18)*s,LINEN)

# Fan out the holders on their own side of the flag. Only the visual pose
# moves to the edge of the platform; scoring still uses the single flag tile.
static func station(sim,u:Dictionary)->Vector3:
	var rank:=0
	for other in sim.units:
		if other.id==u.id:break
		if other.team==u.team and other.kind!=2 and (other.kind==0)==(u.kind==0):rank+=1
	var side:=1 if u.team else -1
	var offset:=Vector3(1.95+2.2*rank,0,0) if u.kind==0 else Vector3(.8+1.48*(rank>>1),0,1.42 if rank%2 else -1.42)
	var at:Vector3=u.pos+Vector3(offset.x*side,0,offset.z)
	at.y=Sim.y(sim.board.tiles[roundi(at.z)*sim.n+roundi(at.x)])
	return at

# At a recall the simulation uses one camp tile. Keep the models in
# separate slots in the deployment zone so each can be selected again.
static func camp(sim,u:Dictionary)->Vector3:
	var rank:=0
	for other in sim.units:
		if other.id==u.id:break
		if other.team==u.team and other.kind!=2:rank+=1
	var base:=int(sim.board.marks[u.team])
	return sim.pos(base+2+2*floori(rank/3.0)+[0,-3,3][rank%3]*sim.n)

# Leave a loading bay on each side of a supply marker. Fade the displacement
# out along the approach so opposite convoys cannot park inside each other.
static func loading_bay(sim,u:Dictionary)->Vector3:
	if u.kind==2:return u.pos
	var center:Vector3=sim.pos(sim.board.marks[2])
	var home:Vector3=sim.pos(sim.board.marks[u.team])
	var point:Vector3=u.pos
	var hub:=center if point.distance_squared_to(center)<point.distance_squared_to(home) else home
	if hub==home and not u.load and not u.delivered:return point
	var side:=1.0 if hub==home else -1.0
	if u.team==1:side=-side
	var distance:=point.distance_to(hub)
	if distance>=4:return point
	var offset:=Vector3(1.55*side,0,0)
	if u.kind!=0:
		offset.x=side*.72
		offset.z=1.55 if u.kind==3 else -1.55
		if hub==home:offset.x=1.65*side
	elif hub==home:offset.x=2.25*side
	return point+offset*(1.0-smoothstep(0,4,distance))

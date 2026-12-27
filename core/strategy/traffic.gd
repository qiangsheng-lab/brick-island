extends RefCounted
## Reserve both ends until a step completes. No two units can enter the
## same cell or move through each other on a bridge.
const World=preload("res://core/simulation/world_sim.gd")
var owners:={}
var _routes

func setup(grid):
	_routes=grid
	owners.clear()

static func prepare(u:Dictionary,broad:=false):
	u.broad=broad
	u.path=[int(u.origin)]
	u.index=0
	u.dest=int(u.origin)
	u.crossing=false
	u.blocked_ticks=0
	u.revision=-1
	u.marching=false
	u.travelled=0.0
	u.jobs=[]
	u.aim_yaw=u.yaw

static func anchor(u:Dictionary)->int:
	return int(u.path[u.index+int(u.crossing)])

static func stop(u:Dictionary):
	u.marching=false
	u.dest=anchor(u)
	u.path=u.path.slice(u.index,u.index+1+int(u.crossing))
	u.index=0
	u.blocked_ticks=0

func go(u:Dictionary,dest:int)->bool:
	if u.dest==dest and u.revision==_routes.revision and u.marching:return true
	var road:Array=_routes.path(anchor(u),dest,u.broad)
	if road.is_empty():
		stop(u)
		u.state="道路中断"
		return false
	u.path=([u.path[u.index]]+road) if u.crossing else road
	u.index=0
	u.dest=dest
	u.revision=_routes.revision
	u.blocked_ticks=0
	u.marching=true
	return true

func reseat(u:Dictionary,cell:int,pos:Vector3):
	u.pos=pos
	u.path=[cell]
	u.dest=cell
	u.index=0
	u.marching=false
	u.crossing=false
	u.jobs.clear()

func refresh(units:Array):
	owners.clear()
	for u in units:
		if not u.active or u.kind in [2,4] or (u.repair>0 and u.hp==0):continue
		owners[u.path[u.index]]=u.id
		if u.crossing:owners[anchor(u)]=u.id

func _detour(sim,u:Dictionary):
	var from:=anchor(u)
	var alt:Array=_routes.path(from,u.dest,u.broad,owners.keys())
	if not alt.is_empty() and alt.size()>1 and not owners.has(alt[1]):
		u.path=alt
		u.index=0
		return
	# A parked unit or a face-to-face pair can close a single file. Back
	# into an available turnout, preserving the original destination.
	if u.blocked_ticks<18:return
	var blocker:int=owners.get(u.path[u.index+1],-1)
	if blocker>=0 and blocker<u.id and sim.units[blocker].blocked_ticks<26:return
	for off in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		var sidestep:int=_routes.index(_routes.xy(from)+off)
		if owners.has(sidestep) or not _routes.legal(sidestep,u.broad):continue
		var graph:AStar2D=_routes.wide if u.broad else _routes.narrow
		if not graph.are_points_connected(from,sidestep):continue
		var rest:Array=_routes.path(sidestep,u.dest,u.broad)
		if not rest.is_empty():
			u.path=[from]+rest
			u.index=0
			u.blocked_ticks=0
			return

static func speed_scale(u:Dictionary,tile:int,uphill:bool,weather:int)->float:
	var surface:=tile%20
	var factor:=1.0
	match surface:
		World.SHALLOW:factor=clampf(.5*u.grip,.32,.72)
		World.ICE:factor=clampf(.58*u.grip,.28,.76)
		World.GRAVEL:factor=clampf(.62+.2*u.grip,.66,.94)
		2,4,5:factor=clampf(.66*u.grip,.38,.88)
	if weather==3 and surface not in [3,6]:factor*=.68
	if weather==4:factor*=.84
	if uphill:factor*=clampf(.65*u.grip,.25,1)
	return factor*u.move_factor*(1.0-u.slow)

func move(sim,u:Dictionary):
	if u.repair or not u.active:return
	if u.marching and u.revision!=_routes.revision:go(u,u.dest)
	if u.index+1>=u.path.size():
		u.marching=false
		return
	var next:int=u.path[u.index+1]
	if not u.crossing:
		if owners.has(next):
			u.blocked_ticks+=1
			u.state="等候通行"
			if u.blocked_ticks%6==0:_detour(sim,u)
			return
		if u.broad:
			for cell in _routes.around(next,1):
				if owners.has(cell) and owners[cell]!=u.id and sim.units[owners[cell]].broad:
					u.blocked_ticks+=1
					if u.blocked_ticks%12==0:_detour(sim,u)
					return
		owners[next]=u.id
		u.crossing=true
		u.blocked_ticks=0
	var dest:Vector3=sim.pos(next)
	var delta:Vector3=dest-u.pos
	var speed:float=u.speed*speed_scale(u,sim.board.tiles[next],delta.y>.001,sim.weather)
	var advance:=minf(delta.length(),speed*World.STEP)
	u.yaw=atan2(delta.x,delta.z)
	u.pos=u.pos.move_toward(dest,advance)
	u.travelled+=advance
	u.state="行进" if speed>=u.speed*.85 else "慢行"
	if u.pos.is_equal_approx(dest):
		owners.erase(u.path[u.index])
		u.crossing=false
		u.index+=1
		if u.index==u.path.size()-1:u.marching=false

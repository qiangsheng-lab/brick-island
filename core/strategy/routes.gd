extends RefCounted
## Two four-way graphs share the terrain. Broad chassis need a 3-cell lane.
## Slope is checked per edge: a cliff above a road must not close that road.
const World = preload("res://core/simulation/world_sim.gd")
var n:int
var board:Dictionary
var narrow:=AStar2D.new()
var wide:=AStar2D.new()
var sites:={}
var revision:=0
var _cache:={}
var _obstacles:=PackedFloat64Array()
var _prefix:=PackedInt32Array()

func init(data:Dictionary,build_wide:=true):
	board=data
	n=int(board.n)
	narrow.clear()
	wide.clear()
	_obstacles.clear()
	_prefix.clear()
	sites.clear()
	_cache.clear()
	revision=0
	# A neighbouring cell may be checked ten times when fitting a wide
	# vehicle. Decode the surface and elevation only once per board.
	var floor_y:=PackedFloat64Array()
	floor_y.resize(n*n)
	for cell in n*n:
		var tile:=int(board.tiles[cell])
		floor_y[cell]=World.y(tile) if World.passable(tile) else INF
	var footprint:=[-n-1,-n,-n+1,-1,1,n-1,n,n+1]
	var edges:=[-1,-n]
	for cell in n*n:
		var h:=floor_y[cell]
		if is_inf(h):continue
		var tile:=int(board.tiles[cell])
		var weight:=1.12
		match tile%20:
			3,6:weight=1.0
			World.SHALLOW:weight=1.85
			World.ICE:weight=1.65
			World.GRAVEL:weight=1.35
			5:weight=1.55
		var p:=xy(cell)
		var roomy:=build_wide and p.x>0 and p.y>0 and p.x<n-1 and p.y<n-1
		if roomy:
			for d in footprint:
				if absf(h-floor_y[cell+d])>=.73:
					roomy=false
					break
		narrow.add_point(cell,p,weight)
		if roomy:wide.add_point(cell,p,weight)
		for d in edges:
			var prev:int=cell+d
			if (d==-1 and p.x==0) or prev<0 or absf(h-floor_y[prev])>=.73:continue
			narrow.connect_points(cell,prev)
			if roomy and wide.has_point(prev):wide.connect_points(cell,prev)

func xy(cell:int)->Vector2i:
	return Vector2i(cell%n,cell/n)

func index(p:Vector2i)->int:
	if p.x<0 or p.y<0 or p.x>=n or p.y>=n:return -1
	return p.y*n+p.x

func cell_at(pos:Vector3)->int:
	return index(Vector2i(roundi(pos.x),roundi(pos.z)))

func legal(cell:int,broad:=false)->bool:
	var graph:=wide if broad else narrow
	return cell>=0 and graph.has_point(cell) and not graph.is_point_disabled(cell)

func reserve_bases():
	for side in 2:
		for cell in around(board.marks[side],1):
			if legal(cell):block(cell,true)

func around(center:int,radius:int)->Array:
	# Chebyshev rings in stable order, including the requested point.
	var result:=[]
	var at:=xy(center)
	for r in radius+1:
		for z in range(-r,r+1):
			var stride:=1 if absi(z)==r else 2*r
			for x in range(-r,r+1,stride):
				var cell:=index(at+Vector2i(x,z))
				if cell>=0:result.append(cell)
	return result

func block(cell:int,closed:bool):
	if closed:sites[cell]=true
	else:sites.erase(cell)
	narrow.set_point_disabled(cell,closed)
	for id in around(cell,1):
		if not wide.has_point(id):continue
		var occupied:=closed
		if not occupied:
			for at in around(id,1):
				if sites.has(at):
					occupied=true
					break
		wide.set_point_disabled(id,occupied)
	_cache.clear()
	revision+=1

# Cost changes invalidate previous paths just like a blocked intersection.
func set_narrow_costs(unit_cost:Callable):
	for cell in narrow.get_point_ids():
		narrow.set_point_weight_scale(cell,unit_cost.call(cell))
	_cache.clear()
	revision+=1

func path(a:int,b:int,broad:=false,avoid:Array=[])->Array:
	if not legal(a,broad) or not legal(b,broad):return []
	var graph:=wide if broad else narrow
	var key:=Vector3i(a,b,int(broad))
	if avoid.is_empty() and _cache.has(key):return _cache[key]
	var hidden:=[]
	for cell in avoid:
		if cell!=a and cell!=b and legal(cell,broad):
			graph.set_point_disabled(cell,true)
			hidden.append(cell)
	var result:=Array(graph.get_id_path(a,b))
	for id in hidden:graph.set_point_disabled(id,false)
	if avoid.is_empty():
		if _cache.size()>=1024:_cache.clear()
		_cache[key]=result
	return result

static func _height(tile:int)->float:
	return INF if tile%20 in [8,9,10,11,14,World.BUILDING] else World.y(tile)

# Opt in only for immutable terrain. Count potential obstructions in each
# prefix rectangle. A flat section without any blocker has no rays to cast.
# Mutable strategy sites always take the full path below.
func index_sight():
	_obstacles.resize(n*n)
	var stride:=n+1
	_prefix.resize(stride*stride)
	for y in n:
		var row:=0
		for x in n:
			var at:=y*n+x
			var h:=_height(board.tiles[at])
			_obstacles[at]=h
			if h>1.7:row+=1
			var i:=(y+1)*stride+x+1
			_prefix[i]=_prefix[i-stride]+row

func _open(a:int,b:int)->bool:
	var x0:=mini(a%n,b%n)
	var x1:=maxi(a%n,b%n)+1
	var y0:=mini(a/n,b/n)*(n+1)
	var y1:=(maxi(a/n,b/n)+1)*(n+1)
	return _prefix[y1+x1]+_prefix[y0+x0]==_prefix[y1+x0]+_prefix[y0+x1]

func clear_shot(a:Vector3,b:Vector3)->bool:
	var start:=cell_at(a)
	var end:=cell_at(b)
	var indexed:=not _obstacles.is_empty() and sites.is_empty() and start>=0 and end>=0
	# Only skip the ray if its entire bounding box is below both eyes.
	if indexed and minf(a.y,b.y)>=.61 and _open(start,end):return true
	var steps:=ceili(a.distance_to(b)*2.5)
	var prev:=-1
	for j in range(1,steps):
		var pos:=a.lerp(b,float(j)/steps)
		var cell:=roundi(pos.z)*n+roundi(pos.x) if indexed else cell_at(pos)
		if cell<0:return false
		if cell==start or cell==end or cell==prev:continue
		prev=cell
		if indexed:
			if _obstacles[cell]>pos.y+1.1:return false
		elif sites.has(cell) or _height(board.tiles[cell])>pos.y+1.1:return false
	return true

# Mixed squads keep wide chassis in passable cells and fold onto the road
# at a bottleneck. Every destination must be reachable from its own origin.
func formation(group:Array,goal:int,form:String)->Dictionary:
	if not legal(goal):return {}
	var chosen:={}
	var dx:=0
	var dy:=0
	var direction:=xy(goal)-xy(group[0].from)
	var horizontal:=absi(direction.x)>=absi(direction.y)
	var result:={}
	for i in group.size():
		var member:Dictionary=group[i]
		if legal(goal,member.broad) and path(member.from,goal,member.broad).is_empty():return {}
		var step:=3 if member.broad else 2
		var lane:=(i+1)/2*(-1 if i%2==1 else 1)
		match form:
			"line":
				dy=lane*step
				dx=0
			"spread":
				dx=-((i+1)/3)*step
				dy=[0,-1,1][i%3]*step*2
			_:
				dx=-(i%6)*step
				dy=i/6*step
		var offset:=Vector2i(dx*(1 if direction.x>=0 else -1),dy) if horizontal else Vector2i(dy,dx*(1 if direction.y>=0 else -1))
		var ideal:=index(xy(goal)+offset)
		if ideal<0 or not legal(ideal,member.broad):ideal=goal
		var dest:=-1
		for cell in around(ideal,4):
			if chosen.has(cell) or not legal(cell,member.broad):continue
			if not path(member.from,cell,member.broad).is_empty():
				dest=cell
				break
		if dest<0:return {}
		result[member.id]=dest
		chosen[dest]=true
		if member.broad:
			for p in around(dest,1):chosen[p]=true
	return result

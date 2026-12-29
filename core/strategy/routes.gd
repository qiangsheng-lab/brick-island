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

func init(data:Dictionary):
	board=data
	n=int(board.n)
	narrow.clear()
	wide.clear()
	sites.clear()
	_cache.clear()
	revision=0
	for cell in n*n:
		var tile:=int(board.tiles[cell])
		if not World.passable(tile):continue
		var weight:=1.12
		match tile%20:
			3,6:weight=1.0
			World.SHALLOW:weight=1.85
			World.ICE:weight=1.65
			World.GRAVEL:weight=1.35
			5:weight=1.55
		var p:=xy(cell)
		var roomy:=p.x>0 and p.y>0 and p.x<n-1 and p.y<n-1
		if roomy:
			for d in [-n-1,-n,-n+1,-1,1,n-1,n,n+1]:
				if not World.passable(board.tiles[cell+d]) or not _grade(cell,cell+d):
					roomy=false
					break
		narrow.add_point(cell,p,weight)
		if roomy:wide.add_point(cell,p,weight)
		for d in [-1,-n]:
			var prev:int=cell+d
			if (d==-1 and p.x==0) or not narrow.has_point(prev) or not _grade(cell,prev):continue
			narrow.connect_points(cell,prev)
			if roomy and wide.has_point(prev):wide.connect_points(cell,prev)

func xy(cell:int)->Vector2i:
	return Vector2i(cell%n,cell/n)

func index(p:Vector2i)->int:
	if p.x<0 or p.y<0 or p.x>=n or p.y>=n:return -1
	return p.y*n+p.x

func cell_at(pos:Vector3)->int:
	return index(Vector2i(roundi(pos.x),roundi(pos.z)))

func _grade(a:int,b:int)->bool:
	return absf(World.y(board.tiles[a])-World.y(board.tiles[b]))<.73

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

func clear_shot(a:Vector3,b:Vector3)->bool:
	var steps:=ceili(a.distance_to(b)*2.5)
	var start:=cell_at(a)
	var end:=cell_at(b)
	var prev:=-1
	for j in range(1,steps):
		var pos:=a.lerp(b,float(j)/steps)
		var cell:=cell_at(pos)
		if cell<0:return false
		if cell==start or cell==end or cell==prev:continue
		prev=cell
		var t:=int(board.tiles[cell])
		if sites.has(cell) or t%20 in [8,9,10,11,14,World.BUILDING] or World.y(t)>pos.y+1.1:return false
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

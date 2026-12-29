extends SceneTree
## Exercise every lane through the same A* grid and terrain as the match.
const Fields=preload("res://core/maps/world_battlefields.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Placement=preload("res://core/maps/world_placement.gd")
var checks:=0
var failures:=0
var label:String

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		push_error("%s · %s"%[label,message])
		failures+=1

func _layout(board:Dictionary):
	var valid:=true
	var solid:={}
	var n:=int(board.n)
	var zone:=Fields.deployment(n)
	for i in board.tiles.size():
		var tile:int=board.tiles[i]
		var k:=tile%20
		if k>Sim.ICE or tile<0 or tile>=120:valid=false
		if k in [0,6,Sim.SHALLOW,Sim.ICE] and k!=tile:valid=false
		if k==Sim.BUILDING:solid[i]=true
	check(valid and n in [32,64,128] and board.tiles.size()==n*n,"Invalid terrain or elevation")
	check(board.units.is_empty() and board.marks=={32:[515,540,528],64:[2054,2106,2080],128:[8202,8310,8256]}[n],"Deployment belongs to the challenge")
	for i in board.marks:
		var clear:=true
		for dz in range(-1,2):
			for dx in range(-1,2):
				var tile:int=board.tiles[i+dz*n+dx]
				if not Placement.dry(tile) or Sim.y(tile)!=Sim.y(board.tiles[i]):clear=false
		check(clear,"Gatehouses and objective need level, dry land")
	var open:=true
	var front:=(20 if n==128 else 11) if board.mode==2 and n>=64 else zone.end.x-1
	for x in range(zone.position.x,front+1):
		for z in range(zone.position.y,zone.end.y):
			for col in [x,n-x]:
				if not Placement.deployment_error(board,z*n+col,0,2).is_empty():open=false
	check(open,"Starting areas must be available for all unit types")
	var reserved:={}
	var ships:=0
	for item in board.scenery:
		var ship:bool=item[0]=="junk"
		if ship:ships+=1
		var span:=1 if item[0]=="banner" else 2
		var origin:int=item[2]*n+item[1]
		var clear:=true
		for dz in range(-1 if ship else 0,span):
			for dx in range(-1 if ship else 0,span):
				var id:=origin+n*dz+dx
				if reserved.has(id):clear=false
				reserved[id]=true
				if ship:
					if board.tiles[id]!=0:clear=false
				elif not solid.erase(id) or board.tiles[id]!=board.tiles[origin]:clear=false
		check(clear,"Ships need deep water; outposts need separate, solid footprints")
	check(solid.is_empty(),"No invisible blockers")
	check((ships>=2)==(board.mode==2),"River scenery")

func _route_ok(sim,path:Array,a:int,b:int,mid:int)->bool:
	if path.is_empty() or path.front()!=a or path.back()!=b or not path.has(mid):return false
	var visited:={}
	var prev:=a
	for id in path:
		if visited.has(id) or not Sim.passable(sim.board.tiles[id]):return false
		if id!=a and sim.xy(id).distance_squared_to(sim.xy(prev))!=1:return false
		if absf(Sim.y(sim.board.tiles[id])-Sim.y(sim.board.tiles[prev]))>.73:return false
		visited[id]=true
		prev=id
	return true

# Players can pick a rally point well off the recommended lanes. Walk the
# actual four-way grid from camp, checking slopes even on the outer roads.
func _clearings(sim:Sim):
	var tiles:Array=sim.board.tiles
	var camp:int=sim.board.marks[0]
	var seen:={camp:true}
	var pending:=[camp]
	var steep:=[]
	while not pending.is_empty():
		var id:int=pending.pop_back()
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var point:Vector2i=sim.xy(id)+delta
			if not sim.nav.region.has_point(point) or sim.nav.is_point_solid(point):continue
			var next:=point.y*sim.n+point.x
			if id<next and absf(Sim.y(tiles[id])-Sim.y(tiles[next]))>.73:steep.append(point)
			if not seen.has(next):
				seen[next]=true
				pending.append(next)
	var islands:=[]
	for i in tiles.size():
		if Sim.passable(tiles[i]) and not seen.has(i):islands.append(sim.xy(i))
	check(islands.is_empty(),"Unreachable land: "+str(islands))
	check(steep.is_empty(),"Abrupt changes in height: "+str(steep))

func _routes(board:Dictionary):
	var sim:=Sim.new()
	var n:=int(board.n)
	var zone:=Fields.deployment(n)
	var flank:=n*(n/8)
	sim.start({"map":board,"rules":{"goal":10,"time":90,"wave":10}})
	if n>=Sim.DEFAULT_FIELD:_clearings(sim)
	for lane in 3:
		var mid:int=board.marks[2]+[0,-flank,flank][lane]
		if board.mode==2:
			var path:=sim.route(board.marks[1],board.marks[0],lane)
			check(_route_ok(sim,path,board.marks[1],board.marks[0],mid),"Cloud route %d"%lane)
			var spots:={}
			for id in path:
				if absi(id%n-n/2)>n/4:continue
				for step in [-n,-1,1,n]:
					if Placement.deployment_error(board,id+step,0,2).is_empty():spots[id+step]=true
			check(spots.size()>=4,"Each lane needs tower sites away from the bases")
		else:
			var target:int=board.marks[2]
			var distance:=sim.route(n*n/2+3*n/16,target,lane).size()
			check(distance==sim.route(n*n/2+13*n/16,target,lane).size(),"Equal routes from the starting lines")
			for side in 2:
				var home:int=board.marks[side]
				check(_route_ok(sim,sim.route(home,target,lane),home,target,mid),"Supply return lane")
				for x in range(zone.position.x,zone.end.x):
					for z in range(zone.position.y,zone.end.y):
						var origin:int=z*n+(x if side==0 else n-x)
						var path:=sim.route(origin,target,lane)
						check(_route_ok(sim,path,origin,target,mid),"Backtracking or blocked lane %d from %s"%[lane,sim.xy(origin)])

func _initialize():
	for i in 6:
		var large:=Fields.create(i)
		var quick:=Fields.create(i,32)
		label=large.name
		check(large.n==64 and quick.n==32 and large.tiles.size()==4*quick.tiles.size(),"Large default, original quick map")
		for board in [quick,large,Fields.create(i,128)]:_validate(i,board)
	print("Battlefields: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)

func _validate(i:int,board:Dictionary):
	label="%s %d"%[board.name,board.n]
	check(board.battlefield==i and board.mode==[1,0,2,1,0,2][i],"Historical challenge type")
	check(board==Fields.create(i,board.n),"Repeatable landscape")
	_layout(board)
	_routes(board)

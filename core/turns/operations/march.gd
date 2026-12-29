extends RefCounted
## Interleave individual road steps. An occupied bridge cannot be jumped,
## and two vehicles never swap through one another, even in opposite orders.
const Plan=preload("res://core/turns/operations/plan.gd")
const Arena=Plan.Arena
const Stance=Plan.Stance

static func smoke_blocks(a:Arena,fog:Array,x:int,y:int)->bool:
	var p:=Vector2(a.grid.xy(x))
	var q:=Vector2(a.grid.xy(y))
	for at in fog:
		var center:=Vector2(a.grid.xy(at))
		if center.distance_to(Geometry2D.get_closest_point_to_segment(center,p,q))<=3.*a.scale:return true
	return false

static func can_hit(game,fog:Array,id:int,from:int,to:int)->bool:
	var a:Arena=game.area
	return a.distance(from,to)<=a.reach(id,from,game.kit) and a.direct(from,to) and not smoke_blocks(a,fog,from,to)

static func _intercept(game,t:Dictionary,id:int,previous:int,step:int)->bool:
	var now:Dictionary=t.after
	var next:int=now.cells[id]
	var side:=1-id/5
	for role in 5:
		var guard:=role+side*5
		if not now.life[guard] or t.orders[guard].stance!=Stance.WATCH or t.watch.has(guard):continue
		var from:int=now.cells[guard]
		if not can_hit(game,t.smoke,guard,from,next):continue
		if can_hit(game,t.smoke,guard,from,previous):continue
		if not Plan.Recon.sees(game.area,Plan.Recon.sources(game.area,now,side,t.weather),next):continue
		t.watch[guard]=id
		t.locks.append({"from":guard,"to":id,"step":step,"at":next})
		t.halts[id]="进入警戒范围，被拦停"
		return true
	return false

static func _priority(s:Dictionary,step:int,turn:int)->Array:
	# Alternate priority on equal bids. Loaded vehicles and the truck go
	# first, which allows their escorts to fall in behind at a choke point.
	var order:=[]
	for loaded in [true,false]:
		for role in [3,1,0,4,2]:
			for k in 2:
				var id:int=role+((k+turn+step)%2)*5
				if (s.load[id]>0)==loaded:order.append(id)
	return order

static func _pass(a:Arena,walk:Dictionary,at:int,index:int,occupied:Dictionary,via:int)->bool:
	# A teammate blocking a two-way road can be passed via ordinary
	# adjacent cells. Never reroute across the river or around an enemy.
	var old:Array=walk.path
	var goal:int=old.back()
	if via>=0 and via in old.slice(index):goal=via
	if goal==old[index]:return false
	var detour:=a.grid.path(at,goal,false,occupied.keys())
	if detour.size()<2 or detour.size()>old.size()-index+1+4*a.scale:return false
	if goal!=old.back():detour+=old.slice(old.find(goal,index)+1)
	detour=Plan.unload_path(detour,walk.bay,via)
	if detour.size()<2:return false
	walk.path=detour
	walk.last=detour.size()-1
	return true

static func _move(game,t:Dictionary,walks:Array):
	var s:Dictionary=t.after
	var a:Arena=game.area
	var occupied:={}
	var steps:=[]
	var stopped:=[]
	var fuel:=[]
	var diverted:={}
	for id in 10:
		var cell:int=s.cells[id]
		if s.life[id]:occupied[cell]=id
		t.paths.append([cell])
		t.halts.append("")
		steps.append(1)
		stopped.append(not s.life[id])
		fuel.append(walks[id].budget)
	var longest:=0
	for walk in walks:longest=maxi(longest,walk.budget/10)
	for step in range(1,longest+1):
		var wants:=[]
		for id in _priority(s,step,t.no):
			if not stopped[id] and steps[id]<=walks[id].last:wants.append(id)
		if wants.is_empty():break
		var made_progress:=false
		# A convoy may enter a cell vacated in this tick. Fixed point
		# bounded by the number of vehicles, with no infinite waiting.
		for sweep in 10:
			var moved:=false
			for id in wants.duplicate():
				var next:int=walks[id].path[steps[id]]
				var at:int=s.cells[id]
				if occupied.has(next):continue
				var op:Dictionary=t.orders[id]
				if op.stance==Stance.ESCORT and steps[id]>1:
					var truck:int=(id/5)*5+3
					if a.distance(next,s.cells[truck])>a.distance(at,s.cells[truck]) and a.distance(at,s.cells[truck])<=2*a.scale:continue
				var cost:=a.expense(at,next,t.weather)
				if cost>fuel[id]:
					stopped[id]=true
					wants.erase(id)
					continue
				fuel[id]-=cost
				occupied.erase(at)
				occupied[next]=id
				s.cells[id]=next
				steps[id]+=1
				wants.erase(id)
				if _intercept(game,t,id,at,step):stopped[id]=true
				moved=true
				made_progress=true
			if wants.is_empty():break
			if not moved:
				var bypass:=false
				for id in wants:
					if diverted.has(id) or fuel[id]<10:continue
					var obstacle:int=walks[id].path[steps[id]]
					var peer:int=occupied.get(obstacle,-1)
					if peer<0 or peer/5!=id/5:continue
					diverted[id]=true
					if _pass(a,walks[id],s.cells[id],steps[id],occupied,t.orders[id].via):
						steps[id]=1
						bypass=true
						t.detours.append(id)
				if not bypass:break
		for id in 10:t.paths[id].append(s.cells[id])
		if not made_progress:break
	for id in 10:
		if not stopped[id] and steps[id]<=walks[id].last and fuel[id]>=10:
			t.halts[id]="前方有车，留在队列里"

static func execute(game,t:Dictionary):
	var walks:=[]
	for side in 2:
		var p:Dictionary=t.plans[side]
		t.after.radar[side]=p.point if p.art==Plan.Art.SCAN else -1
		if p.art==Plan.Art.SMOKE:t.smoke.append(p.point)
		for j in 5:
			var id:int=side*5+j
			walks.append(Plan.route(game,p,id))
	_move(game,t,walks)

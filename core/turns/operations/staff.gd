extends RefCounted
## The same staff can suggest orders to a child or lead the opposition.
## It sees terrain and station flags plus its own contacts. The blue draft
## is never passed in. Suggestions do not spend a tactic for the player.
const Plan=preload("res://core/turns/operations/plan.gd")
const Arena=Plan.Arena
const M=Arena.M
const Stance=Plan.Stance
const SHAPES=["中路接应","两翼穿插","北侧集结","南侧集结"]
const PATTERNS=[[0,1,0,2,0],[0,1,1,2,2],[1,0,1,1,2],[2,0,2,2,1]]

static func _available(a:Arena,post:int,from:int,reserved:Array,side:int)->int:
	var source:=a.anchor(post,side)
	if source not in reserved:return source
	if a.distance(from,source)<=a.vicinity[post] and a.direct(from,source) and not from in reserved:return from
	var best:=-1
	var range_:=INF
	for cell in a.grid.around(source,ceili(a.vicinity[post])):
		if cell in reserved or not a.reachable(cell) or a.distance(cell,source)>a.vicinity[post] or not a.direct(cell,source):continue
		var value:float=a.distance(from,cell)+.12*a.distance(source,cell)
		if value<range_:
			best=cell
			range_=value
	return source if best<0 else best

static func _danger(game,side:int)->int:
	var a:Arena=game.area
	var s:Dictionary=game.state
	var closest:=-1
	var value:=-INF
	for foe in s.seen[side]:
		var weight:float=s.load[foe]*6.-a.distance(s.cells[foe],a.board.marks[side])/a.scale
		if weight>value:
			closest=foe
			value=weight
	return closest

# A scout in the north and a carrier in the south keep their assignments.
# Only the two supporting vehicles can swing back to a threatened centre.
static func _beacons(a:Arena,s:Dictionary)->Array:
	var posts:=[0,1,1,2,2]
	var pressure:=[0,0,0]
	for id in s.seen[1]:
		var post:=_nearest(a,s.cells[id])
		if a.distance(post,s.cells[id])<=5.*a.scale:
			pressure[a.posts.find(post)]+=1
	for j in 3:
		# The flag is public. It does not tell us how many vehicles are there.
		if s.owners[j]==0:pressure[j]=maxi(1,pressure[j])
	if not pressure[0]:return posts
	for wing in [1,2]:
		var lead:=6 if wing==1 else 8 # Red scout or carrier
		var support:=2 if wing==1 else 4 # Cannon or repair vehicle
		if not s.life[lead]:continue
		if not pressure[wing] or (s.owners[0]!=1 and pressure[0]>=pressure[wing]):
			posts[support]=0
	return posts

static func _allocation(game,side:int,shape:int)->Array:
	var a:Arena=game.area
	var s:Dictionary=game.state
	var posts:Array=PATTERNS[shape].duplicate()
	if a.transport() and shape==0:posts=[0,1,0,1,2]
	if a.tab=="armor":
		if side==0:posts=[[0,1,0,1,1],[1,1,1,2,2],[0,1,1,0,0],[0,2,2,0,0]][shape]
		elif game.level==0:posts=[0,1,0,2,0]
		else:return _beacons(a,s)
	if a.mode==M.DEFENSE and side==1:posts=[1,2,2,0,1]
	if side==0:return posts
	if game.level==0:
		if a.mode==M.CAPTURE and a.tab!="armor":posts=[0,1,2,2,1]
		if a.mode==M.TRANSPORT:posts=[0,0,1,0,1]
		elif a.transport():posts=[0,1,0,2,0]
		return posts
	# A challenge can shift a reserve to a lost post, or block the route
	# from a revealed cargo carrier. The unit is never tracked through fog.
	var danger:=_danger(game,side)
	if danger>=0 and s.load[danger] and a.transport():
		posts[1]=a.posts.find(_nearest(a,s.cells[danger]))
	elif a.transport():
		for j in [1,2,0]:
			if s.owners[j]==0 and posts.count(j)<=1:
				posts[1]=j
				break
	return posts

static func _nearest(a:Arena,cell:int)->int:
	var best:int=a.posts[0]
	for post in a.posts:
		if a.distance(cell,post)<a.distance(cell,best):best=post
	return best

static func suggest(game,side:int,shape:int)->Dictionary:
	var a:Arena=game.area
	var s:Dictionary=game.state
	var p:=Plan.blank(s,side)
	var posts:=_allocation(game,side,shape)
	var reserved:=[]
	var threat:=_danger(game,side)
	for j in [3,1,0,2,4]:
		var id:int=side*5+j
		if not s.life[id]:continue
		var here:int=s.cells[id]
		var post:int=posts[j]
		var goal:=_available(a,post,here,reserved,side)
		var stance:=Stance.MOVE
		if a.mode==M.DEFENSE and side==0 and j in [2,4] and shape==0:
			var lane:=a.route(a.board.marks[0],goal)
			goal=lane[lane.size()/2]
		if s.load[id]>0:
			goal=a.board.marks[side]
		elif j==0 and a.transport() and s.load[side*5+3]>0:
			stance=Stance.ESCORT
		elif s.life[id]<=3 and (side==0 or game.level==1):
			stance=Stance.REST
		elif goal==here:
			stance=Stance.WATCH if j in [2,1] else (Stance.GUARD if j==0 else Stance.MOVE)
		if side==1 and a.mode==M.DEFENSE and j in [1,3]:goal=a.board.marks[0]
		if side==1 and game.level==1 and threat>=0 and s.load[threat] and j==1 and not s.load[id]:
			goal=s.cells[threat]
			stance=Stance.MOVE
		p.orders[j]=Plan.at(goal,stance,-1,threat if side==1 and game.level==1 else -1)
		reserved.append(goal)
	return p

# Send a teammate to a real siding, without giving the returning convoy
# any priority or extra movement. Respect the same fog as every order.
static func _clear_road(game,p:Dictionary):
	var a:Arena=game.area
	var s:Dictionary=game.state
	var walks:=[]
	var taken:=[]
	for id in range(5,10):
		walks.append(Plan.route(game,p,id))
		if s.life[id]:taken.append(s.cells[id])
	for id in s.seen[1]:taken.append(s.cells[id])
	var road:Array=walks[3].path
	for role in Plan.blockers(s,1,walks):
		var at:int=s.cells[5+role]
		var step:=road.find(at)
		var clear:=false
		for i in range(step,mini(road.size(),step+Arena.SPEED[role]*a.scale)):
			for cell in a.grid.narrow.get_point_connections(road[i]):
				if cell in road or cell in taken:continue
				p.orders[role]=Plan.at(cell,Stance.MOVE,road[i] if i>step else -1)
				taken.append(cell)
				clear=true
				break
			if clear:break

static func plan_red(game)->Dictionary:
	var p:=_red_orders(game)
	if game.level==1 and game.state.load[8]>0:_clear_road(game,p)
	return p

static func _red_orders(game)->Dictionary:
	var a:Arena=game.area
	var s:Dictionary=game.state
	var r:int=game.number()
	var shape:=1 if a.tab=="armor" or a.transport() else 0
	if a.mode==M.DEFENSE:shape=1 if a.index%2 else 0
	var p:=suggest(game,1,shape)
	if s.stock[1]<2 or (not game.level and r%3!=0):return p
	var priority:=3 if a.transport() else 0
	var need:=0
	for j in 5:
		if not s.life[j+5]:continue
		var missing:int=Arena.Squad.HEALTH[j]-s.life[j+5]
		if missing>need:
			need=missing
			if game.captains[1]!=0:priority=j
	if not s.life[priority+5]:return p
	if s.stock[1]>=3 and (game.captains[1]==0 or need>1):
		p.driver=priority
		p.art=Plan.Art.SPECIAL
	elif game.level==1 and s.load[8]>0 and not s.seen[1].is_empty():
		p.art=Plan.Art.SMOKE
		p.point=s.cells[8]
	elif s.seen[1].is_empty():
		p.art=Plan.Art.SCAN
		p.point=a.posts[0]
	return p

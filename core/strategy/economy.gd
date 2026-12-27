extends RefCounted
## One economy for the human and AI. Every order pays exactly once, on
## execution. A paused draft reserves its share without mutating the wallet.
const R=preload("res://core/strategy/roster.gd")
const Place=preload("res://core/maps/world_placement.gd")
const Health=preload("res://core/simulation/integrity.gd")
const Traffic=preload("res://core/strategy/traffic.gd")
var stock:=[200,200]
var income:=[0,0]
var spent:=[0,0]
var made:=[0,0]
var fixed:=[0,0]
var posts:=[0,0]
var headquarters:=[-1,-1]
var built:=[0,0]
var _reinforce:=[0,0]

func add(team:int,amount:int):
	stock[team]+=amount
	income[team]+=amount

func cost(sim,c:Dictionary)->int:
	if c.action=="build" or c.action=="train":
		return int(sim.snap.rosters[c.team].get(c.item,{}).get("cost",0))
	return 0

static func _refund(u:Dictionary,index:int)->int:
	if index>=0:return int(u.queue[index].cost)
	return int(float(R.COST[u.design])*u.left/R.TIME[u.design])

# The order validator, production window and header need exactly the same
# answer while paused. Only accepted drafts can enter this projection.
func projection(sim,team:int,pending:Array,producer:=-1)->Dictionary:
	var budget:={"bricks":stock[team],"population":count(sim,team,false,true),
		"sites":count(sim,team,true),"slots":sim.units[producer].queue.size() if producer>=0 else 0}
	for c in pending:
		if c.team!=team:continue
		match c.action:
			"build":
				budget.bricks-=cost(sim,c)
				budget.sites+=1
			"train":
				budget.bricks-=cost(sim,c)
				budget.population+=1
				if c.ids[0]==producer:budget.slots+=1
			"cancel":
				budget.bricks+=_refund(sim.units[c.ids[0]],c.target)
				if c.target<0:budget.sites-=1
				else:
					budget.population-=1
					if c.ids[0]==producer:budget.slots-=1
	return budget

static func count(sim,team:int,buildings:=false,queued:=false)->int:
	var total:=0
	for u in sim.units:
		if u.team!=team or not u.active or u.kind==4:continue
		if u.kind==2:
			if buildings and u.design!="hq":total+=1
			if not buildings and queued:total+=u.queue.size()
		elif not buildings:total+=1
	return total

static func _provider(sim,team:int,id:int)->bool:
	return id>=0 and id<sim.units.size() and sim.units[id].active and sim.units[id].team==team and sim.units[id].kind==2

static func _near_supply(sim,team:int,cell:int)->bool:
	var grid=sim.grid
	var p:Vector2i=grid.xy(cell)
	if p.distance_to(grid.xy(sim.board.marks[team]))<=clampi(sim.n/4,8,15):return true
	for i in sim.board.posts.size():
		if sim.post_owners[i]==team and p.distance_to(grid.xy(sim.board.posts[i]))<=8:return true
	return false

static func site_error(sim,team:int,cell:int)->String:
	var g=sim.grid
	if not g.legal(cell) or not Place.dry(sim.board.tiles[cell]):return "只能建在空旷的干燥陆地上"
	if not _near_supply(sim,team,cell):return "请在指挥部或已占领的补给站附近建设"
	for m in sim.board.marks+sim.board.mines+sim.board.posts+sim.board.flags:
		if g.xy(cell).distance_squared_to(g.xy(m))<4:return "请给地标留出空间"
	for other in g.around(cell,1):
		if sim.traffic.owners.has(other):
			var u:Dictionary=sim.units[sim.traffic.owners[other]]
			if other==cell or u.broad:return "这里有单位正在通行"
		if g.sites.has(other):return "和相邻建筑靠得太近"
	# Test connectivity with the prospective footprint removed. Restore
	# navigation's revision too, so hovering a ghost cannot affect a replay.
	var before:int=g.revision
	g.block(cell,true)
	var home:int=sim.board.gates[team]
	var error:=""
	for mark in sim.board.gates+[sim.board.marks[2]]+sim.board.mines+sim.board.posts+sim.board.flags:
		if g.path(home,mark).is_empty():
			error="会堵住通往目标的唯一路线"
			break
	if error.is_empty():
		for u in sim.units:
			if not u.active or u.kind==2:continue
			if u.kind==4:
				if u.path.find(cell,u.index)>=0:
					error="云团正在经过，请把塔建在路边"
					break
				continue
			var here:=Traffic.anchor(u)
			if not g.legal(here,u.broad) or g.path(here,u.dest,u.broad).is_empty():
				error="会堵住正在执行的路线"
				break
	g.block(cell,false)
	g.revision=before
	return error

func validate(sim,c:Dictionary,pending:Array)->String:
	var team:int=c.team
	var budget:Dictionary
	if c.action=="build":
		if c.item not in R.SITES:return "请选择建筑"
		if c.item=="tower" and sim.mode==R.Modes.Id.TRANSPORT:return "建材运输没有对手，无需防御塔"
		if c.ids.size()!=1 or not sim.working(c.ids[0],team,"worker"):return "需要可以行动的工程队员"
		budget=projection(sim,team,pending)
		for other in pending:
			if other.action!="build":continue
			if other.ids==c.ids:return "这名工程队员已有施工指令，请先执行或撤销"
			if sim.grid.xy(c.target).distance_to(sim.grid.xy(other.target))<2:return "这里已有建造计划"
		if budget.sites>=R.BUILDINGS:return "附属建筑已达 8 座上限"
		var check_site:=site_error(sim,team,c.target)
		if not check_site.is_empty():return check_site
		var worker:Dictionary=sim.units[c.ids[0]]
		if sim.approach(worker,c.target,1)<0:return "工程队员无法到达工地"
	else:
		if c.ids.size()!=1 or not _provider(sim,team,c.ids[0]):return "请选择己方建筑"
		var base:Dictionary=sim.units[c.ids[0]]
		if c.action=="cancel":
			for other in pending:
				if other.action=="cancel" and other.ids==c.ids:return "请先执行上次取消"
			if base.left>0 and c.target==-1:return ""
			if c.target<0 or c.target>=base.queue.size():return "队列已更新"
			return ""
		if base.left>0:return "建筑正在施工"
		if c.action=="rally":
			if base.design not in ["hq","factory"]:return "只有生产建筑能设置集结点"
			if sim.grid.path(sim.board.gates[team],c.target).is_empty():return "集结点不可达"
			return ""
		if c.item not in R.options(base.design,sim.snap.rosters[team]):return "这里不能生产该单位"
		budget=projection(sim,team,pending,base.id)
		if budget.slots>=R.QUEUE:return "生产队列已满，最多 5 项"
		if budget.population>=R.MOBILES:return "人口已满，含生产中最多 16 个单位"
		if c.item in ["heavy","medium","custom"] and sim.snap.rosters[team][c.item].width==3:
			if exit_cell(sim,base,true,false)<0:return "附近没有三格宽的车辆出口"
	if cost(sim,c)>budget.bricks:return "积木不足，请让工程队员采集或占领补给站"
	return ""

func _pay(team:int,amount:int):
	stock[team]-=amount
	spent[team]+=amount

func execute(sim,c:Dictionary):
	var team:int=c.team
	var u:Dictionary=sim.units[c.ids[0]]
	var price:=cost(sim,c)
	_pay(team,price)
	match c.action:
		"build":
			var site:Dictionary=sim.spawn(team,c.item,c.target)
			site.left=R.TIME[c.item]
			site.state="施工中"
			sim.grid.block(c.target,true)
			sim.assign(u,"repair",site.id)
			sim.report(team,"开始建造"+R.NAMES[c.item],c.target)
		"train":
			u.queue.append({"design":c.item,"left":R.TIME[c.item],"cost":price})
		"cancel":
			_pay(team,-_refund(u,c.target))
			if c.target==-1:
				remove(sim,u)
			else:
				u.queue.pop_at(c.target)
				if u.queue.is_empty():u.state="就绪"
		"rally":u.rally=c.target

func remove(sim,building:Dictionary):
	if not building.active or building.design=="hq":return
	for job in building.queue:_pay(building.team,-int(job.cost))
	building.queue.clear()
	building.active=false
	sim.grid.block(building.origin,false)

static func exit_cell(sim,base:Dictionary,broad:bool,empty:=true)->int:
	var grid=sim.grid
	for cell in grid.around(base.origin,3):
		if cell in sim.board.marks or not grid.legal(cell,broad):continue
		if empty and sim.traffic.owners.has(cell):continue
		if grid.path(sim.board.gates[base.team],cell).is_empty():continue
		if broad:
			var clear:=true
			if empty:
				for near in grid.around(cell,1):
					if sim.traffic.owners.has(near):clear=false
			if not clear:continue
		return cell
	return -1

func _produce(sim,base:Dictionary):
	if base.queue.is_empty():return
	var job:Dictionary=base.queue.front()
	job.left=maxi(0,int(job.left)-1)
	if job.left>0 or (base.state=="出口堵塞" and sim.ticks%10!=0):return
	var cell:=exit_cell(sim,base,sim.snap.rosters[base.team][job.design].width==3)
	if cell<0:
		base.state="出口堵塞"
		return
	base.queue.pop_front()
	var unit:Dictionary=sim.spawn(base.team,job.design,cell)
	made[base.team]+=1
	base.state="就绪"
	sim.traffic.owners[cell]=unit.id
	if base.rally>=0:sim.assign(unit,"move",base.rally)
	else:sim.default_job(unit)
	sim.report(base.team,R.NAMES[unit.design]+"已就绪",cell)

func _support(sim,base:Dictionary):
	var team:int=base.team
	if base.design=="hq":
		if not sim.units.any(func(u):return u.team==team and u.active and u.design=="worker"):
			if count(sim,team,false,true)<R.MOBILES and sim.ticks>=_reinforce[team]:
				base.queue.push_front({"design":"worker","left":60,"cost":0})
				_reinforce[team]=sim.ticks+300
		# One recycled brick per five seconds keeps a damaged economy viable.
		if sim.ticks%50==0:add(team,1)
	if base.design not in ["hq","station"] or sim.ticks%10:return
	for u in sim.units:
		if not can_restore(u,team) or u.kind==2:continue
		if u.pos.distance_to(base.pos)>(5 if base.design=="station" else 3):continue
		if sim.ticks-u.damage_tick>=20:
			service(u)
			return

static func can_restore(u:Dictionary,team:int)->bool:
	return u.team==team and u.active and u.kind!=4 and u.repair==0 and u.hp<u.max_hp and u.left==0

func service(u:Dictionary):
	Health._halt(u,Health.SERVICE,false)
	fixed[u.team]+=1

func assist(sim,worker:Dictionary,target:Dictionary):
	if target.left>0:
		if target.last_work==sim.ticks:return
		target.last_work=sim.ticks
		target.left-=1
		if target.left==0:
			built[target.team]+=1
			target.state="就绪"
			sim.report(target.team,R.NAMES[target.design]+"建造完成",target.origin)
	elif can_restore(target,worker.team):service(target)

func advance(sim):
	# Snapshot the count: a just-spawned unit must not get a second turn.
	for i in sim.units.size():
		var u:Dictionary=sim.units[i]
		if not u.active or u.kind!=2 or u.left>0 or u.repair>0:continue
		_produce(sim,u)
		_support(sim,u)

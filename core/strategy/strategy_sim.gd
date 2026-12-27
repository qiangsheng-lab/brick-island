extends "res://core/simulation/world_sim.gd"
## Strategy matches reuse the terrain, physics and fixed tick of WorldSim.
## They own separate rules, teams, economy and an immutable starting board.
const R=preload("res://core/strategy/roster.gd")
const Orders=preload("res://core/strategy/command_log.gd")
const Roads=preload("res://core/strategy/routes.gd")
const Traffic=preload("res://core/strategy/traffic.gd")
const Economy=preload("res://core/strategy/economy.gd")
const Duties=preload("res://core/strategy/duties.gd")
const Fire=preload("res://core/strategy/fire_control.gd")
const Front=preload("res://core/strategy/fronts.gd")
const Opponent=preload("res://core/strategy/opponent.gd")
const VERSION:=1
const DIFFICULTY:=["新手","标准","挑战"]

var grid:=Roads.new()
var traffic:=Traffic.new()
var economy:=Economy.new()
var logbook:=Orders.new()
var owners:=[]
var control:=[]
var post_owners:=[]
var post_control:=[]
var alerts:=[]
var casualties:=[0,0]
var controlled:=[0,0]
var victory_sites:=[0,0]
var convoys:=[0,0]
var next_cargo:=[0,0]
var has_enemy:=false
var level:=0
var playback:=false
var front:=Front.new()
var opponent:Opponent

static func snapshot(arena:Dictionary,difficulty:int,personal:Dictionary={})->Dictionary:
	var type:=int(arena.mode)
	var target:=10
	if type==Modes.Id.CAPTURE:target=480*arena.flags.size()
	if type==Modes.Id.TRANSPORT:target=3
	return {"strategy_version":VERSION,"seed":7021,"map":arena.duplicate(true),"integrity":1,
		"level":clampi(difficulty,0,2),"solid_scenery":true,
		"rosters":[R.catalogue(0,personal),R.catalogue(1)],
		"rules":{"goal":target,"time":Front.TIME,"wave":55}}

func start(starting:Dictionary,read_only:=false):
	# Array membership and dictionary keys in Godot are type-sensitive.
	# A JSON float in marks could otherwise let a unit spawn inside its HQ.
	if read_only:
		starting=starting.duplicate(true)
		for key in ["marks","posts","mines","flags","tiles","gates"]:
			starting.map[key]=starting.map[key].map(func(v):return int(v))
		for i in 2:starting.map.spawns[i]=starting.map.spawns[i].map(func(v):return int(v))
	super.start(starting)
	playback=read_only
	grid.init(board)
	grid.reserve_bases()
	traffic.setup(grid)
	economy=Economy.new()
	logbook.begin(snap,playback)
	has_enemy=mode in [Modes.Id.CAPTURE,Modes.Id.CRYSTAL,Modes.Id.FREE]
	opponent=Opponent.new() if has_enemy and not playback else null
	front=Front.new()
	front.begin(self)
	level=clampi(int(snap.level),0,2)
	owners=[]
	control=[]
	for id in board.flags:
		owners.append(-1)
		control.append(0)
	post_owners=[-1,-1]
	post_control=[0,0]
	casualties=[0,0]
	controlled=[0,0]
	victory_sites=[0,0]
	convoys=[0,0]
	next_cargo=[0,0]
	alerts=[]
	events=[]
	for team in (2 if has_enemy else 1):
		var hq:=spawn(team,"hq",board.marks[team])
		economy.headquarters[team]=hq.id
		var initial:=["worker","worker","truck","light"]
		for slot in initial.size():
			default_job(spawn(team,initial[slot],board.spawns[team][slot]))
	traffic.refresh(units)
	report(0,"工程队开始采集，选择建造发展基地",board.marks[0])

func _loadout(_team:int,_kind:int,src:Dictionary)->Array[String]:
	var result:Array[String]=[]
	if mode==Modes.Id.TRANSPORT:return result
	for gun in src.guns:result.append(str(gun))
	if src.name=="tower":result.append("bubble_cannon")
	return result

func spawn(team:int,design:String,cell:int,strong:=false)->Dictionary:
	var source:Dictionary=snap.rosters[team][design]
	add_unit(team,R.KIND[design],cell,0,strong,design)
	var u:Dictionary=units.back()
	Traffic.prepare(u,source.width==3)
	u.serial=u.id+1
	u.unit_name=R.NAMES[design]
	# Storms keep their crown after discharging. Later waves also grant
	# ordinary clouds extra health, so max_hp alone cannot identify them.
	if design=="cloud":u.storm=strong
	u.tank=bool(source.tank)
	u.ore=0
	u.left=0
	u.last_work=-1
	u.queue=[]
	u.rally=-1
	u.lock_id=-1
	u.engaged=false
	u.delay=0
	u.warn_at=0
	u.retry=0
	u.state="就绪" if u.kind==2 else "待命"
	if R.SPEED.has(design):u.speed=R.SPEED[design]
	if design=="custom":u.speed=clampf(u.speed,.1,6.0)
	if R.HEALTH.has(design) and integrity.enabled:
		u.max_hp=R.HEALTH[design]
		u.hp=u.max_hp
	if design=="heavy":u.armor+=4
	if design=="light":u.armor=maxi(u.armor-2,0)
	u.base_armor=u.armor
	return u

func report(team:int,caption:String,cell:int):
	if team!=0:return
	note_at(caption,pos(cell))
	alerts.append({"tick":ticks,"text":caption,"cell":cell})
	if alerts.size()>200:alerts.pop_front()

func working(id:int,team:int,design:="")->bool:
	if id<0 or id>=units.size():return false
	var u:Dictionary=units[id]
	return u.active and u.team==team and u.repair==0 and (design.is_empty() or u.design==design)

func default_job(u:Dictionary):
	if u.design=="worker":assign(u,"harvest",board.mines[u.team])
	elif u.design=="truck" and mode in [Modes.Id.CRYSTAL,Modes.Id.TRANSPORT]:assign(u,"deliver",board.marks[2])
	else:assign(u,"guard",traffic.anchor(u))

func assign(u:Dictionary,action:String,target:int,append:=false):
	if append and u.jobs.size()==1 and u.jobs[0].action=="guard":append=false
	if not append:
		traffic.stop(u)
		u.jobs.clear()
		u.lock_id=-1
		u.delay=0
		u.retry=0
	u.jobs.append({"action":action,"target":target})

func approach(u:Dictionary,cell:int,radius:=2)->int:
	var at:=Traffic.anchor(u)
	var best:=-1
	var dist:=INF
	for dest in grid.around(cell,radius):
		if not grid.legal(dest,u.broad):continue
		if traffic.owners.get(dest,u.id)!=u.id:continue
		var distance:=grid.xy(dest).distance_squared_to(grid.xy(at))
		if distance<dist and not grid.path(at,dest,u.broad).is_empty():
			dist=distance
			best=dest
	return best

func issue(action:String,ids:Array,target:=-1,item:="",append:=false,form:="column",team:=0)->String:
	return logbook.submit(self,Orders.order(team,action,ids,target,item,append,form))

func validate_order(c:Dictionary,pending:Array)->String:
	if c.team==1 and not has_enemy:return "此关没有红方基地"
	if c.action=="skill":
		if not board.has("battlefield") or c.team!=0 or c.target not in [0,1]:return "此战法不可用"
		if front.used>=0 or pending.any(func(cmd):return cmd.action=="skill"):return "每局只能发动一次战法"
		return ""
	if c.action in ["build","train","cancel","rally"]:return economy.validate(self,c,pending)
	if c.action=="service":
		if pending.any(func(cmd):return cmd.action=="service" and cmd.ids==c.ids):return "已经安排维修"
		if c.ids.size()!=1 or not working(c.ids[0],c.team) or not Economy.can_restore(units[c.ids[0]],c.team):
			return "无需维修或正在恢复"
		return ""
	return Duties.plan(self,c,pending).get("error","")

func execute_order(c:Dictionary):
	if c.action in ["build","train","cancel","rally"]:economy.execute(self,c)
	elif c.action=="skill":front.issue(self,c.target)
	elif c.action=="service":economy.service(units[c.ids[0]])
	else:
		var planned:=Duties.plan(self,c,[])
		if planned.has("error"):return
		for id in planned:
			assign(units[id],c.action,planned[id],c.append)
		if c.team==0:report(0,"%s · %d 个单位"%[Orders.CAPTIONS[c.action],planned.size()],traffic.anchor(units[planned.keys().front()]))

func step():
	if finished():return
	ticks+=1
	shots.clear()
	traffic.refresh(units)
	front.before(self)
	if opponent!=null:opponent.think(self)
	logbook.advance(self)
	integrity.advance(self)
	economy.advance(self)
	Fire.advance(self)
	for u in units:
		if not u.active or u.repair>0 or u.kind in [2,4]:continue
		if u.offline or u.move_factor<=0:
			u.state="需要抢修"
			continue
		Duties.tick(self,u)
		if not u.engaged or u.crossing:
			var normal:float=u.speed
			u.speed=normal*front.multiplier(self,u.team)
			traffic.move(self,u)
			u.speed=normal
	front.after(self)
	if playback and not finished() and ticks>=int(snap.get("end_tick",2147483647)):
		end_practice()

func end_practice():
	if finished():return
	# Unissued plans are never paid for, displayed on the report, or saved.
	logbook.pending.clear()
	snap.end_tick=ticks
	outcome=Outcome.DRAW
	result="演练结束" if mode==Modes.Id.FREE else "本局中止"
	note(result)

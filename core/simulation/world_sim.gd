extends RefCounted

const Modes = preload("res://core/simulation/game_modes.gd")
const Weapons = preload("res://core/weapons/weapons.gd")
const Integrity = preload("res://core/simulation/integrity.gd")
const SHIELD = "shield_emitter"
const TOWER_RANGE_SQUARED := 15.0

# A tile id stores terrain in the lower digit (base 20), then its elevation.
# Save only primitive JSON values. The scene, A* grids and actors are reconstructed.
const MODES = Modes.TITLES
const BRUSHES = ["水域", "草坪", "沙滩", "道路", "雪地", "泥地", "木桥", "花丛", "松树", "山石", "城墙", "房屋", "路灯", "拱门", "沙漠塔"]
const WEATHER = ["晴天", "黄昏", "夜晚", "雨天", "雪天", "雾天"]
const UNITS = ["运输车", "小队员", "泡泡塔", "机器人"]
const STEP = 0.1
const DEFAULT_FIELD := 64
const QUICK_FIELD := 32
const EXPEDITION_FIELD := 128
const FIELD_SIZES := [QUICK_FIELD,DEFAULT_FIELD,EXPEDITION_FIELD]
const FIELD_NAMES := {QUICK_FIELD:"快速局",DEFAULT_FIELD:"大地图",EXPEDITION_FIELD:"远征"}
const BUILDING = 15
const SHALLOW = 16
const GRAVEL = 17
const ICE = 18
const HUES = ["2590ff", "ff6657"]

static func field_size(options: Dictionary) -> int:
	# Saved work and replays always keep their own tile indices.
	var n=options.get("field_size")
	# JSON stores numeric preferences as floats. Array membership is
	# type-sensitive, while a numeric comparison accepts 128.0 but not 128.1.
	if n is int or n is float:
		for side:int in FIELD_SIZES:
			if n==side:return side
	return DEFAULT_FIELD

static func create_map(n:int = 32, blank:bool = false) -> Dictionary:
	var tiles := []
	var c := n >> 1
	var q := n >> 3
	var marks := [n*c+q+1,n*c+n-q-2,n*c+c]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4729
	for z in n:
		for x in n:
			var dx := absf(x-c+0.5)
			var dz := absf(z-c+0.5)
			var k := 1
			if not blank:
				var stream := absf(x-c+0.5 + sin(z*TAU/n)*1.45)
				var coast := maxf(dx,dz) + 0.34*maxf(0.0,dx+dz-n*0.66) + sin(x*1.9+z*1.2)*0.52
				if stream < n*0.094 or coast > n*0.445: k = 0
				elif stream < n*0.12 or coast > n*0.405: k = 2
				elif dz > n*0.17 and dx > n*0.16 and dx < n*0.32 and dz < n*0.31:
					k = 21
					if dx > n*0.184 and dx < n*0.293 and dz > n*0.19 and dz < n*0.28:
						k = 49 if rng.randf()<0.42 else 44
				if k%20 == 1:
					var r := rng.randf()
					if r < 0.092: k += 7
					elif r < 0.15: k += 6
				if dz <= 0.51 and dx < n*0.402:
					k = 6 if stream < n*0.12 else 3
				if dx*dx+dz*dz < n*n*0.0087:
					k = 1 if dx*dx+dz*dz < n*n*0.005 else 2
				if dz<1.6 and absf(dx-(c-q-1.5))<1.6: k = 3
				if (z == c-q or z == c+q) and dx<=n*0.237:
					k = 6 if stream<n*0.12 else 3
				for col in [q+2,n-q-3]:
					if (x==col or z==c-q or z==c+q) and (x-col)*(c-col) >= 0 and absi(x-col)<=q and absi(z-c)<=q: k=3
					if x==col and absi(z-c)<=q: k=3
					if absi(x-col)==1 and z-c==q+1: k = 11
					if absf(dx-n*0.239)<0.5 and absi(z-c)==1: k=12
				if n >= 64 and k%20 in [8,7] and rng.randf()<0.74: k-=k%20-1
			tiles.append(k)
	var obj := {"n":n,"tiles":tiles,"marks":marks,"weather":0,"mode":Modes.Id.CRYSTAL,"units":[],"sites":{},"blueprints":{},"name":"空白草原" if blank else "双岛争夺赛"}
	for t in 2:
		for j in 2:
			var id = marks[t]+(3 if t==0 else -3) - 2*n*j
			obj.tiles[id]=3
			obj.units.append([t,j,id])
	# Leave room for the starter's wide tracks. The original 32-cell
	# layout also placed its bubble towers directly on the roadside lamps.
	for t in 2:
		var direction:=1 if t==0 else -1
		var vehicle:int=marks[t]+3*direction
		for z in range(-1,2):
			for x in range(-1,2):
				var near:=vehicle+z*n+x
				if obj.tiles[near] in [8,12]:obj.tiles[near]=1
		var tower:=vehicle+direction*(2*n+2)
		obj.tiles[tower]=1
		obj.units.append([t,2,tower])
	return obj

# Side-by-side trails cross the same terrain bands. A deep channel keeps
# the foot path and the driving lane separate until the crystal landing.
static func create_course() -> Dictionary:
	var course:=create_map(32,true)
	course.name="涉水试车场"
	course.mode=Modes.Id.FREE
	course.marks=[16*32+2,12*32+2,16*32+29]
	course.units=[[0,0,16*32+5],[1,1,12*32+5]]
	for z in 32:
		for x in 32:
			var k:=0
			if z==14 and x>=27 and x<=30:
				k=6
			elif x>0 and x<31 and z>=11 and z<=17 and (z!=14 or x<5):
				if x<=6:k=3
				elif x<=10:k=2
				elif x<=13:k=5
				elif x<=17:k=SHALLOW
				elif x<=21:k=4
				elif x<=26:k=1
				else:k=3
			# Small scenic islands sit away from the tracks and do not
			# let route finding bypass the soft or flooded stretches.
			elif absi(z-14)>5:
				var island:=Vector2(x,absi(z-14))
				var meadow:=island.distance_to(Vector2(7,10))
				var summit:=island.distance_to(Vector2(22,10))
				if meadow<4.3:
					k=2 if meadow>3.3 else (7 if (x+z)%3==0 else 1)
				elif summit<5.0:
					k=4 if summit>3.5 else (49 if (x+z)%4==0 else 24)
			course.tiles[z*32+x]=k
	return course

static func y(tile:int) -> float:
	if tile==SHALLOW:return -.125
	if tile%20==ICE:return 0.0
	return -0.17 if tile == 0 else (0.08 if tile == 6 else floorf(tile/20.0)*0.72)

static func passable(tile:int) -> bool:
	return tile%20 in [1,2,3,4,5,6,7,13,SHALLOW,GRAVEL,ICE]

var integrity:=Integrity.new()

func can_service(i:int)->bool:
	return integrity.can_service(self,i)

func service(i:int)->bool:
	return integrity.service(self,i)

var snap: Dictionary
var board: Dictionary
var rules: Dictionary
var n: int
var mode: int
var nav := AStarGrid2D.new()
var units: Array = []
var score := [0,0]
var ticks := 0
# Replays recompute the outcome from the starting snapshot. Neither these codes
# nor the translated event captions are required in old saves.
enum Outcome {
	RUNNING, BLUE_WIN, RED_WIN, DRAW, DEFENDED, BREACHED, DEFENSE_TIMEOUT,
	BRIDGE_BUILT, TIMEOUT
}
const OUTCOME_TEXT := {
	Outcome.BLUE_WIN: "蓝队获胜",
	Outcome.RED_WIN: "红队获胜",
	Outcome.DRAW: "双方平局",
	Outcome.DEFENDED: "蓝队守城成功",
	Outcome.BREACHED: "云团闯关成功",
	Outcome.DEFENSE_TIMEOUT: "时间到了，云团胜利",
	Outcome.BRIDGE_BUILT: "桥梁竣工",
	Outcome.TIMEOUT: "时间到了，继续挑战",
}
var outcome := Outcome.RUNNING
var result := "" # Display text only. Never use it to decide progress or medals.
var events: Array = []
# A separate projection for the UI keeps v1 [tick, text] event rows intact.
var event_cells:Dictionary={}
# One tick of impact records, separate from the persistent event history.
var shots: Array = []
var _loadouts := {}
var _armed: Array[int] = []
var last_event := ""
var goal := 10
var time_limit := 480
var wave := 15
var waves_sent := 0
var next_wave := 1
var weather := 0
var stalled := 0
var paused_units := 0
var _paths := {}
var _seed_roll := RandomNumberGenerator.new()
var _schedule := []
var _bonuses := 0

func start(starting: Dictionary,legacy_paths:=false):
	snap = starting
	board = snap.map
	rules = snap.rules
	n = int(board.n)
	mode = int(board.mode)
	integrity.begin(snap,mode)
	weather = int(board.weather)
	units = []
	ticks = 0
	outcome = Outcome.RUNNING
	result = ""
	last_event = ""
	score = [0,0]
	goal = maxi(1, int(rules.goal))
	time_limit = maxi(1, int(rules.time))
	wave = maxi(1, int(rules.wave))
	if mode==Modes.Id.TRANSPORT: goal = mini(goal,3)
	waves_sent = 0
	next_wave = 1
	stalled = 0
	paused_units = 0
	events = []
	event_cells.clear()
	shots = []
	_loadouts.clear()
	_armed.clear()
	_paths.clear()
	_seed_roll.seed = int(starting.get("seed",681))
	_schedule = rules.get("events",[]).duplicate(true)
	_bonuses=0
	nav = AStarGrid2D.new()
	nav.region = Rect2i(0,0,n,n)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	for i in board.tiles.size():
		var terrain := int(board.tiles[i])%20
		# Earlier replays treated trees and lampposts as traversable.
		if not passable(terrain) and not (legacy_paths and terrain in [8,12]): nav.set_point_solid(xy(i))
		elif terrain==SHALLOW: nav.set_point_weight_scale(xy(i),1.8)
		elif terrain==GRAVEL: nav.set_point_weight_scale(xy(i),1.25)
		elif terrain==ICE: nav.set_point_weight_scale(xy(i),1.65)
		elif terrain in [5,8,4,2]: nav.set_point_weight_scale(xy(i), 2.2 if terrain in [5,8] else 1.4)
		elif not (terrain in [3,6]): nav.set_point_weight_scale(xy(i), 1.15)
	for u in board.units:
		if mode==Modes.Id.DEFENSE and (int(u[0])==1 or int(u[1])!=2): continue
		if mode==Modes.Id.TRANSPORT and int(u[0])!=0: continue
		add_unit(int(u[0]),int(u[1]),int(u[2]))
	if stalled>0: note("有 %d 个单位找不到路，检查道路和桥梁" % stalled)
	elif paused_units>0: note("有 %d 个单位动力不足，请检查拼装或程序" % paused_units)
	elif mode==Modes.Id.DEFENSE: note("保护蓝色城堡，别让云团闯入")
	else: note("小队已出发")

func xy(i:int) -> Vector2i:
	return Vector2i(i%n, floori(float(i)/n))

func pos(i:int) -> Vector3:
	var a := xy(i)
	return Vector3(a.x,y(int(board.tiles[i])),a.y)

func shortest(a:int,b:int) -> Array:
	var token := a*n*n+b
	if not _paths.has(token):
		var p := []
		for q in nav.get_id_path(xy(a),xy(b)): p.append(q.x+q.y*n)
		_paths[token] = p
	return _paths[token]

func route_turn(preference:int) -> int:
	return (n>>1) + n*((n>>1) + (-1 if preference==1 else 1)*(n>>3))

func route(a:int,b:int,preference:int) -> Array:
	if preference==0: return shortest(a,b)
	var k := route_turn(preference)
	if nav.is_point_solid(xy(k)): return shortest(a,b)
	var pa := shortest(a,k)
	var pb := shortest(k,b)
	if pa.is_empty() or pb.is_empty(): return shortest(a,b)
	return pa+pb.slice(1)

static func source_for(snapshot:Dictionary,team:int,design:="")->Dictionary:
	if not design.is_empty():return snapshot.rosters[team][design]
	return snapshot.teams[team] if snapshot.has("teams") else snapshot

func add_unit(team:int,kind:int,origin:int,preference:int=-1,strong:=false,design:=""):
	var home := int(board.marks[team])
	var target := int(board.marks[2 if mode!=Modes.Id.DEFENSE else 0])
	# The map program owns the clock, objectives and events. Each team's
	# archived work supplies its own drivetrain, rider and movement program.
	var source:=source_for(snap,team,design)
	var ctrl:Dictionary = source.rules
	var role:String = source.get("actor",{}).get("role","工程师")
	var pace := float(ctrl.pace)
	var speed := [3.2,2.1,0.0,2.6,1.8][kind] as float
	if kind==0: speed *= maxf(0,float(source.stats.speed)) * (absf(float(ctrl.left))+absf(float(ctrl.right)))*0.5
	if kind!=4:
		speed*=pace
		if role=="指挥官": speed*=1.08
		if kind==0 and role=="驾驶员": speed*=1.15
		if kind==1 and role=="建筑师" and mode==Modes.Id.TRANSPORT: speed*=1.30
	if preference==-1: preference = int(ctrl.route)
	var path := []
	var back := []
	if kind!=2 and design.is_empty():
		path = route(origin,target,preference)
		if not (mode in [Modes.Id.CAPTURE, Modes.Id.DEFENSE]):
			back = route(home,target,preference)
			if back.is_empty(): path=[]
		if path.is_empty(): stalled+=1
		elif speed<=0.01: paused_units+=1
	var u := {"kind":kind,"team":team,"pos":pos(origin),"speed":speed,"path":path,"back":back,"index":0,"load":false,"wait":0,"cool":0,"active":true,"hold":false,"yaw":0.0,"glow":0,"delivered":0,"state":"待命","origin":origin}
	u.role=role
	u.preference=preference
	u.gear=source.get("actor",{}).get("gear","")
	u.grip=maxf(0.25,float(source.stats.grip)) if kind==0 else 1.0
	u.action=ctrl.get("action","挥手")
	u.id=units.size()
	if not design.is_empty():
		u.design=design
		u.kit_id=str(team)+"/"+design
	u.weapons=_loadout(team,kind,source)
	u.aim=int(ctrl.get("aim",0))
	u.weapon_cool={}
	for key in u.weapons:u.weapon_cool[key]=0
	if not u.weapons.is_empty():_armed.append(u.id)
	u.shots=0
	u.blocks=0
	u.chill=0
	u.slow=0.0
	u.effects={}
	integrity.equip(u,source,strong)
	if path.is_empty() and kind!=2: u.state="道路中断"
	elif speed<=0.01 and kind!=2: u.state="没有动力"
	units.append(u)

func _loadout(team:int,kind:int,source:Dictionary) -> Array[String]:
	# The same team blueprint can supply many vehicles or defence towers.
	# Keep cooldowns on individual units, never in the replay snapshot.
	if mode==Modes.Id.TRANSPORT or kind!=(2 if mode==Modes.Id.DEFENSE else 0):return []
	if not _loadouts.has(team):
		var keys:=Weapons.equipped(source.get("parts",[]))
		_loadouts[team]=Weapons.active(keys,int(source.rules.get("weapon",0)),mode)
	return _loadouts[team].duplicate()

func note(msg:String):
	events.append([ticks,msg])
	last_event = msg

func note_at(msg:String,where:Vector3):
	note(msg)
	event_cells[events.size()-1]=clampi(roundi(where.z),0,n-1)*n+clampi(roundi(where.x),0,n-1)

func remaining() -> int:
	return maxi(0, time_limit - floori(ticks*STEP))

func finished() -> bool:
	return outcome != Outcome.RUNNING

func _finish(code: Outcome):
	outcome = code
	result = OUTCOME_TEXT[code]
	note(result)

func _score_outcome() -> Outcome:
	if score[0] == score[1]: return Outcome.DRAW
	return Outcome.BLUE_WIN if score[0] > score[1] else Outcome.RED_WIN

func step():
	if finished(): return
	ticks+=1
	shots=[]
	trigger_events()
	var hold := [0,0]
	if mode==Modes.Id.DEFENSE and ticks>=next_wave and waves_sent<goal:
		waves_sent+=1
		note_at("第 %d 波云团抵达" % waves_sent,pos(board.marks[1]))
		for j in mini(3+waves_sent,8):
			var path := _seed_roll.randi_range(0,2)
			add_unit(1,4,int(board.marks[1]),path,waves_sent>=2 and j==0)
			units.back().wait = j*6
			units.back().speed *= 1.0+waves_sent*0.042
		next_wave=ticks+wave*10
	integrity.advance(self)
	if mode==Modes.Id.DEFENSE:integrity.storms(self)
	if not _armed.is_empty():_weapon_step()
	integrity.resolve(self)
	var clouds := 0
	for u in units:
		if not u.active: continue
		if u.glow>0: u.glow-=1
		if u.kind==0:u.old_pos=u.pos
		if u.repair>0:continue
		if int(u.kind)==2:
			tower(u)
			continue
		if u.kind==4: clouds+=1
		if u.wait>0:
			u.wait-=1
			continue
		if u.hold:
			hold[u.team]+=1
			continue
		if u.path.is_empty() or u.speed<=0.01: continue
		move_unit(u)
	integrity.collisions(self)
	if mode==Modes.Id.CAPTURE and ticks%10==0:
		for side in 2: score[side]+=hold[side]
	if mode==Modes.Id.DEFENSE:
		if score[1]>=5: _finish(Outcome.BREACHED)
		elif waves_sent==goal and clouds==0: _finish(Outcome.DEFENDED)
		elif ticks>=time_limit*10: _finish(Outcome.DEFENSE_TIMEOUT)
	elif mode==Modes.Id.TRANSPORT:
		if score[0]>=goal: _finish(Outcome.BRIDGE_BUILT)
		elif ticks>=time_limit*10: _finish(Outcome.TIMEOUT)
	elif mode!=Modes.Id.FREE and (maxi(score[0],score[1])>=goal or ticks>=time_limit*10):
		_finish(_score_outcome())

func trigger_events():
	for e in _schedule.duplicate():
		var reached:bool = (ticks >= int(e.n)*10) if e.when=="time" else (score[0]+score[1]>=int(e.n))
		if not reached: continue
		_schedule.erase(e)
		match str(e.action):
			"rain","sun","snow":
				weather = {"rain":3,"sun":0,"snow":4}[e.action]
				note("关卡程序 · "+WEATHER[weather])
			"blue","red":
				if _bonuses>=12: continue
				var team := 0 if e.action=="blue" else 1
				var kind := 1
				if mode==Modes.Id.DEFENSE: kind=2 if team==0 else 4
				add_unit(team,kind,int(board.marks[team]))
				_bonuses+=1
				note_at("关卡程序 · "+("蓝队" if team==0 else "红队")+"增援",pos(board.marks[team]))
			"bonus_blue","bonus_red":
				var team := 0 if e.action=="bonus_blue" else 1
				score[team]+=1
				note("关卡程序 · "+("蓝队" if team==0 else "红队")+"加分")

func _weapon_step():
	# Resolve all launchers at the same pre-movement positions. Vehicle
	# damage is applied after this phase, before movement. The strongest live slowdown wins; never multiply.
	# Avoid rescanning hundreds of retired clouds for each defence tower.
	var opponents:=[[],[]]
	for u in units:
		if not u.active:continue
		if u.kind!=2 and u.wait<=0 and not u.hold and Integrity.available(u,ticks):opponents[1-u.team].append(u)
		if u.slow<=0:continue
		u.slow=0.0
		for key in u.effects:
			u.effects[key]=maxi(0,u.effects[key]-1)
			if u.effects[key]>0:u.slow=maxf(u.slow,Weapons.SPECS[key].slow)
		u.chill=u.effects.get("frost_cannon",0)
	for i in _armed:
		var u:Dictionary=units[i]
		for key in u.weapons:
			if u.weapon_cool[key]>0:u.weapon_cool[key]-=1
	for i in _armed:
		var u:Dictionary=units[i]
		var possible:Array=opponents[u.team]
		if not u.active or u.offline or u.wait>0 or possible.is_empty():continue
		for key in u.weapons:
			if key==SHIELD or u.weapon_cool[key]>0 or key in u.disabled_weapons:continue
			var spec:Dictionary=Weapons.SPECS[key]
			var first:=_weapon_target(u,possible,spec.range)
			if first<0:continue
			var targets:=[first]
			if key=="pulse_cannon":
				while targets.size()<3:
					var extra:=_target(possible,units[first].pos,2.0,false,targets)
					if extra<0:break
					targets.append(extra)
			u.weapon_cool[key]=spec.cooldown
			u.shots+=1
			for j in targets:_hit(u,units[j],key)
			# Stagger a mixed battery instead of firing every piece at once.
			break

func _progress(u:Dictionary)->float:
	# Compare complete trips, then outbound/inbound legs, then fractional
	# progress on that leg. Routes may have different numbers of tiles.
	var leg:float=2*u.delivered+int(u.load)
	var steps:int=u.path.size()-1
	if steps<=0:return leg
	if u.index>=steps:return leg+1.0
	var a:=pos(u.path[u.index])
	var b:=pos(u.path[u.index+1])
	var fraction:float=a.distance_to(u.pos)/maxf(.001,a.distance_to(b))
	return leg+(u.index+fraction)/steps

func _weapon_target(u:Dictionary,possible:Array,radius:float)->int:
	return _target(possible,u.pos,radius,u.aim==1,[])

func _target(possible:Array,center:Vector3,radius:float,leading:bool,exclude:Array)->int:
	var best:=-1
	var best_dist:=INF
	var best_progress:=-1.0
	for other in possible:
		# A previous tower may already have collected this cloud this tick.
		if not other.active or other.id in exclude:continue
		var distance:=center.distance_squared_to(other.pos)
		if distance>radius*radius:continue
		var progress:=_progress(other) if leading else 0.0
		if progress>best_progress or (progress==best_progress and distance<best_dist):
			best=other.id
			best_progress=progress
			best_dist=distance
	return best

func _blocked(u:Dictionary,other:Dictionary,key:String)->bool:
	var blocked:bool=other.weapon_cool.get(SHIELD,-1)==0 and SHIELD not in other.disabled_weapons
	if blocked:
		other.blocks+=1
		other.weapon_cool[SHIELD]=Weapons.SPECS[SHIELD].cooldown
	if blocked or key!="tower":
		shots.append({"source":u.id,"target":other.id,"kind":key,"blocked":blocked})
	return blocked

func _hit(u:Dictionary,other:Dictionary,key:String):
	if _blocked(u,other,key):return
	var spec:Dictionary=Weapons.SPECS[key]
	if mode==Modes.Id.DEFENSE:
		_hit_cloud(u,other,spec.damage,spec.name)
		u.state=spec.short+("命中" if other.active else "收集")
		if not other.active:return
	elif integrity.enabled:
		integrity.queue_hit(u,other,spec.damage,spec.name)
	var guarded:bool=other.gear=="能量盾" or (other.role=="守卫" and other.kind==1)
	other.effects[key]=ceili(spec.duration*.5) if guarded else spec.duration
	other.slow=maxf(other.slow,spec.slow)
	if key=="frost_cannon":other.chill=other.effects[key]

func _hit_cloud(u:Dictionary,cloud:Dictionary,damage:int,cause:="泡泡塔"):
	if integrity.enabled:
		integrity.impact(self,u,cloud,damage,cause)
	else:
		cloud.active=false
		u.delivered+=1
		score[0]+=1

func _tower_target(u:Dictionary)->int:
	for other in units:
		if not Integrity.available(other,ticks) or other.team==u.team or other.kind==2 or other.wait>0:continue
		if u.pos.distance_squared_to(other.pos)<=TOWER_RANGE_SQUARED:return other.id
	return -1

func tower(u:Dictionary):
	if u.cool>0:
		u.cool-=1
		return
	var i:=_tower_target(u)
	if i<0:return
	var other:Dictionary=units[i]
	u.cool=15 if mode==Modes.Id.DEFENSE else 32
	if _blocked(u,other,"tower"):
		u.hit_index=-1
		u.state="泡泡被挡"
		return
	u.hit_index=i
	u.glow=6
	if mode==Modes.Id.DEFENSE:
		_hit_cloud(u,other,Integrity.TOWER_HIT)
		u.state="泡泡命中" if other.active else "收集云团"
	else:
		u.delivered+=1
		u.state="泡泡减速"
		other.wait = 6 if other.gear=="能量盾" or (other.role=="守卫" and other.kind==1) else 12
		other.state="泡泡中"
		other.glow=10
		integrity.impact(self,u,other,Integrity.TOWER_HIT,"泡泡塔")

func move_unit(u:Dictionary):
	var step_left := float(u.speed) * STEP
	step_left*=(1.0-u.slow)*u.move_factor
	if u.kind==1 and u.role=="机器人" and u.load: step_left*=1.25
	while step_left>0:
		if u.index+1>=u.path.size():
			arrive(u)
			return
		var i := int(u.path[u.index+1])
		var target := pos(i)
		var delta:Vector3 = target-u.pos
		if delta.length()<0.001:
			u.index+=1
			continue
		var terrain := int(board.tiles[i])%20
		var factor := 1.0
		if u.kind!=4:
			var grip := float(u.grip)
			if terrain==SHALLOW: factor=clampf(.50*grip,.32,.72)
			elif terrain==GRAVEL: factor=clampf(.62+.2*grip,.66,.94)
			elif terrain==ICE: factor=clampf(.58*grip,.28,.76)
			elif terrain in [5,2,8,4] and not (u.role=="探险家" and u.kind==1): factor=clampf(0.64*grip,0.3,0.89)
			if weather==3 and terrain not in [3,6]: factor*=0.62
			if weather==4: factor*=0.84
			if delta.y>0.001: factor *= clampf(0.65*grip,0.25,1.0)
		var dist := delta.length()/factor
		u.yaw=atan2(delta.x,delta.z)
		u.state="慢行" if factor<0.8 else ("运回基地" if u.load else "前进")
		if u.slow>0:u.state="冰晶减速" if u.chill>0 else ("星环减速" if u.effects.get("pulse_cannon",0)>0 else "泡泡减速")
		if step_left>=dist:
			u.pos=target
			u.index+=1
			step_left-=dist
		else:
			u.pos+=delta.normalized()*step_left*factor
			return

func arrive(u:Dictionary):
	match mode:
		Modes.Id.CAPTURE:
			u.hold=true
			u.state="占领中"
		Modes.Id.DEFENSE:
			u.active=false
			score[1]+=1
			note_at("有云团进入了城堡",u.pos)
		_:
			if u.load:
				u.delivered+=1
				score[u.team]+=1
				note_at(("蓝队" if u.team==0 else "红队")+("送达建材" if mode==Modes.Id.TRANSPORT else "送达"+str(rules.get("cargo","水晶"))),u.pos)
			u.load=not u.load
			u.path = u.back.duplicate()
			if u.load: u.path.reverse()
			u.index=0
			u.wait=5 if u.role=="工程师" and u.kind==1 else 10
			u.state="装货" if u.load else "卸货"

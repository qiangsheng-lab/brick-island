extends "res://core/simulation/world_sim.gd"
## Three paired tank columns share the world's integer simulation clock.
## Only the initial roster and the player's timed inputs enter the replay.
const Fields=preload("res://core/maps/armor_fields.gd")
const Tank=preload("res://core/building/armor_blueprint.gd")
const VehiclePhysics=preload("res://core/physics/vehicle_physics.gd")
const LANES=["A 北线","B 中线","C 南线"]
const FORMS=["均衡纵队","重甲突击","轻装快攻"]
const GRADES=[
	{"speed":2.65,"plate":0,"reload":17,"power":34},
	{"speed":2.12,"plate":2,"reload":20,"power":36},
	{"speed":3.35,"plate":-1,"reload":14,"power":30}]
const GUN="pulse_cannon"
const REACH:=8.5
const DURATION:=50
const CHARGE:=120
const GOAL:=60
const LIMIT:=90
const GAP:=2.85
const BEACON_RADIUS:=4.6
var owners:=[-1,-1,-1]
var control:=[0,0,0]
var knockouts:=[0,0]
var occupied:=[0,0]
var pressure:=[0,0,0]
var active_lane:=[-1,-1]
var boost_until:=[0,0]
var ready_at:=[0,0]
var _next_order:=0
var _ai_due:=0
var marked:=-1
var _next_target:=0
var _columns:Array=[]

static func scenario(field:int,size:int,formation:int,rival:=-1,field_size:=DEFAULT_FIELD)->Dictionary:
	var arena:=Fields.create(field,field_size)
	var rows:=Fields.tracks(field_size)
	var teams:=[]
	for side in 2:
		var parts:=Tank.parts(side)
		var model:=VehiclePhysics.analyze(parts)
		var kit:=formation if side==0 else (field if rival<0 else rival)
		teams.append({"parts":parts,"actor":{},"formation":kit,
			"stats":{"speed":model.speed,"grip":model.grip,"power":model.power},
			"rules":{"pace":1.0,"route":0,"left":1.0,"right":1.0}})
		for lane in 3:
			for j in 2+size:
				var col:=(j+lane)%2
				var z:int=rows[2*lane+col]
				var pad:=Fields.launch(field_size,j>=2)
				var x:=pad if side==0 else field_size-1-pad
				arena.units.append([side,0,z*field_size+x])
	return {"map":arena,"teams":teams,"integrity":1,"seed":619+field*11+size,
		"rules":{"time":LIMIT,"goal":GOAL,"wave":15},"orders":[],"services":[],"targets":[]}

func start(starting:Dictionary,legacy_paths:=false):
	super.start(starting,legacy_paths)
	owners=[-1,-1,-1]
	control=[0,0,0]
	pressure=[0,0,0]
	knockouts=[0,0]
	occupied=[0,0]
	active_lane=[-1,-1]
	boost_until=[0,0]
	ready_at=[0,0]
	_next_order=0
	_ai_due=36
	marked=-1
	_next_target=0
	_columns=[]
	var rows:=Fields.tracks(n)
	for j in rows.size()*2:_columns.append([])
	for u in units:
		var spec:Dictionary=GRADES[int(snap.teams[u.team].formation)]
		var row:=roundi(u.pos.z)
		var file:=rows.find(row)
		assert(file>=0)
		u.lane=file/2
		u.column=file+u.team*rows.size()
		u.serial=u.id%(units.size()/2)+1
		u.tank=true
		u.respawn=false
		u.yaw=PI*.5 if u.team==0 else -PI*.5
		u.aim_yaw=u.yaw
		u.speed=spec.speed
		u.armor=maxi(0,u.armor+spec.plate)
		u.base_armor=u.armor
		u.max_hp=88+4*u.armor
		u.hp=u.max_hp
		u.power=spec.power
		u.reload_ticks=spec.reload
		u.weapon_cool[GUN]=0
		u.lock_id=-1
		u.state="编队就绪"
		u.path=[]
		var step_x:=1 if u.team==0 else -1
		for x in range(roundi(u.pos.x),n/2-1 if u.team==0 else n/2,step_x):
			u.path.append(row*n+x)
		u.back=[]
		_columns[u.column].append(u.id)
	note("蓝队出发，夺取三处信标")

func ready()->bool:
	return not finished() and ticks+1>=ready_at[0] and _next_order>=snap.orders.size()

func issue(lane:int)->bool:
	if lane<0 or lane>2 or not ready():return false
	snap.orders.append([ticks+1,lane])
	return true

func can_mark(id:int)->bool:
	return not finished() and _next_target==snap.targets.size() and id>=0 and id<units.size() and units[id].team==1 and units[id].repair==0

func designate(id:int)->bool:
	if not can_mark(id):return false
	snap.targets.append([ticks+1,id])
	return true

func _target_order():
	# A mark changes target selection only, never reach, cover or reload.
	while _next_target<snap.targets.size() and snap.targets[_next_target][0]<=ticks:
		var order:Array=snap.targets[_next_target]
		_next_target+=1
		var id:=int(order[1])
		if order[0]!=ticks or id<0 or id>=units.size() or units[id].team!=1 or units[id].repair!=0:continue
		marked=-1 if id==marked else id
		note("蓝队解除集火" if marked<0 else "蓝队优先集火红队坦克 %d"%units[id].serial)

func _command(side:int,lane:int):
	active_lane[side]=lane
	boost_until[side]=ticks+DURATION
	ready_at[side]=ticks+CHARGE
	note(("蓝队" if side==0 else "红队")+"加速突击 · "+LANES[lane])

func _orders():
	for side in 2:
		if ticks>=boost_until[side]:active_lane[side]=-1
	while _next_order<snap.orders.size() and snap.orders[_next_order][0]<=ticks:
		var order:Array=snap.orders[_next_order]
		_next_order+=1
		if order[0]==ticks and ticks>=ready_at[0] and int(order[1]) in [0,1,2]:
			_command(0,int(order[1]))
	if ticks>=_ai_due:
		# Prefer a contested lane which still has an active red column.
		var lane:=0
		var high:=-INF
		for j in 3:
			var value:=_seed_roll.randf()*18.0
			for u in units:
				if u.lane==j and u.team==1 and u.repair==0:value+=6
			if owners[j]==1:value-=24
			if pressure[j]<0:value-=8
			if value>high:
				high=value
				lane=j
		_command(1,lane)
		_ai_due=ready_at[1]+22

static func terrain_scale(tile:int)->float:
	match tile%20:
		SHALLOW:return .55
		GRAVEL:return .84
		ICE:return .65
		2,4:return .83
		5:return .66
	return 1.0

func _move():
	# Front to back in each column. The second tank can take the front
	# slot after a loss. A field repair blocks following tanks in its file.
	for column in _columns:
		if column.is_empty():continue
		var cap:=n*.5-2.0
		for id in column:
			var u:Dictionary=units[id]
			if u.respawn:continue
			var x:float=u.pos.x if u.team==0 else n-1-u.pos.x
			if u.repair==0:
				var tile:=int(board.tiles[roundi(u.pos.z)*n+roundi(u.pos.x)])%20
				var terrain:=terrain_scale(tile)
				var boost:float=1.30 if active_lane[u.team]==u.lane else 1.0
				var distance:float=minf(maxf(cap-x,0.0),u.speed*STEP*u.move_factor*terrain*boost)
				x+=distance
				u.pos.x=x if u.team==0 else n-1-x
				var left:=clampi(floori(u.pos.x),0,n-2)+roundi(u.pos.z)*n
				u.pos.y=lerpf(pos(left).y,pos(left+1).y,fposmod(u.pos.x,1.0))
				u.state="压阵" if distance<.001 else ("突击" if boost>1 else "推进")
			cap=x-GAP

func _sight(a:Vector3,b:Vector3)->bool:
	if a.z==b.z:return true
	var steps:=ceili(a.distance_to(b)*2.0)
	var prev:=-1
	for i in range(1,steps):
		var spot:=a.lerp(b,float(i)/steps)
		var index:=roundi(spot.z)*n+roundi(spot.x)
		if index==prev:continue
		prev=index
		var tile:=int(board.tiles[index])
		if tile%20 in [8,9,10,11,14] or y(tile)>spot.y+1.1:return false
	return true

func _enemy(u:Dictionary)->int:
	var target:=-1
	var best:=INF
	for enemy in units:
		if enemy.team==u.team or not Integrity.available(enemy,ticks):continue
		var d:float=u.pos.distance_squared_to(enemy.pos)
		if d>REACH*REACH:continue
		if u.team==0 and enemy.id==marked and _sight(u.pos,enemy.pos):return marked
		# Avoid needless turret swings. Covering adjacent lanes is possible
		# only if a ridge or tree does not interrupt the line of sight.
		if enemy.id==u.lock_id:d-=5
		if enemy.lane!=u.lane:d+=9
		if d>=best or not _sight(u.pos,enemy.pos):continue
		target=enemy.id
		best=d
	return target

func _volley():
	# Acquire and fire from a single world state before resolving damage.
	# A disabled tank still gets its last shot if it fired on the same tick.
	for u in units:
		if u.repair>0 or GUN in u.disabled_weapons:continue
		var bonus:int=int(active_lane[u.team]==u.lane and ticks%2==0)
		u.weapon_cool[GUN]=maxi(0,u.weapon_cool[GUN]-1-bonus)
		u.lock_id=_enemy(u)
		if u.lock_id<0:
			u.aim_yaw=rotate_toward(u.aim_yaw,u.yaw,.16)
			continue
		var other:Dictionary=units[u.lock_id]
		var delta:Vector3=other.pos-u.pos
		var aim:=atan2(delta.x,delta.z)
		u.aim_yaw=rotate_toward(u.aim_yaw,aim,.26)
		if u.weapon_cool[GUN]>0 or absf(angle_difference(u.aim_yaw,aim))>.12:continue
		var flank:=absf(delta.z)>absf(delta.x)
		shots.append({"source":u.id,"target":other.id,"kind":GUN,"blocked":false})
		u.shots+=1
		u.weapon_cool[GUN]=u.reload_ticks+_seed_roll.randi_range(-2,2)
		integrity.queue_hit(u,other,u.power+(4 if flank else 0),"主炮侧击" if flank else "坦克主炮")
	integrity.resolve(self)
	for u in units:
		if u.respawn or u.repair!=Integrity.RECOVERY:continue
		u.respawn=true
		u.state="回营重组"
		u.lock_id=-1
		knockouts[1-u.team]+=1
		score[1-u.team]+=1
		note_at(("红队" if u.team==0 else "蓝队")+"击退对手  +1",u.pos)

func _recover():
	# If the other vehicle is still leaving the launch pad, let it pass.
	var rear:=Fields.launch(n,true)
	for u in units:
		if not u.respawn or u.repair!=1:continue
		for id in _columns[u.column]:
			var ahead:Dictionary=units[id]
			if ahead.respawn:
				if ahead.id<u.id and ahead.repair==1:u.repair+=1
				continue
			var x:float=ahead.pos.x if u.team==0 else n-1-ahead.pos.x
			if x<rear+GAP:u.repair+=1
	integrity.advance(self)
	for u in units:
		# Two units with no guns left must not end in a permanent standoff.
		if u.repair==0 and GUN in u.disabled_weapons and ticks-u.damage_tick>=30:
			Integrity._halt(u,Integrity.SERVICE,false)
			note_at(Integrity._name(u)+"检修主炮",u.pos)
		if not u.respawn or u.repair>0:continue
		u.respawn=false
		u.pos=pos(roundi(u.pos.z)*n+(rear if u.team==0 else n-1-rear))
		u.aim_yaw=u.yaw
		u.weapon_cool[GUN]=0
		var col:Array=_columns[u.column]
		col.erase(u.id)
		col.append(u.id)

func at_beacon(u:Dictionary)->bool:
	return u.repair==0 and absf(u.pos.x-(n-1)*.5)<=BEACON_RADIUS

static func capture_delta(balance:int)->int:
	return clampi(balance,-2,2)*5

func _capture():
	pressure=[0,0,0]
	for u in units:
		if not at_beacon(u):continue
		pressure[u.lane]+=1 if u.team==0 else -1
		u.state="争夺信标"
	for j in 3:
		control[j]=clampi(control[j]+capture_delta(pressure[j]),-100,100)
		var old:int=owners[j]
		if control[j]>=100:owners[j]=0
		elif control[j]<=-100:owners[j]=1
		elif (old==0 and control[j]<=0) or (old==1 and control[j]>=0):owners[j]=-1
		if owners[j]!=old and owners[j]>=0:
			note_at(("蓝队" if owners[j]==0 else "红队")+"占领 "+LANES[j],Vector3(n/2,0,Fields.lanes(n)[j]))
		if ticks%10==0 and owners[j]>=0:
			score[owners[j]]+=1
			occupied[owners[j]]+=1

func step():
	if finished():return
	ticks+=1
	shots=[]
	_orders()
	_target_order()
	_recover()
	_move()
	_volley()
	if marked>=0 and units[marked].repair>0:marked=-1
	_capture()
	if maxi(score[0],score[1])>=goal or ticks>=time_limit*10:
		_finish(_score_outcome())

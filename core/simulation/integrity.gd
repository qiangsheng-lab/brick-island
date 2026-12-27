extends RefCounted
## All numbers here belong to a single simulation, never to a saved assembly.
## Snapshot replays use the same integer tenths of a second as WorldSim.
const Modes = preload("res://core/simulation/game_modes.gd")
const B=preload("res://core/building/part_catalog.gd")
const Build=preload("res://core/building/assembly_grid.gd")
const VehiclePhysics=preload("res://core/physics/vehicle_physics.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const SERVICE:=20
const RECOVERY:=40
const IMMUNITY:=8
const REST_DELAY:=30
const REST_GAIN:=5
const CLOUD:=20
const STORM:=36
const TOWER_HIT:=24
const STORM_HIT:=32
const LIMITS:=[85,62,42,23,0]
const SHELL:=["brick","plate","slope","window","decor","light","sensor","beam"]
const TIRES:=["track","wheel"]
const ENGINE:=["motor","axle","gear","link"]
var enabled:=false
var _kits:={}
var _next_request:=0
var _requests:Array=[]
var _queued:={}
var _impacts:Array=[]

func begin(snapshot:Dictionary,mode:int):
	enabled=mode!=Modes.Id.TRANSPORT and int(snapshot.get("integrity",1))==1
	_kits.clear()
	_next_request=0
	_requests=[]
	_queued.clear()
	_impacts.clear()
	if not enabled:return
	# Only manual decisions are recorded. Drop invalid requests on import.
	var orders=snapshot.get("services",[])
	if not orders is Array:return
	var last_tick:=0
	for order in orders:
		if not order is Array or order.size()!=2:continue
		if typeof(order[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(order[1]) not in [TYPE_INT,TYPE_FLOAT]:continue
		if int(order[0])<=0 or int(order[0])<last_tick:continue
		last_tick=int(order[0])
		_requests.append([last_tick,int(order[1])])

# Cost is paid once per team, shared by identical units. The shell thickness
# is its solid volume divided by the build's footprint, in layers of plates.
static func _kit(parts:Array)->Dictionary:
	var box:=Build.bounds(parts)
	var center:=box.get_center()
	var blocks:=[]
	var solid:=0.0
	var floor_index:=-1
	for i in parts.size():
		var p:Dictionary=parts[i]
		var spec:Dictionary=B.catalog()[p.kind]
		var bounds:=Build.grid(p)
		var role:String=spec.role
		if role in SHELL:
			solid+=bounds.get_volume()*(.5 if role=="slope" else 1.0)
		if role in TIRES and (floor_index<0 or p.y<parts[floor_index].y):floor_index=i
		blocks.append({"role":role,"center":bounds.get_center()-center,"size":bounds.size})
	var layers:=solid/maxf(1.0,box.size.x*box.size.z)
	var armor:=clampi(floori(layers*.8),0,9)
	var heading:=0.0 if floor_index<0 else -int(parts[floor_index].r)*PI*.5
	var stats:=VehiclePhysics.analyze(parts)
	return {"parts":parts,"blocks":blocks,"armor":armor,"hp":88+armor*4,
		"heading":heading,"mass":clampf(stats.mass,2.0,36.0),"drives":stats.connected,"cells":stats.cells}

func equip(u:Dictionary,src:Dictionary,strong:=false):
	u.broken=[]
	u.disabled_weapons=[]
	u.hp=0
	u.max_hp=0
	u.armor=0
	u.base_armor=0
	u.repair=0
	u.repair_total=0
	u.damage_tick=-100
	u.regen_tick=-100
	u.last_damage=0
	u.last_hit={}
	u.fault=""
	u.offline=false
	u.move_factor=1.0
	u.protected_until=0
	u.recover_home=false
	u.bump_after=0
	u.drops=0
	u.restores=0
	if not enabled:return
	match u.kind:
		0:
			var blueprint=u.get("kit_id",u.team)
			if not _kits.has(blueprint):_kits[blueprint]=_kit(src.get("parts",[]))
			var kit:Dictionary=_kits[blueprint]
			u.max_hp=kit.hp
			u.mass=kit.mass
			u.base_mass=kit.mass
			u.armor=kit.armor
		1:
			u.max_hp=80
			u.armor=4 if u.role=="守卫" else 0
			if u.gear=="能量盾":u.armor+=3
		2:
			u.max_hp=90
			u.armor=2
		3:
			u.max_hp=96
			u.armor=4
		4:
			u.max_hp=STORM if strong else CLOUD
			u.charged=strong
	u.base_armor=u.armor
	u.hp=u.max_hp

static func available(u:Dictionary,tick:int)->bool:
	return u.active and u.repair==0 and tick>=u.protected_until

func can_service(sim,i:int)->bool:
	if not enabled or sim.finished() or i<0 or i>=sim.units.size() or _queued.has(i):return false
	var u:Dictionary=sim.units[i]
	if (sim.board.has("battlefield") or sim.board.get("armor",false)) and u.team!=0:return false
	return u.kind!=4 and u.active and u.repair==0 and u.hp<u.max_hp

func service(sim,i:int)->bool:
	if not can_service(sim,i):return false
	if not sim.snap.get("services") is Array:sim.snap.services=[]
	var order:=[sim.ticks+1,i]
	sim.snap.services.append(order)
	_requests.append(order)
	_queued[i]=true
	return true

static func _name(u:Dictionary)->String:
	if u.has("unit_name"):return ("蓝" if u.team==0 else "红")+u.unit_name+" %d"%u.serial
	if u.get("tank",false):return ("蓝队" if u.team==0 else "红队")+"坦克 %d"%u.serial
	return ("蓝" if u.team==0 else "红")+["队运输车","队队员","队泡泡塔","队机器人","云团"][u.kind]

static func _halt(u:Dictionary,duration:int,home:bool):
	u.repair=duration
	u.repair_total=duration
	u.recover_home=home
	if duration==RECOVERY or u.state=="泡泡中":u.wait=0
	u.offline=true
	u.move_factor=0.0
	u.chill=0
	u.slow=0.0
	u.effects.clear()
	u.state="休息中" if u.kind==1 else "维修中"

static func _restore(u:Dictionary,tick:int):
	u.hp=u.max_hp
	u.armor=u.base_armor
	if u.kind==0:u.mass=u.base_mass
	u.broken.clear()
	u.disabled_weapons.clear()
	u.offline=false
	u.fault=""
	u.move_factor=1.0
	u.protected_until=tick+IMMUNITY
	u.repair_total=0
	u.restores+=1
	u.state="占领中" if u.hold else ("待命" if u.kind==2 else "恢复完毕")

func advance(sim):
	if not enabled:return
	_queued.clear()
	while _next_request<_requests.size() and _requests[_next_request][0]<=sim.ticks:
		var req:Array=_requests[_next_request]
		_next_request+=1
		var i:int=req[1]
		if req[0]!=sim.ticks or not can_service(sim,i):continue
		var unit:Dictionary=sim.units[i]
		_queued[i]=true
		_halt(unit,SERVICE,false)
		sim.note_at(_name(unit)+("原地休息" if unit.kind==1 else "开始维修"),unit.pos)
	for u in sim.units:
		if not u.active or u.kind==4 or _queued.has(u.id):continue
		if u.repair>0:
			if u.recover_home:
				# A spent runner drops cargo and leaves the flag. Keep its
				# delivery tally, original id and route preference.
				var base:=int(sim.board.marks[u.team])
				var route:Array=sim.route(base,int(sim.board.marks[2]),u.preference)
				if route.is_empty():route=sim.route(u.origin,int(sim.board.marks[2]),u.preference)
				u.pos=sim.pos(route[0] if not route.is_empty() else u.origin)
				u.path=route
				u.index=0
				u.load=false
				u.hold=false
				u.wait=0
				u.recover_home=false
			u.repair-=1
			if u.repair==0:
				_restore(u,sim.ticks)
				sim.note_at(_name(u)+("体力恢复" if u.kind==1 else "维修完成"),u.pos)
			continue
		if u.kind==1 and u.hp<u.max_hp:
			var quiet:int=sim.ticks-u.damage_tick
			if quiet>=REST_DELAY and quiet%10==0:
				u.hp=mini(u.max_hp,u.hp+REST_GAIN)
				u.regen_tick=sim.ticks
	_queued.clear()

# Pick the exposed face in the direction of the incoming hit. Shell plates
# absorb the first shock; deeper thresholds expose drive, gun and power.
static func _pick(kit:Dictionary,u:Dictionary,source:Vector3,stage:int)->int:
	var direction:Vector3=(source-u.pos).rotated(Vector3.UP,-u.yaw-kit.heading)
	direction.y=0
	direction=direction.normalized()
	var best:=-1
	var weight:=-INF
	var priority:Array=[SHELL,TIRES,["weapon"],["battery"],ENGINE][stage]
	for i in kit.blocks.size():
		if i in u.broken:continue
		var box:Dictionary=kit.blocks[i]
		var depth:float=box.center.dot(direction)+.5*box.size.dot(direction.abs())
		var rank:=3 if box.role in priority else (2 if box.role in SHELL else 1)
		if box.role=="battery" and stage<3:rank=0
		# Resolve tied leading faces by height and then by blueprint index.
		var score:float=rank*512+snappedf(depth,.001)+box.center.y*.0001
		if score>weight:
			best=i
			weight=score
	return best

func _detach(u:Dictionary,source:Vector3)->bool:
	var kit:Dictionary=_kits[u.get("kit_id",u.team)]
	var changed:=false
	while u.broken.size()<LIMITS.size() and u.hp*100<=u.max_hp*LIMITS[u.broken.size()]:
		var id:=_pick(kit,u,source,u.broken.size())
		if id<0:break
		u.broken.append(id)
		u.drops+=1
		changed=true
		if kit.blocks[id].role in SHELL:u.armor=maxi(0,u.armor-1)
	if not changed:return false
	# Re-solve the actual power bus and transmission without missing parts.
	# Losing one of two independent circuits need not disable the other.
	var kept:=[]
	for i in kit.parts.size():
		if i not in u.broken:kept.append(kit.parts[i])
	var stats:=VehiclePhysics.analyze(kept)
	u.mass=clampf(stats.mass,2.0,36.0)
	var powered:=Weapons.equipped(kept)
	u.disabled_weapons.clear()
	for key in u.weapons:
		if key not in powered:u.disabled_weapons.append(key)
	u.offline=stats.cells==0 and kit.cells>0
	if kit.drives>0:
		u.move_factor=clampf(float(stats.connected)/kit.drives,0,1)
	var key:String=kit.parts[u.broken.back()].kind
	u.fault=("坦克主炮" if u.get("tank",false) and key=="pulse_cannon" else B.catalog()[key].name)+"脱落"
	if u.offline:u.fault="电池脱落 · 断电"
	elif u.move_factor<=0:u.fault="传动中断"
	return true

func impact(sim,attacker:Dictionary,u:Dictionary,power:int,cause:="冲击",energy:=0.0):
	if not enabled or power<=0 or not available(u,sim.ticks):return
	u.last_damage=mini(u.hp,maxi(1,power-u.armor))
	u.last_hit={"cause":cause,"power":power,"absorbed":mini(u.armor,power-1),
		"damage":u.last_damage,"tick":sim.ticks,"energy":energy}
	if attacker.has("serial"):u.last_hit.source=attacker.serial
	u.hp-=u.last_damage
	u.damage_tick=sim.ticks
	if u.kind==4:
		if u.hp==0:
			u.active=false
			attacker.delivered+=1
			sim.score[0]+=1
		return
	var lost:bool=u.kind==0 and _detach(u,attacker.pos)
	# A stranded strategy vehicle can be rescued by an engineer. It
	# remains exposed until service starts. Classic matches self-recover.
	if u.has("design") and u.hp>0 and (u.offline or u.move_factor<=0):
		if lost:sim.note_at(_name(u)+" · "+u.fault,u.pos)
		return
	if u.hp==0 or u.offline or u.move_factor<=0:
		var home:bool=u.kind in [1,3]
		if home:
			u.fault="体力耗尽" if u.kind==1 else "电量耗尽"
			u.load=false
			u.hold=false
		elif u.fault.is_empty():u.fault="耐久耗尽"
		_halt(u,RECOVERY,home)
		if home or u.hp>0 or not u.has("design"):
			sim.note_at(_name(u)+("回营休整" if home else "停机检修"),u.pos)
	elif lost:sim.note_at(_name(u)+" · "+u.fault,u.pos)

# Commit after all vehicle launchers have fired from the same tick's
# pre-movement positions. Mutual hits must not depend on deployment order.
func queue_hit(attacker:Dictionary,target:Dictionary,amount:int,cause:String):
	_impacts.append([attacker,target,amount,cause])

func resolve(sim):
	for hit in _impacts:impact(sim,hit[0],hit[1],hit[2],hit[3])
	_impacts.clear()

func storms(sim):
	if not enabled:return
	for cloud in sim.units:
		if cloud.kind!=4 or not cloud.active or not cloud.charged or cloud.wait>0:continue
		var nearest:=-1
		var dist:=6.5*6.5
		for u in sim.units:
			if u.kind!=2 or u.get("design")=="hq" or not available(u,sim.ticks):continue
			var d:float=cloud.pos.distance_squared_to(u.pos)
			if d<=dist:
				nearest=u.id
				dist=d
		if nearest<0:continue
		cloud.charged=false
		sim.shots.append({"source":cloud.id,"target":nearest,"kind":"pulse_cannon","blocked":false})
		impact(sim,cloud,sim.units[nearest],STORM_HIT,"加强云反击")

# Only moving, opposing vehicles collide. A pair that is parked or moving
# apart transfers no energy. Use actual displacement including terrain/slow.
func collisions(sim):
	if not enabled or sim.mode not in [Modes.Id.CRYSTAL, Modes.Id.FREE]:return
	for a in sim.units:
		if a.kind!=0 or a.team!=0 or a.bump_after>sim.ticks or not available(a,sim.ticks):continue
		for b in sim.units:
			if b.kind!=0 or b.team!=1 or b.bump_after>sim.ticks or not available(b,sim.ticks):continue
			var axis:Vector3=b.old_pos-a.old_pos
			if axis.length_squared()>2.25 or axis.is_zero_approx():continue
			var rate:float=((a.pos-a.old_pos)-(b.pos-b.old_pos)).dot(axis.normalized())/sim.STEP
			if rate<1.4:continue
			var m:float=a.mass
			var n:float=b.mass
			var energy:=.5*m*n/(m+n)*rate*rate
			var force:=clampi(roundi(energy*.17),1,30)
			a.bump_after=sim.ticks+24
			b.bump_after=sim.ticks+24
			impact(sim,a,b,force,"车辆碰撞",energy)
			impact(sim,b,a,force,"车辆碰撞",energy)
			break

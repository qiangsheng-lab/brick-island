extends RefCounted
## Acquire from the same pre-movement positions. Resolve damage as a batch
## so exchanging the two camps does not change simultaneous volleys.
const R=preload("res://core/strategy/roster.gd")
const Health=preload("res://core/simulation/integrity.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const Modes=preload("res://core/simulation/game_modes.gd")

static func reach(u:Dictionary,key:="")->float:
	if u.tank:return R.GUN[u.design][0]
	if u.design=="tower":return 7.0
	if not key.is_empty():return Weapons.SPECS[key].range
	var radius:=0.0
	for id in u.weapons:radius=maxf(radius,Weapons.SPECS[id].range)
	return radius

static func _choose(sim,u:Dictionary,candidates:Array,key:String,focus:int)->int:
	var r:=reach(u,key)
	var best:=-1
	var rank:=-INF
	for other in candidates:
		if other.design=="hq" or not Health.available(other,sim.ticks):continue
		var d:float=other.pos.distance_squared_to(u.pos)
		if d>r*r:continue
		var weight:float=-d
		if focus==other.id:weight+=10000
		elif u.aim and other.load:weight+=100
		if weight>rank and sim.grid.clear_shot(u.pos,other.pos):
			best=other.id
			rank=weight
	return best

static func _fire(sim,u:Dictionary,target:Dictionary,key:String):
	var spec:Dictionary=Weapons.SPECS[key]
	var cooldown:int=spec.cooldown
	var power:int=spec.damage
	if u.tank:
		cooldown=R.GUN[u.design][2]
		power=R.GUN[u.design][1]
		# Compare the bearing of the shot to the actual facing, not to
		# the original axis of the old armored lanes.
		if target.kind==0 and absf(cos(u.aim_yaw-target.yaw))<.55:power+=4
	elif u.design=="tower":
		power=24
		cooldown=12
	u.weapon_cool[key]=cooldown
	u.shots+=1
	if sim._blocked(u,target,key):return
	sim.integrity.queue_hit(u,target,power,"坦克主炮" if u.tank else spec.name)
	if not u.tank:
		target.effects[key]=spec.duration
		if key=="pulse_cannon":
			var hits:=0
			for other in sim.units:
				if hits>=2:break
				if other.team==u.team or other.id==target.id or other.design=="hq" or not Health.available(other,sim.ticks):continue
				if other.pos.distance_squared_to(target.pos)>4 or not sim.grid.clear_shot(target.pos,other.pos):continue
				if not sim._blocked(u,other,key):
					sim.integrity.queue_hit(u,other,power,spec.name)
					other.effects[key]=spec.duration
				hits+=1

static func _attack(sim,u:Dictionary,enemies:Array):
	var task:Dictionary=u.jobs.front() if not u.jobs.is_empty() else {}
	var focus:=int(task.target) if task.get("action")=="focus" else -1
	if u.kind==2 and focus>=0 and (not sim.units[focus].active or sim.units[focus].repair):
		u.jobs.pop_front()
		focus=-1
	for key in u.weapons:
		if key=="shield_emitter" or key in u.disabled_weapons:continue
		var id:=_choose(sim,u,enemies,key,focus)
		if id==-1:continue
		var other:Dictionary=sim.units[id]
		u.lock_id=id
		var delta:Vector3=other.pos-u.pos
		u.aim_yaw=atan2(delta.x,delta.z)
		u.engaged=task.get("action")=="attack_move" or (id==focus)
		if u.engaged:u.state="交战"
		if u.weapon_cool[key]<=0:
			_fire(sim,u,other,key)
			return

static func advance(sim):
	if sim.mode==Modes.Id.TRANSPORT:return
	var opponents:=[[],[]]
	var armed:=[]
	for u in sim.units:
		if not u.active or u.wait>0:continue
		u.engaged=false
		u.lock_id=-1
		u.slow=0.0
		for key in u.effects:
			u.effects[key]=maxi(0,u.effects[key]-1)
			if u.effects[key]>0:u.slow=maxf(u.slow,Weapons.SPECS[key].slow)
		u.chill=u.effects.get("frost_cannon",0)
		for key in u.weapons:
			if u.weapon_cool[key]>0:u.weapon_cool[key]-=1
		if u.repair>0:continue
		if u.design!="hq":opponents[1-u.team].append(u)
		if not u.offline and not u.weapons.is_empty() and not u.left:armed.append(u)
	for u in armed:
		_attack(sim,u,opponents[u.team])
	sim.integrity.resolve(sim)
	if sim.mode==Modes.Id.DEFENSE:sim.integrity.storms(sim)
	for u in sim.units:
		if not u.active or u.kind==4:continue
		if u.hp==0 and u.kind in [0,2]:
			if u.kind==2:sim.economy.remove(sim,u)
			else:u.active=false
			sim.casualties[u.team]+=1
			sim.report(u.team,R.NAMES[u.design]+"被击退",sim.grid.cell_at(u.pos))
		elif u.recover_home:
			u.recover_home=false
			u.ore=0
			var home:Dictionary=sim.units[sim.economy.headquarters[u.team]]
			var cell:int=sim.economy.exit_cell(sim,home,false)
			if cell<0:cell=home.origin
			sim.traffic.reseat(u,cell,sim.pos(cell))
			sim.traffic.owners[cell]=u.id
			sim.default_job(u)
		elif u.damage_tick==sim.ticks and u.hp*2<u.max_hp and sim.ticks>=u.warn_at:
			u.warn_at=sim.ticks+100
			sim.report(u.team,R.NAMES[u.design]+"需要支援",sim.grid.cell_at(u.pos))

extends "res://shared/audio/vehicle_audio.gd"
## Four mono voices for the whole map, even in a crowded replay. The camera
## picks the foreground vehicle and walker. No audio state enters the save.
const WeaponFx=preload("res://shared/rendering/weapon_fx.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const STEP_LENGTH:=preload("res://shared/rendering/world/world_actors.gd").STEP_LENGTH
const SURFACES={1:"grass",2:"sand",3:"road",4:"snow",5:"mud",6:"wood",
	Sim.SHALLOW:"water",Sim.GRAVEL:"gravel",Sim.ICE:"snow"}
var _feet:=AudioStreamPlayer.new()
var _cue:=AudioStreamPlayer.new()
var _tick:=-1
var _focus:=-1
var _speed:=0.0
var _vehicle:=-1
var _walker:=-1
var _foot_distance:=0.0
var _left:=false
var _events:=PackedInt32Array()
var _tracks:Dictionary={}

func _ready():
	super()
	add_child(_feet)
	add_child(_cue)

func reset():
	stop_drive()
	_feet.stop()
	_cue.stop()
	_tick=-1
	_vehicle=-1
	_walker=-1
	_foot_distance=0
	_left=false
	_events.clear()
	_tracks.clear()

static func _surface(sim,pawn:Dictionary)->String:
	var p:Vector3=pawn.from.lerp(pawn.target,.5)
	var x:=clampi(roundi(p.x),0,sim.n-1)
	var z:=clampi(roundi(p.z),0,sim.n-1)
	var tile:=int(sim.board.tiles[z*sim.n+x])%20
	if tile==Sim.SHALLOW:return "water"
	if sim.weather==4 or tile==Sim.ICE:return "snow"
	if sim.weather==3 and tile not in [4,5]:return "wet"
	return SURFACES.get(tile,"grass")

func _tracked(sim,team:int,pawn:Dictionary)->bool:
	var design:String=pawn.get("design","")
	var key=str(team)+"/"+design if not design.is_empty() else team
	if not _tracks.has(key):
		var src:=Sim.source_for(sim.snap,team,design)
		# A loose decorative shoe doesn't make a wheeled design a tracked one.
		var manual:bool=pawn.has("model") and pawn.model.find_child("BeltPins*",false,false)!=null
		_tracks[key]=manual or src.get("parts",[]).any(func(p):return p.kind=="track")
	return _tracks[key]

func _drive(sim,pawns:Array,index:int,focus:int,rate:float):
	var old:=_vehicle
	_vehicle=index
	if index<0:
		stop_drive()
		return
	var u:Dictionary=sim.units[index]
	var p:Dictionary=pawns[index]
	var actual:float=p.from.distance_to(p.target)/Sim.STEP
	var tracked:=_tracked(sim,u.team,p)
	var surface:=_surface(sim,p)
	var gain:=0.0 if focus==index else (-3.0 if focus<0 else -8.0)
	var entering:bool=surface=="water" and (old!=index or _ground.stream!=_bank.get("water"))
	drive(tracked,surface,actual,1.0 if u.load else 0.0,rate,gain)
	if entering:_play(_cue,"splash",-16+gain,rate)

func _walk(sim,pawns:Array,index:int,focus:int,dticks:int,rate:float):
	if index!=_walker:
		_foot_distance=0.0
		_walker=index
	if index<0 or dticks==0:return
	var p:Dictionary=pawns[index]
	if p.has("motion"):
		# Each half-cycle of the actor's gait plants one foot. The angle is
		# carried through turns and pauses by shared/rendering/world/world_actors.gd.
		var phase:float=p.motion.phase
		var foot:=floori((phase+p.motion.delta)/PI)
		if foot==floori(phase/PI):return
		_left=foot%2==1
	else:
		_foot_distance+=p.from.distance_to(p.target)*dticks
		if _foot_distance<STEP_LENGTH:return
		_foot_distance=fmod(_foot_distance,STEP_LENGTH)
		_left=not _left
	var surface:=_surface(sim,p)
	var key:="servo" if sim.units[index].kind==3 else "step"
	if surface in ["water","wet","mud"]:key="splash"
	var pitch:float={"wood":1.26,"snow":1.17,"sand":.87,"mud":.74,"gravel":.92}.get(surface,1.0)
	_play(_feet,key,-18 if index==focus else -26,pitch*rate*(.96 if _left else 1.04))

func sync(sim,pawns:Array,focus:int,speed:float,enabled:bool):
	if not enabled or sim==null or speed<=0 or sim.finished():
		if _tick>=0:reset()
		return
	if sim.ticks<_tick:reset()
	if sim.ticks==_tick and focus==_focus and speed==_speed:return
	var dticks:=0 if _tick<0 else int(sim.ticks)-_tick
	_tick=sim.ticks
	_focus=focus
	_speed=speed
	var vehicle:=-1
	var walker:=-1
	var cue:=""
	var launch:=""
	var condition:=""
	var priority:=-1
	var count:=mini(sim.units.size(),pawns.size())
	if _events.size()<count:_events.resize(count)
	for i in count:
		var u:Dictionary=sim.units[i]
		if not u.active or u.kind==4:continue
		# A busy frame may have processed several simulation ticks. Only
		# play a shot we have not heard yet, preferring the followed unit.
		var shot:Dictionary=pawns[i].get("weapon_cue",{})
		if dticks>0 and shot.get("tick",-1)>_tick-dticks:
			var weight:=int(i==focus or shot.target==focus)*2+int(shot.kind=="shield_emitter")
			if weight>priority:
				priority=weight
				launch=shot.kind
		var state:=int(u.delivered)*2+int(u.load)
		if dticks>0 and i==focus:
			if u.get("protected_until",0)-Sim.Integrity.IMMUNITY>_tick-dticks:
				condition="restore"
			elif u.get("damage_tick",-100)>_tick-dticks and u.kind!=1:
				condition="impact"
		if dticks>0 and state!=_events[i] and not u.get("repair",0):
			if u.kind==2:
				if cue.is_empty():cue="bubble"
			elif u.load:cue="pickup"
			else:cue="drop"
		_events[i]=state
		if u.kind==2 or u.get("repair",0)>0 or u.wait>0 or u.hold or u.speed<=.01:continue
		var p:Dictionary=pawns[i]
		if p.from.distance_squared_to(p.target)<.000001:continue
		if u.kind==0:
			if i==focus or vehicle<0:vehicle=i
		elif i==focus or walker<0:walker=i
	# A stationary vehicle in close-up must sound stationary, even if the
	# other team's transport is still driving elsewhere.
	if focus>=0 and focus<count and sim.units[focus].kind==0 and vehicle!=focus:vehicle=-1
	var rate:=clampf(pow(speed,.20),.82,1.26)
	_drive(sim,pawns,vehicle,focus,rate)
	_walk(sim,pawns,walker,focus,dticks,rate)
	if not condition.is_empty():_play(_cue,condition,-14,rate)
	elif not launch.is_empty():
		_cue.stream=WeaponFx.sound(launch)
		_cue.volume_db=-12 if priority>=2 else -16
		_cue.pitch_scale=rate
		_cue.play()
	elif not cue.is_empty():_play(_cue,cue,-17,rate)

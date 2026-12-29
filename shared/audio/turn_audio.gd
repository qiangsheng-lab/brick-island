extends "res://shared/audio/vehicle_audio.gd"
## Three voices for the whole table. Only the blue convoy can be heard, so
## a motor or a pickup behind the fog cannot disclose an enemy's position.
const Terrain=preload("res://shared/audio/world_audio.gd")
var _cue:=AudioStreamPlayer.new()

func _ready():
	super()
	add_child(_cue)

func reset():
	stop_drive()
	_cue.stop()

static func _surface(tile:int,weather:int)->String:
	if tile==Terrain.Sim.SHALLOW:return "water"
	if weather==4 or tile==Terrain.Sim.ICE:return "snow"
	if weather==3 and tile not in [4,5]:return "wet"
	return Terrain.SURFACES.get(tile,"grass")

func _convoy(area,t:Dictionary,progress:float,rate:float):
	var k:=smoothstep(.03,.55,progress)
	if k>0 and k<1:
		for id in [3,0,1,2,4]:
			var path:Array=t.paths[id]
			var next:=floori(k*(path.size()-1))+1
			if next>=path.size() or path[next]==path[next-1]:continue
			var ground:=_surface(int(area.board.tiles[path[next]])%20,t.weather)
			var tank:bool=id in [0,2]
			drive(tank,ground,3. if id==1 else 2.2,minf(1.,t.before.load[id]*.55),rate,-4.)
			return
	stop_drive()

func sync(area,t:Dictionary,previous:float,progress:float,speed:float):
	var rate:=clampf(speed,.78,1.25)
	_convoy(area,t,progress,rate)
	var cue:=""
	if previous<.08 and progress>=.08 and t.plans[0].art:cue="servo"
	if previous<.57 and progress>=.57 and (t.interceptors or t.shots.any(func(s):return s.from<5)):cue="bubble"
	if previous<.74 and progress>=.74 and t.hits.any(func(h):return h.id<5 and h.loss):cue="impact"
	if previous<.85 and progress>=.85:
		if t.delivery.keys().any(func(id):return id<5):cue="drop"
		elif t.pickups.keys().any(func(id):return id<5):cue="pickup"
		elif t.fixes.any(func(f):return f.id<5):cue="restore"
	if cue!="":_play(_cue,cue,-12.,rate)

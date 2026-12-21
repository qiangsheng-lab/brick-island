extends SceneTree
## Exercise real player streams in an isolated simulation with no save access.
const Audio=preload("res://shared/audio/world_audio.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
var audio:=Audio.new()
var sim:=Sim.new()
var pawns:=[]
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize():call_deferred("_run")

func _pawn(kind:int,team:int,travel:float):
	sim.units.append({"kind":kind,"team":team,"active":true,"speed":3.0,"load":false,"wait":0,"hold":false,"delivered":0})
	pawns.append({"from":Vector3(2,0,2),"target":Vector3(2,0,2+travel)})

func _tick(focus:=0):
	sim.ticks+=1
	audio.sync(sim,pawns,focus,1,true)

func _silent()->bool:
	for player in audio.get_children():
		if player.playing:return false
	return true

func _drive():
	_tick()
	check(audio._motor.playing and audio._motor.stream==Audio._bank.track,"The focused tracked vehicle controls the motor")
	check(audio._ground.stream==Audio._bank.road and audio._ground.playing,"Road rolling bed starts with the motor")
	var initial:float=audio._motor.pitch_scale
	audio.sync(sim,pawns,0,.5,true)
	check(audio._motor.pitch_scale<initial,"Slower playback lowers the motor pitch")
	audio.sync(sim,pawns,0,4,true)
	check(audio._motor.pitch_scale>initial,"Faster playback raises the motor pitch")
	pawns[0].target.z=2.1
	_tick()
	check(audio._motor.pitch_scale<initial,"Motor responds to actual distance, not nominal speed")
	pawns[0].target.z=2.3
	sim.units[0].load=true
	_tick()
	check(audio._motor.pitch_scale<initial and audio._cue.stream==Audio._bank.pickup,"Cargo loads engage a lower motor and pickup sound")
	sim.units[0].load=false
	sim.units[0].delivered+=1
	_tick()
	check(audio._cue.stream==Audio._bank.drop,"Delivery cue")
	_tick(1)
	check(audio._motor.stream==Audio._bank.tyre and audio._motor.playing,"Selecting the opposing wheeled vehicle changes the timbre")
	sim.units[1].wait=4
	_tick(1)
	check(not audio._motor.playing and not audio._ground.playing,"A parked vehicle is quiet even if others keep moving")
	sim.units[1].wait=0
	sim.units[1].speed=0.0
	_tick(1)
	check(not audio._motor.playing,"No power means no motor")
	sim.units[1].speed=3.0
	pawns[1].target=pawns[1].from
	_tick(1)
	check(not audio._motor.playing,"A blocked vehicle cannot sound in motion")

func _terrain():
	for terrain in Audio.SURFACES:
		sim.board.tiles.fill(terrain+20 if terrain<6 else terrain)
		_tick()
		check(audio._ground.playing and audio._ground.stream==Audio._bank[Audio.SURFACES[terrain]],"Surface sound for tile %d"%terrain)
	check(audio._cue.stream==Audio._bank.splash,"Entering shallow water triggers a splash")
	sim.board.tiles.fill(2)
	sim.weather=3
	_tick()
	check(audio._ground.stream==Audio._bank.wet,"Rain damps dry dust and tyre noise")
	sim.weather=4
	_tick()
	check(audio._ground.stream==Audio._bank.snow,"Snow replaces the dry surface sound")
	sim.weather=0

func _other_units():
	_pawn(1,0,.34)
	_pawn(3,0,.34)
	_pawn(2,1,0)
	_tick(2)
	_tick(2)
	check(audio._feet.playing and audio._feet.stream==Audio._bank.step,"Walking steps follow distance")
	pawns[3].motion={"phase":1.0,"delta":1.0}
	_tick(3)
	check(audio._feet.stream==Audio._bank.step,"No robot sound before a foot is planted")
	pawns[3].motion.phase=2.5
	_tick(3)
	check(audio._feet.stream==Audio._bank.servo,"Robot has a separate footstep")
	sim.board.tiles.fill(16)
	_tick(2)
	_tick(2)
	check(audio._feet.stream==Audio._bank.splash,"Walker wading sound")
	sim.units[4].delivered+=1
	_tick(2)
	check(audio._cue.stream==Audio._bank.bubble,"Tower feedback on a hit")
	sim.units[0].damage_tick=sim.ticks+1
	_tick()
	check(audio._cue.stream==Audio._bank.impact,"Focused unit hit cue")
	sim.units[0].repair=1
	_tick()
	check(not audio._motor.playing,"An immobilized vehicle is quiet")
	sim.units[0].repair=0
	sim.units[0].protected_until=sim.ticks+1+Sim.Integrity.IMMUNITY
	_tick()
	check(audio._cue.stream==Audio._bank.restore,"Completed repair cue")
	sim.units[2].load=true
	_tick(2)
	sim.units[2].repair=40
	sim.units[2].load=false
	_tick(2)
	check(audio._cue.stream!=Audio._bank.drop,"Abandoned cargo does not sound like a successful delivery")
	for i in 20:_pawn(0,i%2,.3)
	_tick(-1)
	check(audio.get_child_count()==4,"Voice limit holds across many units")

func _streams():
	for key in Audio._bank:
		var stream:AudioStreamWAV=Audio._bank[key]
		var data:=stream.data
		var peak:=0
		for i in data.size()/2:peak=maxi(peak,absi(data.decode_s16(i*2)))
		check(peak>8000 and peak<31000,key+" is audible and unclipped")
		if stream.loop_mode==AudioStreamWAV.LOOP_FORWARD:
			check(stream.loop_end*2==data.size() and absi(data.decode_s16(0)-data.decode_s16(data.size()-2))<5000,key+" is a clean mono loop")
		else:check(absi(data.decode_s16(data.size()-2))<5,key+" transient decays to silence")

func _run():
	root.add_child(audio)
	sim.snap={"teams":[{"parts":[{"kind":"track"}]},{"parts":[{"kind":"wheel"}]}]}
	sim.n=8
	sim.board={"tiles":[]}
	sim.board.tiles.resize(64)
	sim.board.tiles.fill(3)
	_pawn(0,0,.3)
	_pawn(0,1,.3)
	_drive()
	_terrain()
	_other_units()
	_streams()
	audio.sync(sim,pawns,0,1,false)
	check(_silent(),"Mute or pause stops all four voices")
	_tick()
	check(audio._motor.playing,"Unmuting resumes a moving motor")
	audio.sync(null,[],-1,1,true)
	check(_silent(),"Leaving the simulation stops playback")
	_tick()
	sim.outcome=Sim.Outcome.BLUE_WIN
	audio.sync(sim,pawns,0,1,true)
	check(_silent(),"End-of-game stops playback")
	audio.reset()
	check(audio._events.is_empty() and audio._tracks.is_empty(),"Replays start without stale state")
	audio.free()
	# Let the audio server release stopped playbacks before exit.
	await create_timer(.4).timeout
	print("World audio: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

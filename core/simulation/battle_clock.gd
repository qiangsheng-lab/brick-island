extends RefCounted
## Fixed-step playback shared by live simulations and saved replays.
const Sim = preload("res://core/simulation/world_sim.gd")

var playing := false
var replaying := false
var speed := 1.0
var _interval := 0.0

func start(replay:bool):
	speed=1.0
	_interval=0.0
	replaying=replay
	playing=true

func cycle_speed():
	speed=0.5 if speed==4.0 else speed*2

func single_step(step:Callable):
	playing=false
	step.call(false)
	# A manual step displays the endpoint. Resume at that endpoint instead
	# of replaying a fraction of the step we just showed.
	_interval=Sim.STEP

func advance(dt:float,step:Callable)->float:
	if playing:
		_interval+=minf(dt,0.5)*speed
	# A tick may finish the round, even when fast-forward queued more.
	while _interval>=Sim.STEP and playing:
		_interval-=Sim.STEP
		step.call(true)
	return _interval/Sim.STEP

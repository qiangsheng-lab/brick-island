extends Node
## The workshop, bridge truck and map share one cache of generated sounds.
## Only the active page owns players. A vehicle uses two looping voices.
const RATE:=12000
static var _bank:Dictionary={}
var _motor:=AudioStreamPlayer.new()
var _ground:=AudioStreamPlayer.new()

func _ready():
	add_child(_motor)
	add_child(_ground)

func stop_drive():
	if _motor.playing:_motor.stop()
	if _ground.playing:_ground.stop()

func drive(tracked:bool,surface:String,speed:float,load_factor:=0.0,rate:=1.0,gain_db:=0.0):
	if speed<=.001 or rate<=0:
		stop_drive()
		return
	var pitch:=clampf(.65+.12*speed,.68,1.48)*rate
	var effort:=clampf(load_factor,0.0,1.0)
	_play(_motor,"track" if tracked else "tyre",-16.0+gain_db+2.0*effort,pitch*(1.0-.09*effort),true)
	_play(_ground,surface,(-12.0 if surface=="water" else -17.0)+gain_db,pitch,true)

# Generate once per process. Local noise never consumes the simulation RNG.
# Motor harmonics complete whole cycles, noise joins use a short taper.
static func _synthesize(key:String,loop:bool)->AudioStreamWAV:
	var n:=RATE/2 if loop else RATE/4
	var data:=PackedByteArray()
	data.resize(2*n)
	var rng:=RandomNumberGenerator.new()
	rng.seed=5719
	var motor:=key=="track" or key=="tyre"
	var bass:=0.0
	var mid:=0.0
	for j in n:
		var t:=float(j)/RATE
		var a:=TAU*j/n
		var noise:=rng.randf_range(-1.0,1.0)
		bass+=.08*(noise-bass)
		mid+=.46*(noise-mid)
		var v:=0.0
		match key:
			"track","tyre":
				var p:=a*72+.22*sin(3*a)+.04*sin(21*a)
				v=.32*sin(p)+.24*sin(p*2)+.105*sin(p*4)+.06*sin(p*6)
				if key=="track":
					var tooth:=pow(.5+.5*cos(13*a),7.0)
					v=v*.74+.36*tooth*(sin(158*a)+.55*mid)
				else:v+=.05*sin(p*3)
			"road":v=1.25*bass+.18*mid+.06*sin(a*55)
			"wood":
				var knock:=pow(.5-.5*cos(4*a),12.0)
				v=.6*bass+knock*(.34*sin(a*62)+.25*sin(a*141)+.27*mid)
			"sand":v=(.89*mid-.24*bass)*(.79+.17*sin(13*a)+.13*sin(21*a))
			"gravel":
				# Irregular stone clicks over the low tyre rumble.
				var chips:=pow(.5+.5*cos(23*a+3*sin(5*a)),10.0)
				v=.91*bass+.17*mid+.72*(noise-mid)*chips
			"grass":v=(mid+.27*bass)*(.61+.22*sin(8*a)+.12*sin(23*a))
			"snow":v=(noise-mid)*(.33+.18*sin(4*a)+.25*pow(sin(a*8),8.0))
			"mud":v=bass*1.24+.23*mid+.29*sin(61*a+9*sin(3*a))*pow(sin(3*a),6.0)
			"water","wet":
				v=(.76*mid+.47*bass)*(.8+.14*sin(7*a)+.13*sin(17*a))
				if key=="water":v+=.25*sin(a*229+23*sin(6*a))*pow(sin(3*a),10.0)
			"splash":v=(.8*mid+.36*noise+.3*sin(TAU*t*(820-1150*t)))*sin(a*.5)*exp(-6*t)
			"step","servo":
				v=(.56*sin(TAU*t*(179-540*t))+.52*mid)*exp(-33*t)
				if key=="servo":v+=.38*sin(TAU*t*660)*exp(-23*t)
			"impact":
				# A short wooden click, followed by a smaller plastic bounce.
				var tap:=maxf(0,t-.048)
				v=(.62*sin(TAU*t*345)+.38*mid)*exp(-48*t)+.42*sin(TAU*tap*510)*exp(-55*tap)
			"restore":
				var upper:=maxf(0,t-.082)
				v=.51*sin(TAU*t*523)*exp(-17*t)+.57*sin(TAU*upper*784)*exp(-16*upper)
			"bubble":v=.78*sin(TAU*t*(340+2550*t))*exp(-16*t)
			"pickup","drop":
				var frequency:=659.25 if key=="pickup" else 783.99
				v=.56*sin(TAU*t*frequency)*exp(-22*t)
				var tail:=maxf(0,t-.07)
				v+=.48*sin(TAU*tail*frequency*1.5)*exp(-20*tail)
		if not motor:v*=minf(1.0,minf(j,n-1-j)/64.0)
		data.encode_s16(j*2,roundi(30500*clampf(v,-1,1)))
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=data
	if loop:
		wav.loop_end=n
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	return wav

static func _play(player:AudioStreamPlayer,key:String,db:float,pitch:float,loop:=false):
	if not _bank.has(key):_bank[key]=_synthesize(key,loop)
	var changed:bool=player.stream!=_bank[key]
	if changed:player.stream=_bank[key]
	player.pitch_scale=pitch
	player.volume_db=db
	if changed or not loop or not player.playing:player.play()

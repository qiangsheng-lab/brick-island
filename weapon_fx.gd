extends Node3D
## Toy launchers use an analytic clock. The range advances it in seconds,
## the world samples it at the same interpolated time as actors and tracks.
## One pool per shape regardless of rate of fire or number of vehicles.
const LIMIT:=32
const FLIGHT:=.24
const LIFE:=1.02
const WHITE:=Color("fffce3")
const GOLD:=Color("ffac27")
const FROST:=Color("74e6ff")
const SHIELD:=Color("23eda6")
const BUBBLE:=Color("11cdf3")
const PULSE:=Color("b43bff")
const RATE:=16000
static var _sounds:Dictionary={}
var _clock:=0.0
var _tick:=-1
var _shots:Array[Dictionary]=[]
var _cold:Array[Node3D]=[]
var _shielded:Array[Dictionary]=[]
var _view:=Basis.IDENTITY

class Batch extends MultiMeshInstance3D:
	var count:=0
	func _init(shape:Mesh,amount:int):
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh=MultiMesh.new()
		multimesh.transform_format=MultiMesh.TRANSFORM_3D
		multimesh.use_colors=true
		multimesh.mesh=shape
		multimesh.instance_count=amount
		multimesh.visible_instance_count=0
	func put(pos:Vector3,scale_:Vector3,color:Color,rot:=Basis.IDENTITY):
		if count>=multimesh.instance_count:return
		multimesh.set_instance_transform(count,Transform3D(rot.scaled_local(scale_),pos))
		multimesh.set_instance_color(count,color)
		count+=1
	func finish():
		multimesh.visible_instance_count=count
		count=0

var _chips:Batch
var _shells:Batch
var _rings:Batch

# Shared diamond facets. Crossing a long and a short diamond gives the
# four-point glints, and spinning one alone makes an ice shard.
func _crystal(ink:Material)->ArrayMesh:
	var pos:=PackedVector3Array()
	var shades:=PackedColorArray()
	for i in 4:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)*.5
		var b:=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*PI*.5)*.5
		for side in [-1,1]:
			pos.append(a if side<0 else b)
			pos.append(b if side<0 else a)
			pos.append(Vector3.UP*.5*side)
			for j in 3:shades.append(Color.WHITE.darkened(.10*(i%2)+(.14 if side<0 else 0.0)))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_COLOR]=shades
	var gem:=ArrayMesh.new()
	gem.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	gem.surface_set_material(0,ink)
	return gem

func _init():
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	ink.vertex_color_is_srgb=true
	_chips=Batch.new(_crystal(ink),LIMIT*28)
	var ring:=TorusMesh.new()
	ring.outer_radius=1
	ring.inner_radius=.92
	ring.rings=32
	ring.ring_segments=5
	ring.material=ink.duplicate()
	ring.material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_rings=Batch.new(ring,LIMIT*4)
	# Fresnel film and a pair of reflected highlights keep the character or
	# vehicle inside the dome visible, even on low-end OpenGL renderers.
	var film:=ShaderMaterial.new()
	film.shader=Shader.new()
	film.shader.code="""
shader_type spatial;
render_mode unshaded, cull_back;
void fragment(){
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n,VIEW),0.0,1.0),1.6);
	float flash = smoothstep(0.961,0.986,dot(n,vec3(-0.44,0.56,0.70)))
		+ smoothstep(0.985,0.997,dot(n,vec3(-0.07,0.72,0.69)));
	ALBEDO = mix(COLOR.rgb,vec3(1.0),min(1.0,flash+rim*0.69));
	ALPHA = COLOR.a*min(1.0,0.29+rim*1.8+flash);
}
"""
	var ball:=SphereMesh.new()
	ball.radius=.5
	ball.height=1
	ball.radial_segments=20
	ball.rings=10
	ball.material=film
	_shells=Batch.new(ball,LIMIT*10)
	for pool in [_shells,_chips,_rings]:add_child(pool)

func reset():
	_clock=0
	_tick=-1
	_shots.clear()
	_cold.clear()
	_shielded.clear()
	for pool in [_shells,_chips,_rings]:pool.finish()

func fire(kind:String,from:Vector3,to:Vector3,blocked:bool=false):
	_emit(kind,from,to,blocked,_clock)

func _emit(kind:String,from:Vector3,to:Vector3,blocked:bool,now:float,follow:Node3D=null,caught:=false,splash:=false):
	if _shots.size()>=LIMIT:_shots.pop_front()
	_shots.append({"kind":kind,"from":from,"to":to,"time":now,"blocked":blocked or kind=="shield_emitter",
		"follow":follow,"caught":caught,"splash":splash})

func advance(seconds:float):
	_clock+=maxf(seconds,0)
	while not _shots.is_empty() and _clock-_shots[0].time>=LIFE:_shots.pop_front()
	draw_at(_clock)

func step(sim,pawns:Array,step_size:float):
	if sim.ticks<_tick:reset()
	if sim.ticks==_tick:return
	_tick=sim.ticks
	_clock=(_tick-1)*step_size
	while not _shots.is_empty() and _clock-_shots[0].time>=LIFE:_shots.pop_front()
	_cold.clear()
	_shielded.clear()
	for i in sim.units.size():
		var u:Dictionary=sim.units[i]
		if not u.active:continue
		if u.chill>0:_cold.append(pawns[i].root)
		if u.weapon_cool.get("shield_emitter",-1)==0 and not u.get("offline",false) and not "shield_emitter" in u.get("disabled_weapons",[]):
			_shielded.append(pawns[i])
	# The final shot belongs at the original impact, never in the resting camp.
	for shot in _shots:
		if shot.has("target_id") and (sim.units[shot.target_id].get("repair",0)>0 or sim.units[shot.target_id].get("respawn",false)):
			shot.follow=null
	var previous:=-1
	var origin:=Vector3.ZERO
	for shot in sim.shots:
		var a:Dictionary=pawns[shot.source]
		var victim:Dictionary=sim.units[shot.target]
		var target:Vector3=victim.pos+Vector3.UP
		var armor:bool=a.has("tank") and a.tank.pivot!=null
		var splash:bool=shot.kind=="pulse_cannon" and previous==shot.source and not armor
		# At 4x several ticks can elapse between audio frames. Keep the last
		# cue on the display pawn, never in the saved simulation snapshot.
		if not splash or shot.blocked:
			a.weapon_cue={"tick":_tick,"target":shot.target,"kind":"shield_emitter" if shot.blocked else ("tank" if armor else shot.kind)}
		if not splash:
			if armor:origin=a.tank.muzzle(a)
			else:origin=a.from+Vector3.UP*1.28 if sim.units[shot.source].kind==4 else _muzzle(a,shot.kind,target)
		var follow:bool=victim.active and victim.get("repair",0)==0 and not victim.get("respawn",false)
		_emit(shot.kind,origin,target,shot.blocked,_clock,
			pawns[shot.target].root if follow else null,victim.kind==4 and not victim.active,splash)
		_shots.back().target_id=shot.target
		if armor:
			_shots.back().tracer=Color("44deff") if a.tank.team==0 else Color("ff7b44")
			_shots.back().knockout=victim.get("respawn",false)
		elif a.has("mounts") and a.mounts.has(shot.kind):
			_shots.back().emitter=a
			_shots.back().mount=a.mounts[shot.kind]
		previous=shot.source

func _muzzle(a:Dictionary,kind:String,target:Vector3)->Vector3:
	if a.has("turrets") and a.turrets.has(kind):
		var delta:Vector3=target-a.from
		for key in a.turrets:a.turrets[key].visible=key==kind and not a.get("recovering",false)
		var barrel:Node3D=a.turrets[kind]
		barrel.rotation.y=atan2(delta.x,delta.z)
		return a.from+barrel.transform*Vector3(0,1.36,1.5)
	if a.has("mounts") and a.mounts.has(kind):
		# Shots originate before the movement step. Use the previous pose
		# to keep the muzzle on the model at the first interpolated frame.
		var rot:=Basis(Vector3.UP,a.angle+a.drive.heading)
		return a.from+a.model.position+rot*(a.mounts[kind]*a.model.scale.x)
	return a.from+Vector3.UP*2.56

func _spark(pos:Vector3,r:float,ink:Color,tilt:=0.0):
	var rot:=_view*Basis(Vector3.BACK,tilt)
	_chips.put(pos,Vector3(.31,1.18,.24)*r,ink,rot)
	_chips.put(pos,Vector3(.98,.31,.23)*r,ink,rot)

func _tank_shot(shot:Dictionary,target:Vector3,age:float):
	# The arc and its tangent share one clock. A brief bright tip and a
	# tapering team-color trace keep crossfire readable at map scale.
	var travel:Vector3=target-shot.from
	var lift:=minf(.59,.074*travel.length())
	if age<.15:
		var size:=.81*(1-age/.15)
		_spark(shot.from,size*1.55,GOLD,age*7.0)
		_spark(shot.from,size,WHITE,age*7.0+.73)
	if age<FLIGHT+.08:
		for i in 6:
			var u:float=(age-i*.015)/FLIGHT
			if u<0 or u>=1:continue
			var pos:Vector3=shot.from+travel*u+Vector3.UP*(4*lift*u*(1-u))
			var tangent:=travel+Vector3.UP*(4*lift*(1-2*u))
			var orient:=Basis(Quaternion(Vector3.UP,tangent.normalized())) if tangent.length_squared()>.0001 else _view
			var radius:=.35-.045*i
			_chips.put(pos,Vector3(1,2.43,1)*radius,WHITE if i==0 else shot.tracer,orient)
	if age<FLIGHT:return
	var t:=age-FLIGHT
	var u:=t/(LIFE-FLIGHT)
	var size:=1.42 if shot.knockout else 1.0
	var r:=size*(.22+1.04*(1-(1-u)*(1-u)))
	_rings.put(target,Vector3.ONE*r,Color(GOLD,1-u))
	if u<.54:
		_spark(target,1.26*size*(1-u/.54),WHITE,u*4)
		_shells.put(target,Vector3.ONE*2*r,Color("ffac33",1-u/.54))
	for j in 8:
		var angle:=j*TAU/8
		var v:=Vector3(1.84*cos(angle),2.6+.63*(j%3),1.84*sin(angle))
		var p:=target+size*v*t+Vector3.DOWN*(5.25*t*t)
		_chips.put(p,Vector3(.21,.52,.22)*(1-u)*size,WHITE if j%3==0 else GOLD,_view*Basis(Vector3.BACK,angle+6*t))

func _flight(shot:Dictionary,target:Vector3,age:float):
	# The trail samples earlier points on the same arc, even when the target
	# shares the shooter's tile. No normalizing a zero-length direction.
	var frost:bool=shot.kind=="frost_cannon"
	var pulse:bool=shot.kind=="pulse_cannon"
	var lift:=clampf(shot.from.distance_to(target)*.18,.54,1.7)
	var tip:Vector3=shot.from
	if shot.has("emitter"):
		var a:Dictionary=shot.emitter
		tip=a.root.position+a.model.transform*shot.mount
	for j in (0 if shot.splash else 6):
		var u:float=(age-j*.019)/FLIGHT
		if u<0 or u>=1:continue
		var start:Vector3=shot.from.lerp(tip,j*.2)
		var pos:=start.lerp(target,u)+Vector3.UP*(4*lift*u*(1-u))
		var size:=.53-.078*j
		if frost:
			var spin:=_view*Basis(Vector3.BACK,u*4+PI*.25)
			_chips.put(pos,Vector3(.94,1.26,.52)*size,FROST if j%2==0 else Color("1271e9"),spin)
			if j==0:_spark(pos+_view.z*.15,.29,Color.WHITE,u*4)
		elif pulse:
			if j==0:
				_rings.put(pos,Vector3.ONE*.47,PULSE,_view*Basis(Vector3.RIGHT,1.01))
				_spark(pos,.68,GOLD,u*3)
			else:_spark(pos,size*.6,WHITE if j%2 else PULSE,u*3)
		else:
			_shells.put(pos,Vector3.ONE*size*1.21,BUBBLE if j%2==0 else Color("ff78bb"))
	if age<FLIGHT:
		if not shot.splash:_spark(tip,.66*(1-age/FLIGHT),WHITE,age*3)
		if shot.caught:
			# The simulation already retired the cloud on this tick.
			for j in [-1,0,1]:
				_shells.put(target+Vector3.RIGHT*(j*.42),Vector3.ONE*(.97-absf(j)*.2),Color("ffc5e3"))

func _impact(shot:Dictionary,pos:Vector3,u:float):
	var fade:=1-u*u
	var alpha:=minf(1,4*(1-u))
	var radius:=1-(1-u)*(1-u)
	var cold:bool=shot.kind=="frost_cannon"
	var pulse:bool=shot.kind=="pulse_cannon"
	if shot.blocked:
		var r:=1.38+.16*sin(PI*u)
		_shells.put(pos,Vector3.ONE*r*2,Color(SHIELD,fade))
		var a:=lerpf(-.9,.95,u)
		_rings.put(pos+Vector3.UP*a*r,Vector3.ONE*sqrt(1-a*a)*r,Color(SHIELD.lightened(.25),alpha))
	elif shot.splash:
		_spark(pos+Vector3.UP*(.5+u),.74*fade,GOLD,u*3)
		return
	elif pulse:
		_rings.put(pos,Vector3.ONE*(.23+1.77*radius),Color(PULSE,alpha))
		_rings.put(pos+Vector3.UP*.09,Vector3.ONE*(.18+1.57*radius),Color(GOLD,alpha))
	elif cold:
		_shells.put(pos,Vector3.ONE*(1.24+radius*.76),Color(FROST,.84*fade))
	else:
		_shells.put(pos,Vector3.ONE*(1.53+radius*.61),Color(BUBBLE,.84*fade))
	for j in 9:
		var angle:=TAU*j/9+u*.55
		var dir:=Vector3(cos(angle),0,sin(angle))
		var p:=pos+dir*(.53+radius*1.13)
		p.y+=u*(1.4+.58*(j%3))-1.28*u*u
		if shot.blocked or pulse:
			var tone:=SHIELD if shot.blocked else GOLD
			_spark(p,.42*(1-u),tone if j%3 else WHITE,u*3+j)
		elif cold:
			var rot:=_view*Basis(Vector3.BACK,angle+3*u)
			_chips.put(p,Vector3(.18,.50,.19)*fade,FROST if j%2 else Color.WHITE,rot)
		elif j%3:
			_shells.put(p,Vector3.ONE*.46*(1-u),BUBBLE if j%2 else Color("ff8edb"))
		else:_spark(p,.37*(1-u),WHITE)

func draw_at(t:float):
	var cam:=get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:_view=global_basis.inverse()*cam.global_basis
	var incoming:Array[Node3D]=[]
	for shot in _shots:
		var age:float=t-shot.time
		if age<0 or age>=LIFE:continue
		var target:Vector3=shot.to
		if is_instance_valid(shot.follow):target=shot.follow.position+Vector3.UP
		if shot.has("tracer") and not shot.blocked:
			_tank_shot(shot,target,age)
			continue
		if age<FLIGHT and shot.kind=="frost_cannon" and not shot.blocked and shot.follow:
			incoming.append(shot.follow)
		if age<FLIGHT+.10:_flight(shot,target,age)
		if age>=FLIGHT:_impact(shot,target,(age-FLIGHT)/(LIFE-FLIGHT))
	for a in _shielded:
		var emitter:Vector3=a.root.position+a.model.transform*a.mounts.shield_emitter
		_rings.put(emitter,Vector3.ONE*(.31+.035*cos(6*t)),SHIELD)
		_spark(emitter+Vector3.UP*.13,.29,SHIELD,t)
	for pawn in _cold:
		if not is_instance_valid(pawn) or not pawn.visible or pawn in incoming:continue
		var center:=pawn.position+Vector3.UP
		_shells.put(center,Vector3(2.27,1.93,2.27),Color(FROST,.46))
		for j in 6:
			var a:=TAU*j/6+t*2.1
			var offset:=Vector3(cos(a),.38*sin(a*3+t*2),sin(a))*1.16
			_chips.put(center+offset,Vector3(.19,.32,.15),Color.WHITE if j%2 else FROST,_view*Basis(Vector3.BACK,a))
	for pool in [_shells,_chips,_rings]:pool.finish()

# Short chirps with independent envelopes. Reuse the PCM buffer for every
# pawn and preview without adding voices or touching the simulation's RNG.
static func sound(kind:String)->AudioStreamWAV:
	if _sounds.has(kind):return _sounds[kind]
	var n:=int(.37*RATE)
	var data:=PackedByteArray()
	data.resize(n*2)
	for i in n:
		var t:=float(i)/RATE
		var v:=0.0
		match kind:
			"shield_emitter":
				v=(.49*sin(TAU*523.25*t)+.27*sin(TAU*784*t)+.19*sin(TAU*1046.5*t))*exp(-7*t)
			"tank":
				# A low drum hit and a softer spring return on the toy barrel.
				var tail:=maxf(0,t-.072)
				v=(.58*sin(TAU*(87*t+2.3*(1-exp(-38*t))))+.24*sin(TAU*233*t))*exp(-13*t)
				v+=.29*sin(TAU*tail*(460-280*tail))*exp(-27*tail)
			"pulse_cannon":
				var phase:=TAU*t*(490-575*t)
				v=(.53*sin(phase)+.22*sin(phase*1.49)+.19*sin(phase*2))*exp(-9*t)
			"frost_cannon":
				var tail:=maxf(0,t-.064)
				v=.55*sin(TAU*t*1046.5)*exp(-19*t)+.4*sin(TAU*tail*1568)*exp(-13*tail)
			_:
				for j in 3:
					var a:=maxf(0,t-.076*j)
					v+=.71*sin(TAU*a*(340+75*j+2330*a))*exp(-28*a)
		v*=minf(1.0,minf(i,n-1-i)/76.0)
		data.encode_s16(2*i,roundi(30500*clampf(v,-1,1)))
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=data
	_sounds[kind]=wav
	return wav

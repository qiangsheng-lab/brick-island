extends Node3D
## Short-lived, purely visual events. All positions sample the simulation's
## clock analytically. Repeated frames, pauses and fast-forward never age a
## particle or consume a random number.
const Modes = preload("res://core/simulation/game_modes.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const LIMIT:=32
const LIFE:=1.12
const GOLD:=Color("ffbf27")
const ICE:=Color("95efff")
const VIOLET:=Color("bf7aff")
const WOOD:=Color("ff9142")
const PEARL:=Color("fff9da")
var _events:Array[Dictionary]=[]
var _previous:=PackedByteArray()
var _auras:Array[Node3D]=[]
var _tick:=-1
var _blocks:MultiMesh
var _bubbles:MultiMesh
var _n_block:=0
var _n_bubble:=0
var _view:=Basis.IDENTITY

func _init():
	var block:=BoxMesh.new()
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	block.material=paint
	_blocks=_batch("Sparkles",block,LIMIT*14)
	# Thin soap film with a bright rim and two reflected dots. No screen
	# texture or depth readback is required on the tablet.
	var bubble:=SphereMesh.new()
	bubble.radius=.5
	bubble.height=1
	bubble.radial_segments=12
	bubble.rings=6
	var soap:=ShaderMaterial.new()
	soap.shader=Shader.new()
	soap.shader.code="""
shader_type spatial;
render_mode unshaded, cull_back;
void fragment(){
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(n,VIEW),0.0,1.0);
	float glint = smoothstep(0.96,0.99,dot(n,vec3(-0.43,0.53,0.73)))
				+ smoothstep(0.989,0.997,dot(n,vec3(0.12,0.68,0.72)));
	ALBEDO=mix(COLOR.rgb,vec3(1.0),min(1.0,glint+edge*0.78));
	ALPHA=COLOR.a*min(1.0,0.42+edge*0.7+glint);
}
"""
	bubble.material=soap
	_bubbles=_batch("Bubbles",bubble,LIMIT*9)

func _batch(label:String,mesh:Mesh,limit:int)->MultiMesh:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=mesh
	batch.instance_count=limit
	batch.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.name=label
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch

func reset():
	_tick=-1
	_events.clear()
	_previous.clear()
	_auras.clear()
	_blocks.visible_instance_count=0
	_bubbles.visible_instance_count=0

func step(sim,pawns:Array):
	if sim.ticks<_tick:reset()
	if sim.ticks==_tick:return
	_tick=sim.ticks
	_auras.clear()
	var now:=(_tick-1)*Sim.STEP
	while not _events.is_empty() and now-_events[0].time>=LIFE:_events.pop_front()
	_previous.resize(sim.units.size())
	for i in sim.units.size():
		var u:Dictionary=sim.units[i]
		if not u.active:continue
		if u.glow and i<pawns.size() and pawns[i].has("aura"):_auras.append(pawns[i].aura)
		if u.kind==2:
			var hit:int=u.get("hit_index",-1)
			if u.glow==6 and hit>=0 and hit<sim.units.size():
				var target:Dictionary=sim.units[hit]
				var end:Vector3=target.pos+Vector3.UP*(1.2 if target.kind==4 else 1.05)
				_emit("catch" if target.kind==4 and not target.active else "slow",u.pos+Vector3.UP*2.56,end,i,u.team)
			continue
		var flags:=int(u.load)+2*int(u.hold)
		var old:=_previous[i]
		_previous[i]=flags
		if _tick==0 or flags==old or u.get("repair",0)>0:continue
		if u.hold:
			_emit("claim",u.pos,u.pos+Vector3.UP*2.2,i,u.team)
		elif u.load or old&1:
			var kind:="take" if u.load else "deliver"
			if sim.mode==Modes.Id.TRANSPORT:kind+="_wood"
			_emit(kind,u.pos,u.pos+Vector3.UP*2.65,i,u.team)

func _emit(kind:String,origin:Vector3,end:Vector3,id:int,team:int):
	if _events.size()>=LIMIT:_events.pop_front()
	_events.append({"kind":kind,"start":origin,"end":end,"time":(_tick-1)*Sim.STEP,
		"color":Color(Sim.HUES[team]),"angle":float((id*47+_tick*29)%360)*PI/180.0})

func draw_at(t:float):
	for aura in _auras:
		if is_instance_valid(aura):aura.rotation.y=t*2.7
	_n_block=0
	_n_bubble=0
	if not _events.is_empty():
		var cam:=get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:_view=cam.global_basis
		for e in _events:
			var age:float=t-e.time
			if age<0 or age>=LIFE:continue
			if e.kind in ["catch","slow"]:_shot(e,age)
			else:_delivery(e,age)
	_blocks.visible_instance_count=_n_block
	_bubbles.visible_instance_count=_n_bubble

func _block(p:Vector3,size:Vector3,rot:Basis,tint:Color):
	if _n_block>=_blocks.instance_count:return
	_blocks.set_instance_transform(_n_block,Transform3D(rot.scaled_local(size),p))
	_blocks.set_instance_color(_n_block,tint)
	_n_block+=1

func _star(p:Vector3,r:float,tint:Color):
	_block(p,Vector3(.22,1.1,.2)*r,_view,tint)
	_block(p,Vector3(.84,.23,.2)*r,_view,tint)

func _bubble(p:Vector3,diameter:float,tint:Color):
	if _n_bubble>=_bubbles.instance_count:return
	_bubbles.set_instance_transform(_n_bubble,Transform3D(Basis.from_scale(Vector3.ONE*diameter),p))
	_bubbles.set_instance_color(_n_bubble,tint)
	_n_bubble+=1

func _shot(e:Dictionary,age:float):
	# A train of progressively smaller bubbles follows the firing arc.
	var flight:=.19
	for j in 4:
		var f:float=(age-j*.036)/flight
		if f<0 or f>=1:continue
		var p:Vector3=e.start.lerp(e.end,f)+Vector3.UP*(2.1*f*(1-f))
		_bubble(p,.63-.125*j,ICE if j%2==0 else e.color.lightened(.55))
	if age<flight:_star(e.start,.54*(1-age/flight),PEARL)
	# The sim already removed this cloud. Recreate a shrinking puff in
	# place until the bubble reaches it, then scatter the foam.
	var caught:bool=e.kind=="catch"
	if caught and age<flight:
		for j in [-1,0,1]:
			_bubble(e.end+Vector3.RIGHT*(j*.41),.91-absf(j)*.23,Color("ffcfee"))
		return
	var u:float=(age-flight)/(LIFE-flight)
	if u<0:return
	if not caught:_bubble(e.end,1.92*minf(1,.42+u*3),Color(ICE,.64*(1-u*u)))
	for j in 7:
		var a:float=e.angle+TAU*j/7
		var dir:=Vector3(cos(a),0,sin(a))
		var point:Vector3=e.end+dir*(.33+u*(1.25-.13*(j%3)))+Vector3.UP*(u*(1.33+.37*(j%3))-.49*u*u)
		if j%2==0:_bubble(point,(.48 if caught else .27)*(1-u),Color("ffd9ee") if caught else ICE)
		else:_star(point,.48*(1-u),GOLD if caught else PEARL)

func _delivery(e:Dictionary,age:float):
	var u:=age/LIFE
	var take:bool=e.kind.begins_with("take")
	var wood:bool=e.kind.ends_with("_wood")
	var ink:Color=e.color if e.kind=="claim" else (WOOD if wood else VIOLET)
	# Gather around a pickup, fan out at the destination. The coloured
	# brick chips rise and fall while the larger stars shrink away.
	for i in 9:
		var a:float=e.angle+TAU*i/9+.78*u
		var dir:=Vector3(cos(a),0,sin(a))
		var r:=1.47-.96*u if take else .43+u*(1.38+.16*(i%3))
		var p:Vector3=e.end+dir*r
		p.y+=(u*(2.7+.45*(i%3))-3.3*u*u)-(.95*(1-u) if take else 0.0)
		var sz:=1-u*u
		if i%3==0:_star(p,.49*sz,PEARL if take else GOLD)
		else:
			var color:Color=ink if i%3==1 else (GOLD if wood else e.color)
			var dims:=Vector3(.32,.16,.14) if wood else Vector3(.19,.19,.19)
			_block(p,dims*sz,Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,a+u*7.0),color)

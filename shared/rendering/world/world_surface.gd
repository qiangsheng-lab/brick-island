extends Node3D
## Contact effects live only in the stage. Sample the same position interval
## as the wheels. A paused game, a single step and a replay use the same clock.
const Sim=preload("res://core/simulation/world_sim.gd")
const WATER_Y:=.015
const STEP_LENGTH:=preload("res://shared/rendering/world/world_actors.gd").STEP_LENGTH
const GROUSER:=.19
const MARK=0
const PUFF=1
const CHIP=2
const DROP=3
const RIPPLE=4
const CAP=[520,116,132,204,60]
# Ground impression color, opacity and retention in simulation seconds.
const PRINTS={
	1:["468c3d",.55,3.4],2:["be7b32",.68,6.4],3:["926448",.32,1.4],
	4:["87b4dd",.82,7.2],5:["633520",.81,6.0],6:["6a3423",.32,1.2],
	Sim.GRAVEL:["43536a",.54,3.2],Sim.ICE:["eafcff",.76,2.1]}
var _batches:Array[MultiMesh]=[]
var _items:Array=[]
var _next:Array[int]=[]
var _rng:=RandomNumberGenerator.new()
var _last_tick:=-1

class Fleck:
	var born:float
	var life:float
	var center:Vector3
	var dimensions:Vector3
	var tint:Color
	var velocity:Vector3
	var yaw:float
	var spin:float

func _ready():
	var sphere:=SphereMesh.new()
	sphere.radial_segments=8
	sphere.rings=4
	var ring:=TorusMesh.new()
	ring.inner_radius=.423
	ring.outer_radius=.5
	ring.rings=22
	ring.ring_segments=4
	var meshes:=[BoxMesh.new(),sphere,BoxMesh.new(),sphere,ring]
	for k in CAP.size():
		var mat:=StandardMaterial3D.new()
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.render_priority=1 if k==MARK else 2
		var mm:=MultiMesh.new()
		mm.mesh=meshes[k]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.instance_count=CAP[k]
		mm.visible_instance_count=0
		_batches.append(mm)
		_items.append([])
		_next.append(0)
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.material_override=mat
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	reset()

func reset():
	_last_tick=-1
	_rng.seed=739187
	for k in _batches.size():
		_batches[k].visible_instance_count=0
		_items[k].clear()
		_next[k]=0

func _add(k:int,time:float,life:float,pos:Vector3,dimensions:Vector3,tint:Color,yaw:=0.0,velocity:=Vector3.ZERO,spin:=0.0):
	var list:Array=_items[k]
	if list.size()<CAP[k]:list.append(Fleck.new())
	var f:Fleck=list[_next[k]]
	_next[k]=(_next[k]+1)%CAP[k]
	f.born=time
	f.life=life
	f.center=pos
	f.dimensions=dimensions
	f.tint=tint
	f.velocity=velocity
	f.yaw=yaw
	f.spin=spin

func _between(a:float,b:float)->float:
	return _rng.randf_range(a,b)

func _ground(board:Dictionary,pos:Vector3)->int:
	var x:=roundi(pos.x)
	var z:=roundi(pos.z)
	if x<0 or z<0 or x>=int(board.n) or z>=int(board.n):return -1
	var tile:=int(board.tiles[z*int(board.n)+x])
	# Don't stamp a distant cliff or buildings at a hairpin.
	if not Sim.passable(tile) or absf(Sim.y(tile)-pos.y)>.54:return -1
	return tile

func _print(pos:Vector3,time:float,kind:int,ground:int,angle:float,side:float,width:float,track:bool):
	var info:Array=PRINTS[ground]
	var tint:=Color(info[0],info[1])
	var life:float=info[2]
	var axis:=Basis(Vector3.UP,angle)
	if kind!=0:
		# Alternating heel/toe pairs, squared off for a robot.
		var toe:=.175 if kind==3 else .142
		_add(MARK,time,life,pos+axis.z*.052,Vector3(toe,.012,.132),tint,angle+side*.085)
		_add(MARK,time,life,pos-axis.z*.068,Vector3(toe*.76,.012,.062),tint,angle)
	elif track:
		# A short bar for each tread, with a lighter raised edge in soft soil.
		_add(MARK,time,life,pos,Vector3(width,.012,.113),tint,angle)
		if ground in [2,4,5]:
			_add(MARK,time,life,pos-axis.z*.069,Vector3(width,.012,.021),Color("fffae65c"),angle)
	else:
		for sign_ in [-1,1]:
			_add(MARK,time,life,pos+axis.x*width*.26*sign_,Vector3(width*.38,.012,GROUSER*.96),tint,angle)

func _splash(pos:Vector3,time:float,angle:float,side:float,size:float,pace:float):
	var axis:=Basis(Vector3.UP,angle)
	var span:=(.73+.12*pace)*size
	_add(RIPPLE,time,.57,pos+Vector3.UP*.012,Vector3(span,.23,span*1.48),Color("deffffdf"),angle)
	# The outer sheet falls away from the tread, then breaks into droplets.
	for j in (6 if size>.7 else 3):
		var shade:=Color("efffff") if j%3==0 else Color("80eefb")
		var h:=_between(2.15,3.92)*size*sqrt(pace)
		var out:=axis.x*side*_between(.82,1.95)*size
		var v:=out-axis.z*_between(.12,1.14)*size+Vector3.UP*h
		var r:=size*_between(.066,.163)
		var start:=pos+axis.z*_between(-.13,.12)*size
		_add(DROP,time,2*h/10.5,start,Vector3(r,r*1.67,r),shade,angle,v)
	for j in 2:
		var foam:=pos+axis.x*side*_between(0,.12)
		_add(PUFF,time,.36,foam,Vector3(.27,.17,.26)*size,Color("d6fffee0"),angle,axis.x*side*.64-axis.z*.43+Vector3.UP*.21)

func _disturb(pos:Vector3,time:float,angle:float,side:float,ground:int,size:float,pace:float):
	var axis:=Basis(Vector3.UP,angle)
	var away:=(axis.x*side*_between(.23,.81)-axis.z*_between(.4,1.14))*pace
	if ground in [2,3,4]:
		var powder:=Color("e4a55fa8") if ground==2 else (Color("ffffffe0") if ground==4 else Color("ffebcc62"))
		var r:=size*_between(.32,.51)*(1.0 if ground==2 else .68)
		var drift:=away*.72+Vector3.UP*_between(.47,.95)
		_add(PUFF,time,_between(.46,.82) if ground!=3 else .34,pos+Vector3.UP*.06,Vector3(r,r*.81,r),powder,angle,drift)
	if ground in [3,6]:return
	var ink:Color
	match ground:
		1:ink=Color("74bc37") if _rng.randf()<.5 else Color("3e9c44")
		2:ink=Color("efae51")
		4:ink=Color("ffffff")
		Sim.GRAVEL:ink=Color("536173") if _rng.randf()<.5 else Color("bac8cf")
		Sim.ICE:ink=Color("dcfbff") if _rng.randf()<.5 else Color("77deff")
		_:ink=Color("814226") if _rng.randf()<.5 else Color("b16538")
	var count:=3 if ground==5 else (2 if ground in [Sim.GRAVEL,Sim.ICE] else 1)
	for j in count:
		var r:=_between(.056,.15)*size
		var dim:=Vector3(r*.54,r*.28,r*1.46) if ground==1 else Vector3(r,r*.7,r*.84)
		if ground==Sim.ICE:dim=Vector3(r*.52,r*.27,r*1.9)
		var v:=away*_between(.6,1.5)+Vector3.UP*_between(1.05,2.92)*size*pace
		_add(CHIP,time,2*v.y/10.5,pos+Vector3.UP*.029,dim,ink,angle,v,_between(-9,9))

func _contact(sim,pos:Vector3,time:float,angle:float,side:float,pace:float,kind:int,lane:Dictionary,front:bool):
	var tile:=_ground(sim.board,pos)
	if tile<0:return
	var k:=tile%20
	var weight:=1.0 if kind==0 else (.74 if kind==3 else .67)
	var shallow:=k==Sim.SHALLOW
	pos.y=WATER_Y if shallow else Sim.y(tile)
	if shallow:
		if not front and kind==0:
			_add(RIPPLE,time,.89,pos+Vector3.UP*.009,Vector3(.89,.21,1.18),Color("c7faffc7"),angle)
		else:_splash(pos,time,angle,side,weight,pace)
		return
	if front:return
	var snow:bool=(sim.weather==4 and k!=Sim.ICE) or k==4
	var wet:bool=sim.weather==3 and not snow and k not in [5,Sim.ICE]
	var surface:=4 if snow else (k if PRINTS.has(k) else 1)
	pos.y+=.014
	if wet:
		_splash(pos,time,angle,side,weight*.47,pace)
		if surface in [3,6]:return
		if surface!=Sim.GRAVEL:surface=5
	_print(pos,time,kind,surface,angle,side,lane.get("width",.15),lane.get("track",false))
	_disturb(pos,time,angle,side,surface,weight,pace)

func _vehicle(sim,a:Dictionary,travel:float,turn:float,t:float):
	if not a.has("drive"):return
	for lane in a.drive.lanes:
		var path:float=travel-lane.x*turn
		if absf(path)<.00001:continue
		var gap:float=GROUSER-lane.get("carry",0.0)
		var pace:=clampf(absf(path)*3.2,.68,1.26)
		var side:=1.0 if lane.x>=0 else -1.0
		while gap<=absf(path):
			var alpha:=gap/absf(path)
			var angle:float=lerp_angle(a.angle,a.yaw,alpha)
			var basis:=Basis(Vector3.UP,angle)
			var center:Vector3=a.from.lerp(a.target,alpha)+basis.x*lane.x
			var rear:float=lane.back if path>0 else lane.front
			var nose:float=lane.front if path>0 else lane.back
			var at:=t+alpha*Sim.STEP
			_contact(sim,center+basis.z*rear,at,angle,side,pace,0,lane,false)
			_contact(sim,center+basis.z*nose+basis.x*side*lane.width*.46,at,angle,side,pace,0,lane,true)
			gap+=GROUSER
		lane.carry=fposmod(lane.get("carry",0.0)+absf(path),GROUSER)

func _feet(sim,a:Dictionary,kind:int,travel:float,t:float):
	if travel<=0:return
	var dist:float=a.get("walked",0.0)
	var step:=floori(dist/STEP_LENGTH)+1
	while step*STEP_LENGTH<=dist+travel:
		var alpha:float=(step*STEP_LENGTH-dist)/travel
		var side:float=-1.0 if step%2 else 1.0
		var angle:float=lerp_angle(a.angle,a.yaw,alpha)
		var offset:=.397 if kind==3 else .18
		var p:Vector3=a.from.lerp(a.target,alpha)+Basis(Vector3.UP,angle).x*side*offset
		_contact(sim,p,t+alpha*Sim.STEP,angle,side,.96,kind,{},false)
		step+=1
	a.walked=dist+travel

func step(sim,pawns:Array):
	if sim.ticks<=_last_tick:return
	_last_tick=sim.ticks
	if _last_tick==0:return
	var t:=(_last_tick-1)*Sim.STEP
	for i in pawns.size():
		var u:Dictionary=sim.units[i]
		if not u.active or u.kind in [2,4]:continue
		var a:Dictionary=pawns[i]
		var distance:float=a.from.distance_to(a.target)
		if u.kind==0:
			_vehicle(sim,a,distance,lerp_angle(a.angle,a.yaw,1.0)-a.angle,t)
		else:_feet(sim,a,u.kind,distance,t)

func draw_at(t:float):
	for k in _batches.size():
		var mm:=_batches[k]
		var count:=0
		for f:Fleck in _items[k]:
			var age:=t-f.born
			if age<0 or age>=f.life:continue
			var ratio:=age/f.life
			var tint:=f.tint
			var pos:=f.center+f.velocity*age
			var dim:=f.dimensions
			var b:=Basis(Vector3.UP,f.yaw)
			match k:
				MARK:tint.a*=1.0-smoothstep(.54,1.0,ratio)
				PUFF:
					dim*=.36+1.6*ratio
					tint.a*=1.0-ratio*ratio
				RIPPLE:
					dim*=.35+ratio
					tint.a*=1.0-ratio
				DROP,CHIP:
					pos.y-=5.25*age*age
					dim*=1.0-ratio*ratio*.71
					if k==CHIP:b=b.rotated(Vector3.RIGHT,age*f.spin)
					else:b=b.rotated(b.z,-signf(f.velocity.dot(b.x))*(1.0+ratio)*.58)
			mm.set_instance_transform(count,Transform3D(b.scaled_local(dim),pos))
			mm.set_instance_color(count,tint)
			count+=1
		mm.visible_instance_count=count

extends RefCounted
## Render-only running gear. Use the same physical part nodes as the workshop,
## but keep odometers on the pawn so two copies never share their animation.
const Bricks=preload("res://shared/rendering/bricks.gd")
const Belt=preload("res://shared/rendering/world/world_belt.gd")
const UNIT=Bricks.UNIT
var heading:=0.0
# Contact strips, in map units after orienting the saved assembly.
var lanes:Array=[]
var _scale:float
var _wheels:Array=[]
var _marks:MultiMesh
var _drawn_distance:float=INF
var _drawn_yaw:float=INF
var _distance:=0.0
var _yaw:=0.0
var _step_distance:=0.0
var _step_yaw:=0.0

func _init(model:Node3D,parts:Array):
	_scale=model.scale.x
	var defs:=Bricks.catalog()
	var mark_count:=0
	var first:=-1
	var belts:={}
	for belt in Belt.find(model,parts):belts[belt.wheel_index]=belt
	for i in parts.size():
		var def:Dictionary=defs[parts[i].kind]
		if def.role not in ["track","wheel"]:continue
		if first<0 or parts[i].y<parts[first].y:first=i
		var track:bool=def.role=="track"
		var radius:=Bricks.TREAD_RADIUS if track else minf(def.d,def.h*UNIT)*.5
		var node:Node3D=model.get_child(i)
		var rotors:Array[Node3D]=[]
		for obj in node.get_children():
			if String(obj.name).begins_with("Rotor"):rotors.append(obj)
		var ink:=Color("153f70") if Color(parts[i].c).get_luminance()>.38 else Color("fff2ac")
		_wheels.append({"node":node,"radius":radius,"track":track,"rotors":rotors,"width":float(def.w),
			"belt":belts.get(i),"ink":ink,"orient":Basis(Vector3.UP,int(parts[i].r)*PI*.5)})
		mark_count+=rotors.size()*2+(4 if track else 0)
	if first<0:return
	# Assemblies may be stored facing sideways. The forward axis of a
	# mirrored part is still local +Z, only its local X axis changes sign.
	heading=-int(parts[first].r)*PI*.5
	var facing:=Basis(Vector3.UP,heading)
	for wheel in _wheels:
		var offset:Vector3=facing*wheel.node.position
		var orient:Basis=wheel.orient
		var axis:Vector3=facing*orient.z
		wheel.forward=roundf(axis.z)
		wheel.lever=offset.z*roundf(axis.x)-offset.x*wheel.forward
		wheel.mount=Transform3D(orient,wheel.node.position)
		wheel.offset=offset
	_make_marks(model,mark_count)
	refresh_contacts()
	sample(1.0)

# A missing wheel no longer leaves marks or a contact strip behind. Keep
# odometers on the surviving wheels, and restore the same nodes after repair.
func refresh_contacts():
	lanes.clear()
	for w in _wheels:
		if w.belt:w.belt.refresh(w.node.visible)
		if w.node.visible and w.forward and w.offset.y<=UNIT+.001:
			_add_contact(w,w.offset)
	_drawn_distance=INF

func _add_contact(w:Dictionary,offset:Vector3):
	var half:float=Bricks.TREAD_SPAN*.5 if w.track else 0.0
	var x:=offset.x*_scale
	var span:=Vector2(offset.z-half,offset.z+half)*_scale
	var belted:bool=w.track or (w.belt!=null and w.belt.intact)
	for lane in lanes:
		if absf(x-lane.x)>.04:continue
		lane.back=minf(lane.back,span.x)
		lane.front=maxf(lane.front,span.y)
		lane.track=lane.track or belted
		return
	lanes.append({"x":x,"back":span.x,"front":span.y,"width":clampf(w.width*_scale,.07,.4),
		"track":belted})

func has_wheels()->bool:
	return not _wheels.is_empty()

func advance(travel:float,turn:float):
	_distance+=_step_distance
	_yaw+=_step_yaw
	_step_distance=travel/_scale
	_step_yaw=turn

func sample(alpha:float):
	if _wheels.is_empty():return
	var distance:=_distance+alpha*_step_distance
	var yaw:=_yaw+alpha*_step_yaw
	if distance==_drawn_distance and yaw==_drawn_yaw:return
	_drawn_distance=distance
	_drawn_yaw=yaw
	var cursor:=0
	for w in _wheels:
		if not w.node.visible:
			for j in w.rotors.size()*2+(4 if w.track else 0):
				_marks.set_instance_transform(cursor,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
				cursor+=1
			continue
		# Project the contact's displacement onto this wheel's rolling axis.
		# In a tight turn the inner track can even move backwards.
		var path:float=distance*w.forward+yaw*w.lever
		var turns:float=path/(TAU*w.radius)
		Bricks.drive(w.node,turns)
		if w.belt:w.belt.sample(path)
		for rotor in w.rotors:
			var r:float=w.radius
			if w.track:r=1.126 if is_equal_approx(rotor.position.y,1.53) else 1.40
			var edge:float=.944 if w.track else w.width*.495
			var hub:Transform3D=w.mount*rotor.transform
			for side in [-1,1]:
				_marks.set_instance_transform(cursor,hub*Transform3D(Basis.from_scale(Vector3(.07,r*.56,r*.22)),Vector3(side*edge,r*.576,0)))
				cursor+=1
		if w.track:
			for shoe in [2,12,22,32]:
				var link:Transform3D=w.mount*Bricks.tread_transform(shoe,turns)
				_marks.set_instance_transform(cursor,link*Transform3D(Basis.from_scale(Vector3(2.01,.34,.38)),Vector3.UP*.054))
				cursor+=1

# A single instanced mesh per transport carries an asymmetric index on each
# hub and four marked belt links. Repeating dark shoes otherwise alias badly
# on a small tablet. No changes to the shared meshes or paint in the workshop.
func _make_marks(model:Node3D,count:int):
	var mesh:=BoxMesh.new()
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.roughness=.54
	mesh.material=paint
	_marks=MultiMesh.new()
	_marks.mesh=mesh
	_marks.transform_format=MultiMesh.TRANSFORM_3D
	_marks.use_colors=true
	_marks.instance_count=count
	var cursor:=0
	for w in _wheels:
		for j in w.rotors.size()*2:
			_marks.set_instance_color(cursor,w.ink)
			cursor+=1
		if w.track:
			for j in 4:
				_marks.set_instance_color(cursor,Color("ffb125"))
				cursor+=1
	var markers:=MultiMeshInstance3D.new()
	markers.name="RunningMarks"
	markers.multimesh=_marks
	markers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(markers)

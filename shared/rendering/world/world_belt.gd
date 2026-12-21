extends RefCounted
## Manually placed links have unequal pitch on vertical and horizontal runs.
## Keep the builder's exact outline and move the hinge pins along its sides.
const VehiclePhysics=preload("res://core/physics/vehicle_physics.gd")
var wheel_index:int
var intact:=true
var _segments:Array[Node3D]=[]
var _path:=Curve3D.new()
var _pins:=MultiMesh.new()
var _axis:Basis
var _length:float

static func find(model:Node3D,parts:Array)->Array:
	if not parts.any(func(p):return p.kind=="link"):return []
	var groups:Dictionary=VehiclePhysics.analyze(parts).links
	var seen:={}
	var belts:=[]
	for wheel in groups:
		var ids:Array=groups[wheel]
		if seen.has(ids[0]):continue
		seen[ids[0]]=true
		var belt:=new()
		belt.wheel_index=wheel
		belt._build(model,ids)
		belts.append(belt)
	return belts

func _build(model:Node3D,ids:Array):
	var wheel:Node3D=model.get_child(wheel_index)
	var forward:=wheel.basis.z
	# Lab walks a closed two-neighbour component depth first, so reversing
	# the sequence if needed puts the upper run along the axle's local +Z.
	var points:=PackedVector3Array()
	var area:=0.0
	for id in ids:
		var part:Node3D=model.get_child(id)
		_segments.append(part)
		points.append(part.position+Vector3.UP*.113)
	for i in points.size():
		area+=(points[i].y+points[i-1].y)*forward.dot(points[i]-points[i-1])
	if area<0:points.reverse()
	_path.bake_interval=.06
	for point in points:_path.add_point(point)
	_path.add_point(points[0])
	_length=_path.get_baked_length()
	_axis=Basis(Vector3.UP,PI*.5 if absf(forward.x)>.5 else 0.0)*Basis(Vector3.BACK,PI*.5)
	var pin:=CylinderMesh.new()
	pin.top_radius=.15
	pin.bottom_radius=.15
	pin.radial_segments=8
	pin.rings=0
	pin.height=1.998
	var color:=StandardMaterial3D.new()
	color.vertex_color_use_as_albedo=true
	color.vertex_color_is_srgb=true
	pin.material=color
	_pins.mesh=pin
	_pins.transform_format=MultiMesh.TRANSFORM_3D
	_pins.use_colors=true
	_pins.instance_count=roundi(_length/.62)
	for i in _pins.instance_count:
		_pins.set_instance_color(i,Color("ffcb36") if i%5<2 else Color("244061"))
	var band:=MultiMeshInstance3D.new()
	band.name="BeltPins%d"%wheel_index
	band.multimesh=_pins
	band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(band)
	sample(0.0)

func _position(i:int,distance:float)->Vector3:
	var offset:=fposmod(distance+_length*i/_pins.instance_count,_length)
	return _path.sample_baked(offset)

func refresh(wheel_visible:bool):
	intact=wheel_visible and _segments.all(func(segment):return segment.visible)
	_pins.visible_instance_count=-1 if intact else 0

func sample(distance:float):
	if not intact:return
	for i in _pins.instance_count:
		_pins.set_instance_transform(i,Transform3D(_axis,_position(i,distance)))

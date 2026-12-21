extends SceneTree
const Belt=preload("res://shared/rendering/world/world_belt.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const Lab=preload("res://features/test_drive/lab.gd")
var checks:=0
var failures:=0

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		push_error(description)
		failures+=1

func _piece(kind:String,x:int,z:int,y:int)->Dictionary:
	return {"kind":kind,"x":x,"y":y,"z":z,"r":0,"c":"f47f29"}

func _vehicle()->Array:
	var parts:=[_piece("battery",-6,-1,4),_piece("motor",-2,-1,4),_piece("gear_8",0,0,4),
		_piece("gear_16",0,2,1),_piece("wheel",1,2,1),_piece("wheel",1,6,1)]
	for z in range(1,11):
		parts.append(_piece("link",1,z,0))
		parts.append(_piece("link",1,z,12))
	for y in range(1,12):
		parts.append(_piece("link",1,1,y))
		parts.append(_piece("link",1,10,y))
	return parts

func _position(belt:Belt,i:int,distance:float)->Vector3:
	# The dummy headless renderer discards instance transform writes.
	if DisplayServer.get_name()=="headless":return belt._position(i,distance)
	return belt._pins.get_instance_transform(i).origin

func _exercise(parts:Array):
	var original:=parts.duplicate(true)
	var model:=Assembly.make(parts)
	var belts:=Belt.find(model,parts)
	check(Lab.analyze(parts).links.size()==2,"The same closed chain drives two wheels")
	check(belts.size()==1,"Only one visual band per closed contour")
	if belts.size()==1:
		var belt=belts[0]
		var forward:Vector3=model.get_child(belt.wheel_index).basis.z
		var positions:=PackedVector3Array()
		var index:=-1
		var top:float=model.get_child(7).position.y+.113
		for i in belt._pins.instance_count:
			var position:Vector3=_position(belt,i,0.0)
			if is_equal_approx(position.y,top) and absf(position.dot(forward))<1.0:index=i
			positions.append(position)
		check(index>=0,"There is a pin on the upper straight run")
		if index>=0:
			for distance in [.25,-.25,belt._length+.25,.25,0.0]:
				belt.sample(distance)
				var actual:Vector3=_position(belt,index,distance)
				var expected:Vector3=positions[index]+forward*(.25 if distance>0 else distance)
				check(actual.distance_to(expected)<.001,"Wheel-relative motion, reverse and wrap stay continuous")
				var gap:=INF
				for i in positions.size():
					var j:=(i+1)%positions.size()
					var a:Vector3=_position(belt,i,distance)
					var b:Vector3=_position(belt,j,distance)
					gap=minf(gap,a.distance_to(b))
				check(gap>.3,"Neighbouring pins cannot overlap at corners")
		check(parts==original,"Animation never changes the saved build")
	model.free()

func _initialize():
	var parts:=_vehicle()
	for i in 4:
		_exercise(parts)
		parts=Assembly.turn(parts)
	_exercise(Assembly.turn(parts,true))
	parts.pop_back()
	var model:=Assembly.make(parts)
	check(Belt.find(model,parts).is_empty() and model.get_child_count()==parts.size(),"An open chain stays untouched")
	model.free()
	print("Manual tread: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

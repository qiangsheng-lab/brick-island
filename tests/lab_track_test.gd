extends SceneTree
## Keep the selectable courses and road textures independent. The rendering
## check also inspects each two-cell road segment with an OpenGL display.
const Track = preload("res://features/test_drive/lab_track.gd")
var checks := 0
var failures := 0

func _check(ok:bool, title:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Track: "+title)

func _profile(scene:int, grade:int) -> void:
	var name_ := "%s %d°" % [Track.SCENES[scene],grade]
	var peak := 0.0
	var limit := tan(deg_to_rad(grade))
	var previous := 0.0
	var bounded := true
	var smooth := true
	var level := true
	var ascents := 0
	var ascending := false
	for i in range(-40,Track.END*4+41):
		var z := i*0.25
		var height := Track.height_at(z,grade,scene)
		var slope := Track.grade_at(z,grade,scene)
		if z<=0 or z>=Track.END or grade==0:
			level = level and is_zero_approx(height) and is_zero_approx(slope)
		bounded = bounded and height>=-0.00001 and absf(slope)<=limit+0.00001
		smooth = smooth and absf(height-previous)<=limit*0.25+0.00001
		if height>previous and not ascending: ascents += 1
		ascending = height>previous
		peak = maxf(peak,absf(slope))
		previous = height
	_check(level,name_+" level launch / finish")
	_check(bounded and smooth,name_+" continuous profile within grade")
	_check(is_equal_approx(peak,limit),name_+" reaches target slope")
	_check(ascents==(0 if grade==0 else [1,1,3,2,1,2][scene]),name_+" ascent count")

func _deck(boxes:MultiMesh,scene:int,grade:int) -> bool:
	var count := 0
	for i in boxes.instance_count:
		var beam := boxes.get_instance_transform(i)
		if not is_equal_approx(beam.basis.x.length(),32.0): continue
		var top := beam*Vector3(0,0.5,0)
		if top.z<0 or top.z>Track.END: continue
		var a := Track.height_at(count*2,grade,scene)
		var b := Track.height_at(count*2+2,grade,scene)
		if absf(top.z-1-count*2)>0.02 or absf(top.y-(a+b)*0.5)>0.02: return false
		if absf(beam.basis.z.y-(b-a))>0.02: return false
		count += 1
	return count*2==Track.END

func _initialize() -> void:
	_check(Track.SCENES.size()==6 and Track.LANES.size()==6,"Six landscapes and six surfaces")
	_check(is_equal_approx(Track.height_at(71,12),34.0*tan(deg_to_rad(12))),"Classic peak preserved")
	_check(is_equal_approx(Track.height_at(28,32,4),Track.height_at(116,32,4)),"Bridge is level")
	var readback := DisplayServer.get_name()!="headless"
	for scene in Track.SCENES.size():
		for grade in [0,8,12,32]: _profile(scene,grade)
		for lane in Track.LANES.size():
			var title := "%s %s" % [Track.SCENES[scene],Track.LANES[lane]]
			var model := Track.create(lane,32,scene)
			_check(model.get_child_count()==3,title+" one batch each for blocks, cylinders and fittings")
			var boxes:MultiMesh = model.get_child(0).multimesh
			var cylinders:MultiMesh = model.get_child(Track.Shape.CYLINDER).multimesh
			var slots:MultiMesh = model.get_child(Track.Shape.SOCKET).multimesh
			_check(cylinders.mesh is CylinderMesh and slots.mesh is ArrayMesh and slots.instance_count>0,title+" distinct socket geometry")
			_check(boxes.instance_count>0 and cylinders.instance_count>0 and boxes.instance_count+cylinders.instance_count+slots.instance_count<6000,title+" bounded geometry")
			if readback: _check(_deck(boxes,scene,32),title+" measured road matches suspension")
			model.free()
	print("Lab courses: %d checks, %d failures, mesh readback %s" % [checks,failures,readback])
	quit(1 if failures else 0)

extends SceneTree
## Run after import: godot --headless -s res://tests/lab_test.gd
const Lab = preload("res://features/test_drive/lab.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const Assembly = preload("res://shared/rendering/assembly.gd")

class Host extends Node:
	var data := {"parts":Bricks.starter(), "program":{}}
	var left_handed := false
	var toasts := []
	var saves := 0
	func rules() -> Dictionary: return preload("res://core/programming/code_vm.gd").new().run(data.program)
	func vehicle() -> Node3D: return Assembly.make(data.parts)
	func toast(s:String) -> void: toasts.append(s)
	func save() -> void: saves += 1
	func go(_page:String) -> void: pass

var failed := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok:bool, title:String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("Lab: "+title)

func _piece(kind:String,x:int,z:int,y:int) -> Dictionary:
	return {"kind":kind,"x":x,"y":y,"z":z,"r":0,"c":"f47f29"}

func _advance(lab:Control, seconds:int=40) -> void:
	for tick in range(seconds*60):
		if not lab.running: return
		lab._physics_process(1.0/60.0)

func _run() -> void:
	var parts := Bricks.starter()
	var initial := Lab.analyze(parts)
	_check(initial.speed>0 and initial.connected==2 and initial.track,"Starter powers both tracks")
	var restored := Lab.analyze(JSON.parse_string(JSON.stringify(parts)))
	_check(is_equal_approx(restored.speed,initial.speed),"Saved assembly retains transmission")
	_check(Lab.analyze(Assembly.turn(parts)).speed==initial.speed,"Rigid assembly rotation preserves shaft connections")
	_check(Lab.analyze(Assembly.turn(parts,true)).speed==initial.speed,"Reflection preserves power")
	_check(Lab.analyze([]).code=="empty","Empty workbench")
	var disconnected := parts.duplicate(true)
	for p in disconnected:
		if p.kind=="battery": p.x+=25
	_check(Lab.analyze(disconnected).code=="wire","Disconnected power bus")
	var geared := [_piece("battery",-6,-1,4),_piece("motor",-2,-1,4),_piece("gear_8",0,0,4),_piece("gear_16",0,2,1),_piece("wheel",1,2,1)]
	var result := Lab.analyze(geared)
	_check(result.speed>0 and is_equal_approx(result.ratio,2.0) and is_equal_approx(result.spins[4],-0.5),"8 to 16 tooth reduction and reversal")
	var broken := geared.duplicate(true)
	broken[3].z+=1
	_check(Lab.analyze(broken).code=="shaft","Separated gears break transmission")
	for z in range(1,7):
		geared.append(_piece("link",1,z,0))
		geared.append(_piece("link",1,z,12))
	for y in range(1,12):
		geared.append(_piece("link",1,1,y))
		geared.append(_piece("link",1,6,y))
	var loop := Lab.analyze(geared)
	_check(loop.track and loop.grip>result.grip,"Closed manual tread increases grip")
	geared.pop_back()
	_check(not Lab.analyze(geared).track,"Loose tread is not functional")
	var host := Host.new()
	root.add_child(host)
	var lab := Lab.new()
	host.add_child(lab)
	lab.size = Vector2(1440,812)
	lab.setup(host)
	lab.set_physics_process(false)
	lab._play("auto")
	_advance(lab)
	_check(lab.ended and lab.pos.y>=144 and lab.elapsed<30,"Starter clears the course")
	var clear_time:float = lab.elapsed
	_check(host.data.has("lab") and host.saves>0,"Record and course settings persisted")
	_check(host.data.lab.best.get(lab._record_key())==clear_time,"Best time stored by test conditions")
	lab._play("auto")
	_advance(lab,1)
	lab._play("auto")
	var stopped_at:float = lab.elapsed
	lab._physics_process(1.0/60.0)
	_check(lab.elapsed==stopped_at,"Paused simulation stays paused")
	lab._play("auto")
	_advance(lab)
	_check(lab.elapsed==clear_time,"Identical starting state and timing")
	lab._terrain(2)
	lab._play("auto")
	_advance(lab)
	_check(lab.banner_text.text=="抓地力不足","Mud causes a traction failure")
	lab._terrain(0)
	lab._load_change(40)
	lab._play("auto")
	_advance(lab)
	_check(lab.banner_text.text=="电机负载过大","Heavy payload stalls motor")
	lab._load_change(-40)
	lab._play("code")
	_advance(lab)
	_check(lab.ended and lab.command_index==8 and lab.pos.length()<0.01,"Execute all four edges of the programmed square")
	lab._reset()
	host.data.program = {"start":[["repeat",2]]}
	lab._play("code")
	_check(not lab.running and not host.toasts.is_empty(),"Reject malformed program")
	lab._toggle_diagnostic()
	_check(lab.inspector.visible and not lab.inspection_paths.is_empty(),"X-ray shows power flow")
	lab._toggle_diagnostic()
	_check(not lab.inspector.visible,"X-ray restores body")
	host.free()
	print("Lab: %d/%d passed." % [checks-failed,checks])
	quit(1 if failed else 0)

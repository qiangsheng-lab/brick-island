extends SceneTree
## Reference values recorded from the original lab controller at 60 Hz.
const Physics = preload("res://core/physics/vehicle_physics.gd")
const Motion = preload("res://core/physics/drive_motion.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const FORWARD = {"n":10000,"op":"move","left":1.0,"right":1.0,"pace":1.0}
const DELTA := 1.0/60.0
var failed := 0
var checks := 0

func _check(ok:bool, title:String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("Vehicle physics: "+title)

func _initialize() -> void:
	var starter := Bricks.starter()
	var stats := Physics.analyze(starter)
	_check(stats.connected == 2 and is_equal_approx(stats.mass,20.911), "starter drivetrain")
	_check(is_equal_approx(stats.speed,1.09479009329699), "starter speed")
	var gears := Physics.analyze(Bricks.presets()["齿轮实验车"])
	_check(gears.ratio == 2 and gears.connected == 4, "geared drivetrain")
	_check(is_equal_approx(gears.speed,1.00235740935606), "geared speed")
	for kind in ["motor","track","battery"]:
		var broken := starter.duplicate(true)
		broken.remove_at(broken.find_custom(func(piece): return piece.kind == kind))
		var damage := Physics.analyze(broken)
		if kind == "battery":
			_check(damage.code == "battery" and damage.speed == 0 and damage.power == 0, "no battery")
		else:
			_check(damage.connected == 1 and damage.power == 0.5, "lost "+kind)
			var expected := 0.78641427789262 if kind == "motor" else 0.81168325997648
			_check(is_equal_approx(damage.speed,expected), "damaged speed "+kind)

	var motion := Motion.new(stats,0,0)
	for tick in 60:
		motion.step(DELTA,FORWARD,0.0,true)
	_check(is_equal_approx(motion.pos.y,10.936279296875), "one second distance")
	_check(is_equal_approx(motion.speed,15.3270613061579), "one second speed")
	_check(is_equal_approx(motion.demand,0.08), "rolling resistance")

	var turn := FORWARD.duplicate()
	turn.merge({"op":"turn","n":90},true)
	motion = Motion.new(stats,0,0)
	var status := Motion.Status.RUNNING
	for tick in 90:
		status = motion.step(DELTA,turn,0.0,false)
		if status != Motion.Status.RUNNING: break
	_check(status == Motion.Status.NEXT and is_equal_approx(motion.heading,PI/2), "turn completion")
	_check(motion.wheel_travel(true,1.0) < 0 and motion.wheel_travel(true,-1.0) > 0, "pivot")

	for lane in [0,2]:
		motion = Motion.new(stats,lane,40 if lane == 0 else 0)
		for tick in 70:
			status = motion.step(DELTA,FORWARD,tan(deg_to_rad(12.0)),true)
			if status != Motion.Status.RUNNING: break
		_check(motion.pos == Vector2.ZERO and motion.wheel_travel(false,0.0) == 0, "blocked on incline")
		if lane == 0:
			_check(status == Motion.Status.OVERLOADED and motion.wheel_travel(true,0.0) == 0, "stall")
		else:
			_check(status == Motion.Status.SLIPPING and motion.wheel_travel(true,0.0) > 0, "slip")
	print("Vehicle physics: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

extends "res://tests/lab_test.gd"
## bricks_test already checks intersections and face connectivity for every
## kit. Here we exercise the saved, editable copies through the actual lab.
const Catalog = preload("res://shared/ui/catalog.gd")
const Track = preload("res://features/test_drive/lab_track.gd")
# Wheels or tracks on the ground, powered contacts, drivetrain type.
const DRIVES = {
	"极地探险车":[2,2,true], "闪电越野车":[4,2,false], "齿轮实验车":[4,4,false],
	"云梯消防车":[6,6,false], "矿山运载车":[4,4,false], "青蛙迷你车":[4,2,false],
	"雪豹推土机":[2,2,true], "星际探测车":[2,2,true]
}

func _test_drive(key:String,kit:Array) -> void:
	var stats := Lab.analyze(kit)
	var expected:Array = DRIVES[key]
	_check(stats.code=="ok" and stats.power>0,key+" powers up")
	_check(stats.drives==expected[0] and stats.connected==expected[1] and stats.track==expected[2],key+" drive type")
	_check(stats.paths.size()==stats.connected,key+" active paths")
	var sides := {}
	for path in stats.paths:
		_check(kit[path[0]].kind=="battery" and path.any(func(i):return kit[i].kind=="motor"),key+" battery to motor")
		sides[signf(Assembly.grid(kit[path.back()]).get_center().x)] = true
	_check(sides.has(-1.0) and sides.has(1.0),key+" drives both sides")
	_check(Lab.analyze(Assembly.turn(kit)).connected==stats.connected,key+" turns as one")
	var host := Host.new()
	host.data.parts = kit
	root.add_child(host)
	var lab := Lab.new()
	host.add_child(lab)
	lab.size = Vector2(1440,812)
	lab.setup(host)
	lab.set_physics_process(false)
	lab.start.pressed.emit()
	_advance(lab)
	_check(lab.ended and lab.pos.y>=Track.END,key+" clears the default hill")
	if key=="矿山运载车":
		var empty_time := lab.elapsed
		lab._load_change(5)
		lab.start.pressed.emit()
		_advance(lab)
		_check(lab.pos.y>=Track.END and lab.elapsed>empty_time,key+" carries extra freight more slowly")
	host.free()

func _run() -> void:
	var kits := Bricks.presets()
	_check(kits.keys().slice(0,4)==["极地探险车","闪电越野车","双塔城门","齿轮实验车"],"Original slots retained")
	_check(kits.size()==12 and kits.keys()==Catalog.MODEL_INFO.keys(),"Catalog and preview slots agree")
	var art:Texture2D=load(Catalog.MODEL_ART)
	var image := art.get_image()
	var copy := Bricks.presets()
	for i in kits.size():
		var key:String=kits.keys()[i]
		var frame := Catalog.preview(Catalog.MODEL_ART,i)
		var rect := Rect2i(frame.region)
		_check(Rect2i(Vector2i.ZERO,image.get_size()).encloses(rect),key+" inside atlas")
		var used := image.get_region(rect).get_used_rect()
		_check(used.has_area() and Rect2i(Vector2i.ONE,rect.size-Vector2i(2,2)).encloses(used),key+" visible with a gutter")
		var saved:Array = JSON.parse_string(JSON.stringify(kits[key]))
		kits[key][0].c = "112233"
		_check(copy[key][0].c==saved[0].c,key+" independent copies")
		if key in Catalog.DECOR:
			_check(Lab.analyze(saved).drives==0 and not DRIVES.has(key),key+" static kit")
		else:
			_test_drive(key,saved)
	print("Model kits: ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)

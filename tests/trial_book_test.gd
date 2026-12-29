extends "res://tests/support/ui_test.gd"
const Book=preload("res://core/physics/trial_book.gd")
const Report=preload("res://features/test_drive/trial_report.gd")
const Track=preload("res://features/test_drive/lab_track.gd")
const Result=Book.Outcome
var p

func _finish():
	for frame in 7500:
		if not p.running:break
		p._physics_process(1./60.)
	check(p.ended and not p.running,"Trial comes to rest")
	await process_frame
	await process_frame

func _dialog():
	await _tap("试车对比")
	await process_frame
	await process_frame
	var bounds:=root.get_visible_rect().grow(1)
	for item in game.dialog.find_children("*","Control",true,false):
		if item.is_visible_in_tree():check(bounds.encloses(item.get_global_rect()),"Trial report fits "+item.name)
	check(game.dialog.find_children("*","ProgressBar",true,false).size()==3,"Show three terms from the simulation")

func _run():
	root.size=Vector2i(1024,768)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	game.vault.store.mirror=true
	await _tap("工程实验")
	await _tap("试车场")
	p=game.page
	p.set_physics_process(false)
	await _tap("开始试车")
	await _finish()
	var first:Dictionary=p.trials.samples[0]
	check(not game.vault.profile().badges.has("cargo"),"An empty trip is not a cargo delivery")
	check(first.result==Result.FINISH and first.distance>=Track.END,"The initial car finishes")
	check(first.need>p.motion.demand and first.power>first.need and first.grip>first.need,"Retain peak climb effort through the descent")
	check(p.trials.comparison().kind=="first","No invented history")
	await _dialog()
	await _tap("只加 5 kg 再试")
	check(p.running and p.payload==5 and p.lane==0 and p.grade==12,"A controlled second experiment")
	await _finish()
	var diff:Dictionary=p.trials.comparison()
	check(game.vault.profile().badges.get("cargo",false),"Delivering 5 kg earns a challenge star")
	check(diff.kind=="single" and diff.key=="payload" and diff.seconds<0,"Load changes the time")
	check(p.trials.samples.back().power<first.power and p.trials.samples.back().grip==first.grip,"The load only affects the drive limit")
	await _dialog()
	await _tap("返回试车场")
	await _tap("泥地")
	await _tap("开始试车")
	await _finish()
	var mud:Dictionary=p.trials.samples.back()
	check(mud.result==Result.SLIP and mud.grip<mud.need and mud.power>mud.grip,"Mud failure explained by the right limit")
	check(not p.trials.comparison().has("seconds"),"Stopping earlier isn't a speed record")
	check(p.trials.samples.size()==2 and not p.records.has(p._record_key()),"Recent samples bounded and best times unchanged")
	var copies:Array=p.trials.samples.duplicate(true)
	var state:Dictionary=p.nav_state()
	p._reset()
	p.restore_nav(state)
	check(p.trials.samples==copies and p.ended,"Opening the same report never records a third drive")
	await _dialog()
	await _tap("只换成铺装路面再试")
	check(p.running and p.lane==0 and p.payload==5 and p.grade==12,"One-tap change keeps every other factor")
	await _finish()
	check(p.trials.comparison().key=="lane" and p.trials.samples.back().result==Result.FINISH,"Change to firmer ground succeeds")
	p._load_change(35)
	await _tap("开始试车")
	await _finish()
	var heavy:Dictionary=p.trials.samples.back()
	check(heavy.result==Result.STALL and heavy.power<heavy.need and heavy.grip>heavy.need,"The motor is the limiting factor")
	await _dialog()
	await _tap("只卸下货物再试")
	await _finish()
	check(p.payload==0 and p.trials.samples[-1].result==Result.FINISH,"Unload and repeat")
	p.slider.value=8
	p._load_change(5)
	p._play("auto")
	await _finish()
	check(p.trials.comparison().kind=="mixed" and not p.trials.comparison().has("seconds"),"Never attribute multiple changes to one cause")
	await _dialog()
	await _tap("只把坡调平再试")
	check(p.running and p.grade==0 and p.payload==5,"Slider is applied before starting")
	p._steer(-1)
	p._physics_process(1./60.)
	p._steer(0)
	var mid:Dictionary=p.nav_state()
	p._reset()
	p.restore_nav(mid)
	check(p.motion.steered and p.motion.peak_demand==mid.peak_demand,"A resumed trial retains the turning warning and peak")
	p._play("auto")
	await _finish()
	check(p.trials.comparison().kind=="steered" and p.trials.experiment().is_empty(),"Don't rank turns as a speed experiment")
	copies=p.trials.samples.duplicate(true)
	game.data.program={"start":[["move",2],["turn",90]]}
	p._play("code")
	await _finish()
	check(not p.compare_button.is_visible_in_tree() and p.trials.samples==copies,"A program is not a free drive")
	await _tap("首页")
	await _profile(1)
	game.go("lab")
	check(game.page.trials.samples.is_empty(),"Separate family experiments")
	game.queue_free()
	for i in 3:await process_frame
	print("Test drive comparisons: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

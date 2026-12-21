extends SceneTree
## Tap through the actual pickers. Run via tools/test.sh with isolated saves.
const Catalog=preload("res://shared/ui/catalog.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Track=preload("res://features/test_drive/lab_track.gd")
const Lab=preload("res://features/test_drive/lab.gd")
const Audio=preload("res://shared/audio/vehicle_audio.gd")
var host
var checks:=0
var errors:=0

func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(msg)

func tap(label:String):
	for i in 3:await process_frame
	var scope:Control=host.page
	if is_instance_valid(host.dialog):scope=host.dialog
	elif is_instance_valid(host.page.get("_modal")):scope=host.page._modal
	var button:Button
	for b in scope.find_children("*","Button",true,false):
		if not b.is_visible_in_tree():continue
		check(root.get_visible_rect().encloses(b.get_global_rect()),"Outside viewport: "+b.text)
		if (b.text==label or b.tooltip_text==label) and button==null:button=b
	check(button!=null,"Missing button: "+label)
	if button==null:
		quit(1)
		return
	var pos:=button.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=pos
		e.global_position=pos
		root.push_input(e,true)
		await process_frame

func trials():
	var workshop:Array=host.data.parts.duplicate(true)
	var lab:Lab=host.page
	lab.set_physics_process(false)
	var times:={}
	for i in Track.SCENES.size():
		await tap(lab.scene_button.text)
		await tap(Track.SCENES[i])
		check(lab.scene==i and lab.lane==Lab.DEFAULT_LANES[i] and lab.grade==Lab.DEFAULT_GRADES[i],"Recommended settings")
		check(lab.slider.value==lab.grade and lab.elapsed==0.0 and lab.pos==Vector2.ZERO,"Reset at origin")
		var key:=lab._record_key()
		if i==0:check(key=="0-12-0","Preserve existing classic best times")
		check(not times.has(key),"Independent timing for every scene")
		lab._play("auto")
		lab._physics_process(1.0/60)
		check(lab.sounds._ground.stream==Audio._bank[Lab.LANE_SOUNDS[lab.lane]],"Scene sound")
		for frame in 2400:
			if not lab.running:break
			lab._physics_process(1.0/60)
		check(lab.pos.y>=Track.END and lab.ended and lab.best[key]==lab.elapsed,"Starter clears "+Track.SCENES[i])
		times[key]=lab.elapsed
	check(times["s3-4-8-0"]>times["s1-0-0-0"],"Snow pass slower than coastal straight")
	await tap("木板")
	await tap("+")
	check(lab.lane==5 and lab.payload==5,"Independent surface and payload controls")
	await tap("换车")
	await tap("云梯消防车")
	lab=host.page
	lab.set_physics_process(false)
	check(lab.trial_car=="云梯消防车" and lab.stats.connected==6 and lab.parts!=host.data.parts,"Temporary six-wheel demo")
	check(host.data.parts==workshop and host.vault.profile().versions.size()==0,"Trial preserves build and versions")
	check(lab.scene==5 and lab.grade==12 and lab.lane==5 and lab.payload==5 and lab.best==times,"Scenario, load and records survive changing cars")
	await tap("查看传动路径")
	check(lab.inspector.visible and lab.gear_nodes.size()>=6,"Inspect the demo instead of the workshop car")
	await tap("换车")
	await tap("试我的作品")
	check(host.page.trial_car.is_empty() and host.page.parts==workshop,"Return to custom car")
	await tap("换车")
	await tap("青蛙迷你车")
	await tap("带回工坊")
	check(host.current=="build" and host.data.title=="青蛙迷你车","Adopt demo explicitly")
	check(host.vault.profile().versions[0].work.parts==workshop,"Original was checkpointed before adoption")
	host.templates()
	await tap("星际探测车")
	check(host.current=="build" and host.data.title=="星际探测车" and host.stats().track,"Pick a model in the workshop")
	var archive:Array=host.vault.unpack(host.vault.archive())
	check(archive[0].work.lab.scene==5,"JSON backup retains the course")
	for key in times:check(is_equal_approx(archive[0].work.lab.best[key],times[key]),"Saved time for "+key)

func worlds():
	host.go("map")
	var page=host.page
	var initial:Dictionary=page.board.duplicate(true)
	await tap("新建 / 切换地图")
	await tap("64 格")
	check(page.board==initial and page.undo_stack.is_empty(),"Choosing size does not replace a map")
	await tap("雪岭山口")
	check(page.board.n==64 and page.board.name=="雪岭山口","Open 64-cell preset")
	page._restore(true)
	check(page.board==initial,"Undo a theme change")
	await tap("我的建筑")
	await tap("内置建筑和装饰")
	await tap("海角灯塔")
	check(page.selected==21 and page.building_parts==Catalog.Bricks.presets()["海角灯塔"],"Built-in decor brush")
	var location:int=page.board.tiles.find(1)
	page._stamp(location)
	check(page.board.tiles[location]==Sim.BUILDING,"Stamp a built-in without changing the model")
	await tap("新建 / 切换地图")
	await tap("我的收藏")
	await tap("保存到这里")
	check(host.data.island_0.tiles[location]==Sim.BUILDING,"Bookmarks still save edited maps")
	await tap("新建 / 切换地图")
	await tap("雪岭爬坡")
	check(page.board.mode==4 and page.board.name=="雪岭爬坡","Switch into free driving")
	await tap("用这张图布阵")
	await tap("自由世界")
	page=host.page
	check(page.board.mode==4 and page.board.name=="雪岭爬坡","Course selected in the map editor reaches deployment")
	await tap("队伍作品  ·  当前作品")
	await tap("选择内置车辆")
	await tap("雪豹推土机")
	check(host.data.world_teams[0].title=="雪豹推土机" and host.data.world_teams[1].is_empty(),"Change only blue car")
	check(host.data.title=="星际探测车","Map and workshop cars are independent")
	await tap("开始推演")
	check(page.focus_i==0 and page.sim.units[0].speed>0,"Automatically follow a course vehicle")
	page._toggle_pause()
	var ice:=false
	for j in 90:
		page._single_step()
		if "冰面" in page.unit_label.text:
			ice=true
			break
	check(ice,"Follow camera shows ice telemetry")
	page._stop()
	page._load_slot(0)
	check(page.board.tiles[location]==Sim.BUILDING and page.board.sites.size()==1,"Restore the lighthouse from a bookmark")

func _run():
	root.size=Vector2i(1440,900)
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	for path in [Catalog.LAND_ART,Catalog.ROAD_ART]:
		for i in (13 if path==Catalog.LAND_ART else 6):
			var thumb:=Catalog.preview(path,i)
			check(thumb.atlas!=null and Rect2(Vector2.ZERO,thumb.atlas.get_size()).encloses(thumb.region),"Thumbnail within atlas")
	await tap("工程实验")
	await tap("试车场")
	await trials()
	await worlds()
	host.queue_free()
	await create_timer(.35).timeout
	print("Preset pickers: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

extends "res://tests/world_test.gd"
## Verify both the editor and the path actually taken by a vehicle and a walker.
var page:=World.new()

func _course():
	var course:=Sim.create_course()
	var test:=_fixture(32,4)
	test.map=course
	test.rules.events=[]
	var sim:=Sim.new()
	sim.start(test)
	check(sim.stalled==0 and sim.units.size()==2,"Both lanes are connected")
	check(Sim.passable(Sim.SHALLOW) and not Sim.passable(0),"Only shallow water is passable")
	check(Sim.y(0)<Sim.y(Sim.SHALLOW) and Sim.y(Sim.SHALLOW)<0.0 and Sim.y(6)>0.0,"Water, ford and bridge elevations")
	for u in sim.units:
		var seen:=[]
		for id in u.path:
			var tile:int=course.tiles[id]
			if tile not in seen:seen.append(tile)
		check(seen.slice(0,6)==[3,2,5,Sim.SHALLOW,4,1],"Course runs through every surface")
		for x in range(14,18):
			var id:int=x+32*(16 if u.kind==0 else 12)
			check(id in u.path,"Each lane crosses four cells of the ford")
			check(course.tiles[id-32]==Sim.SHALLOW and course.tiles[id+32]==Sim.SHALLOW,"The ford is wide enough for both tracks")
	var replay:=Sim.new()
	replay.start(JSON.parse_string(JSON.stringify(test)))
	var speeds:=[{},{}]
	for step in 900:
		var before:=[sim.units[0].pos,sim.units[1].pos]
		sim.step()
		replay.step()
		for i in 2:
			if not sim.units[i].load and int(before[i].x) in [5,15]:
				var k:=3 if int(before[i].x)==5 else Sim.SHALLOW
				if not speeds[i].has(k):speeds[i][k]=sim.units[i].pos.distance_to(before[i])
		if sim.score[0] and sim.score[1]:break
	for i in 2:
		check(speeds[i].get(Sim.SHALLOW,0)>0 and speeds[i].get(Sim.SHALLOW,0)<speeds[i].get(3,0),"Both vehicle and walker slow down while wading")
		check(sim.score[i]>0 and sim.units[i].pos.is_equal_approx(replay.units[i].pos),"Round trip and JSON replay agree")
	check(sim.events==replay.events and sim.score==replay.score,"Course scores and events replay identically")
	var tower_test:=_fixture(32,0)
	tower_test.map.units=[[0,2,16*32+8],[0,1,16*32+9],[1,0,16*32+10]]
	sim.start(tower_test)
	sim.step()
	check(sim.units[0].get("hit_index",-1)==2 and sim.units[2].wait>0,"Bubble effects target the actual opponent")

func _click(label:String):
	for i in 3:await process_frame
	var scope:Node=page._modal if is_instance_valid(page._modal) else page.hud
	var found:=false
	for b in scope.find_children("*","Button",true,false):
		if not b.is_visible_in_tree():continue
		check(root.get_visible_rect().encloses(b.get_global_rect()),"Button off screen: "+b.text)
		if b.text==label:
			var target:Vector2=b.get_global_rect().get_center()
			for down in [true,false]:
				var event:=InputEventMouseButton.new()
				event.button_index=MOUSE_BUTTON_LEFT
				event.position=target
				event.pressed=down
				root.push_input(event,true)
				await process_frame
			found=true
			break
	check(found,"Button available: "+label)

func _run():
	_course()
	root.size=Vector2i(1440,900)
	var host:=TestHost.new()
	root.add_child(page)
	page.position.y=88
	page.size=Vector2(1440,812)
	page.setup(host,"map")
	var original:=page.board.duplicate(true)
	await _click("新建 / 切换地图")
	await _click("涉水试车场")
	check(page.board==Sim.create_course(),"Load the dedicated course from map workbench")
	page._restore(true)
	check(page.board==original,"Undo restores the previous map")
	page._restore(false)
	var target:=15*32+9
	await _click("浅滩")
	check(page.selected==World.SHALLOW_BRUSH,"Shallow water is a separate brush")
	for i in 2:await process_frame
	var pixel:Vector2=page.canvas.position+page.stage.cam.unproject_position(page.stage.cell(target))
	for down in [true,false]:
		var tap:=InputEventScreenTouch.new()
		tap.pressed=down
		tap.position=page.position+pixel
		root.push_input(tap,true)
		await process_frame
	check(page.board.tiles[target]==Sim.SHALLOW,"Touch paints a ford")
	page._restore(true)
	check(page.board.tiles[target]==2,"Undo restores the beach")
	page._restore(false)
	page._store_slot(1)
	var work:=host.data.duplicate(true)
	var storage:=Storage.new()
	storage.store={"version":1,"active":0,"profiles":[]}
	for name in Storage.NAMES:storage.store.profiles.append({"name":name,"work":work,"versions":[]})
	var loaded:=Storage.unpack(storage.archive())
	check(loaded.size()==4 and loaded[0].work.world.tiles[target]==Sim.SHALLOW and loaded[0].work.island_1.tiles[target]==Sim.SHALLOW,"Export/import preserves the active ford and bookmarked world")
	page._new_map(64,true)
	page._load_slot(1)
	check(page.board.tiles[target]==Sim.SHALLOW,"Bookmark reload preserves the ford")
	await _click("抬高")
	page.changed=false
	page._paint(target)
	check(page.board.tiles[target]==21,"Raising a ford creates dry ground")
	await _click("降低")
	page.changed=false
	page._paint(target)
	check(page.board.tiles[target]==1,"Lower tool id 16 is unchanged")
	await _click("浅滩")
	page._radius(1)
	page.changed=false
	page._paint(target)
	page._paint(target+3)
	check(page.board.tiles[target-33]==Sim.SHALLOW and page.board.tiles[target+36]==Sim.SHALLOW,"Wide brush supports drag strokes")
	page.queue_free()
	await process_frame
	print("Shallow course: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)

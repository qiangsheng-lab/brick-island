extends "res://tests/support/ui_test.gd"
## In headless mode, reset the viewport after each change to simulate the
## server consuming UPDATE_ONCE. Non-headless checks also cover identical
## assignments across consecutive frames.
var p

func _expect(mode:int,label:String):
	check(p.view.render_target_update_mode==mode,label)
	if mode==SubViewport.UPDATE_ONCE:p.view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _once(label:String):
	_expect(SubViewport.UPDATE_ONCE,label)

func _terrain():
	var stage:=preload("res://shared/rendering/world/world_stage.gd").new()
	root.add_child(stage)
	stage.init(game)
	stage.n=32
	# Two elevations, water, a bridge, a ford and ice separate soil runs.
	stage.board={"tiles":[1,2,3,21,22,0,6,stage.Sim.SHALLOW,stage.Sim.ICE,4,5,1,1,1,2,3,1]}
	stage._soil_row(0,0)
	var strips:Array=stage._batches[0][0]
	check(strips.size()==3,"Split soil only on cliffs, banks and chunk edges")
	for i in strips.size():
		var t:Transform3D=strips[i]
		var size:=t.basis.get_scale()
		check(is_equal_approx(t.origin.y-size.y*.5,-1),"Fixed base")
		check(is_equal_approx(t.origin.y+size.y*.5,[0.0,.72,0.0][i]-.2),"Height under cap")
		check(is_equal_approx(size.x,[3,2,7][i]-.003) and t.origin.x==[1.,3.5,12.][i],"No hidden strip across water or beyond this chunk")
	stage.free()

func _deployment():
	game.go("armor")
	p=game.page
	p.set_process(false)
	await process_frame
	_once("Deployment requests its first frame")
	p._zoom(1.15)
	_once("Zoom")
	p._move_drag(Vector2(400,400),Vector2(480,350))
	_once("Pan")
	p._viewport_changed()
	_once("Resize")
	p.stage.select(27)
	_once("Select")
	p.stage.select(27)
	_expect(SubViewport.UPDATE_DISABLED,"Stable selection")
	p.stage.select(-1)
	_once("Clear selection")
	p._begin(false)
	p._toggle_pause()
	await process_frame
	_once("Round start")
	p._process(.1)
	_expect(SubViewport.UPDATE_DISABLED,"Pause without animation")
	var tick:int=p.sim.ticks
	p._single_step()
	_once("Single step")
	check(p.sim.ticks==tick+1 and not p.playing,"Step remains paused")
	p._focus(0)
	_once("Follow a paused unit")
	p._toggle_pause()
	for i in 4:
		p._process(.002)
		_once("Every interpolated pose needs a frame")
	p._stop()
	_once("Restore deployment")
	p._pick(0,2)
	_expect(SubViewport.UPDATE_ALWAYS,"Snow in preparation")
	p._begin(false)
	p._toggle_pause()
	_once("Freeze snow")
	p._process(.1)
	_expect(SubViewport.UPDATE_DISABLED,"Frozen snow stays still")
	p._toggle_pause()
	_expect(SubViewport.UPDATE_ALWAYS,"Restart snow")
	p._stop()
	p._pick(0,0)
	_once("Clear sky after snow")
	game.home()

func _editor():
	game.go("map")
	p=game.page
	await process_frame
	_once("Editor")
	var i:int=p.board.tiles.find(1)
	check(i>=0,"Grass to paint")
	p.selected=2
	p._start_stroke()
	p._paint(i)
	p._finish_stroke()
	_once("Brush stroke")
	check(p.board.tiles[i]==2,"New cap")
	p._restore(true)
	_once("Undo")
	check(p.board.tiles[i]==1,"Restored cap")
	p._restore(false)
	_once("Redo")
	p._set_weather(3)
	_expect(SubViewport.UPDATE_ALWAYS,"Moving rain")
	p._set_weather(1)
	_once("Sunset after rain")
	game.home()

func _campaign():
	game.go("campaign")
	p=game.page
	await process_frame
	_expect(SubViewport.UPDATE_DISABLED,"Gallery covers the 3D view")
	p._pick(1)
	await process_frame
	_once("Enter an episode")
	p.stage.clear(p.stage.guidance)
	p.stage.piece(Vector3.ONE,Vector3.ONE,"eeeeee")
	p.stage.finish(p.stage.guidance)
	_once("Plan overlay")
	p._gallery()
	await process_frame
	_expect(SubViewport.UPDATE_DISABLED,"Return to gallery")
	p._pick(1)
	await process_frame
	_once("Show a hidden viewport again")
	game.home()

func _strategy():
	game.go("armor")
	await _tap("即时战略")
	p=game.page
	p.set_process(false)
	p._begin(false)
	if p.playing:p._toggle_pause()
	await process_frame
	_once("Strategy board")
	p.stage.select(42,0,true)
	_once("Blocked build site while paused")
	p.stage.select(42,0,false)
	_once("Valid build preview at same cell")
	p._recenter()
	_once("Strategy camera")
	game.home()

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await process_frame
	_terrain()
	await _deployment()
	await _campaign()
	await _strategy()
	await _editor()
	game.free()
	await process_frame
	print("Battle rendering: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

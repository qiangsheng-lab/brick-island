extends "res://tests/support/ui_test.gd"
## Synthetic Android notifications, real engine frames, audio and button input.
func _pause():
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var cover=game._guard
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(paused and is_instance_valid(cover) and game._guard==cover,"One guard for both Android events")
	check(not game.page.can_process(),"The entire game page is paused")
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 5:await process_frame
	check(paused and is_instance_valid(game._guard),"Foreground and Back cannot start a round")

func _resume():
	var buttons:Array=game._guard.find_children("*","Button",true,false)
	check(buttons.size()==1 and buttons[0].text=="继续游戏","One deliberate way to resume")
	await _click(buttons[0].get_global_rect().get_center())
	check(not paused and not is_instance_valid(game._guard) and game.page.can_process(),"Tap restores simulation")

func _driving():
	game.go("lab")
	var p=game.page
	await _tap("开始试车")
	for i in 4:await physics_frame
	p._steer(-1)
	p.fingers[3]=Vector2(70,50)
	p.drag=true
	check(p.sounds._motor.playing and p.running,"Drive started")
	var t:float=p.elapsed
	await _pause()
	check(p.elapsed==t and p.steering==0 and not p.drag and p.fingers.is_empty(),"Timer and held steering released")
	check(not p.sounds._motor.playing and not p.sounds._ground.playing,"No running engine in background")
	check(game.saver.is_stopped(),"Pending autosave flushed")
	await _resume()
	for i in 4:await physics_frame
	check(p.elapsed>t and p.heading==0 and p.sounds._motor.playing,"Resume straight ahead with sound")
	await _tap("暂停试车")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not paused and not p.running,"Already stopped car stays stopped")
	game.home()

func _battles():
	game.go("armor")
	await _tap("开始对抗")
	var p=game.page
	var ticks:int=p.sim.ticks
	await _pause()
	check(p.sim.ticks==ticks and p.playing,"The clock, not the player's setting, is held")
	await _resume()
	await _tap("暂停")
	ticks=p.sim.ticks
	await _pause()
	await _resume()
	check(p.sim.ticks==ticks and not p.playing,"Keep manual pause")
	game._back()
	var modal=p._modal
	await _pause()
	await _resume()
	check(is_instance_valid(modal) and p._modal==modal,"Restore an existing prompt")
	game._back()
	game.home()
	game.go("campaign")
	await _tap("回合布阵")
	await _tap("快速局")
	await _tap("开始指挥")
	p=game.page
	p.map.pointer.state=p.map.pointer.State.TOUCH
	p.map.navigator.watching=true
	await _pause()
	check(not p.map.navigator.watching and p.map.pointer.state==p.map.pointer.State.IDLE,"Clear field and inset touches")
	await _resume()
	await _tap("确认回合")
	var elapsed:float=p.elapsed
	await _pause()
	check(p.elapsed==elapsed and p.sim.history.size()==1,"Turn playback does not skip or duplicate")
	await _resume()
	check(p.sim.history.size()==1,"The original order remains committed once")
	game.home()

func _editing():
	game.go("build")
	for i in 3:await process_frame
	var p=game.page
	await _click(p.parts_grid.get_child(1).get_global_rect().get_center())
	check(p.payload.size()==1,"Pick a real part before suspending")
	var count:int=p.parts.size()
	p.gesture="drop"
	p.touch_points[1]=Vector2(300,400)
	p._preview(Vector2(780,350))
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not paused and not p.bench.temp and p.touch_points.is_empty(),"An editor needs no resume gate")
	check(p.payload.size()==1 and p.parts.size()==count and p.gesture=="","Keep picked brick, cancel drop")
	game.go("map")
	p=game.page
	p.painting=true
	p._start_stroke()
	p._touches[1]=Vector2.ONE
	p._multi=true
	p.selected=2
	for i in p.board.tiles.size():
		if p.board.tiles[i]==1:
			p._paint(i)
			break
	check(p.changed,"Start a real brush stroke")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not p.painting and not p.changed and not p._multi and p._touches.is_empty(),"Settle unfinished map edits")
	var disk:=Vault.new()
	disk.open()
	check(PackedInt32Array(disk.profile().work.world.tiles)==PackedInt32Array(p.board.tiles),"Half a stroke survives suspension")
	game.home()

func _run():
	root.size=Vector2i(1280,800)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=true
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not paused,"Home never needs an extra tap")
	await _driving()
	await _editing()
	await _battles()
	game.go("lab")
	await _tap("开始试车")
	await _pause()
	game.queue_free()
	for i in 4:await process_frame
	check(not paused,"A closing game never leaves the host tree paused")
	print("Interruption safety: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

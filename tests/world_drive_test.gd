extends "res://tests/world_test.gd"
## Test the rendered vehicle geometry, not just the route or the chassis yaw.
## Reuse the in-memory world host. No device profile or saved replay is touched.
var page:=World.new()
var can_read_shoes:=false

func _part(team:int,index:int)->Node3D:
	return page.stage.pawns[team].model.get_child(index)

func _rotor(team:int,index:int,number:int)->Vector3:
	return _part(team,index).get_node("Rotor%d"%number).basis.y

func _shoe(side:int)->Transform3D:
	return _part(0,side).get_node("Shoes").multimesh.get_instance_transform(0)

func _pose()->Array:
	var pose:=[]
	for side in 2:
		for number in range(2,7):pose.append(_rotor(0,side,number))
		if can_read_shoes:pose.append(_shoe(side))
	for wheel in 4:pose.append(_rotor(1,wheel,0))
	return pose

func _same(a:Array,b:Array)->bool:
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):return false
	return true

func _straight():
	var mult:MultiMesh=_part(0,0).get_node("Shoes").multimesh
	check(mult.instance_count==Bricks.LINKS,"The transport must have a complete belt")
	# The Godot dummy backend may expose only identity transforms. Also run
	# this script with an OpenGL display to verify the real multimesh data.
	can_read_shoes=not _shoe(0).is_equal_approx(Transform3D.IDENTITY)
	check(can_read_shoes or DisplayServer.get_name()=="headless","Renderer must expose the belt transforms")
	var start:=_pose()
	var first:=_shoe(0)
	# Shoe 26 is in the middle of the bottom straight, away from both arcs.
	var contact:=_part(0,0).to_global(mult.get_instance_transform(26).origin)
	var old_position:Vector3=page.stage.pawns[0].root.position
	var red_start:Vector3=page.stage.pawns[1].root.position
	page._single_step()
	check(page.sim.ticks==1 and not page.playing,"Single step freezes the next tick")
	var moved:Vector3=page.stage.pawns[0].root.position-old_position
	check(moved.z>0 and is_zero_approx(moved.x),"Test route begins straight ahead")
	var end:=_pose()
	if can_read_shoes:
		var current_contact:=_part(0,0).to_global(mult.get_instance_transform(26).origin)
		check(contact.distance_to(current_contact)<.0001,"A ground-facing shoe stays planted as the chassis advances")
		var top_distance:=(_shoe(0).origin.z-first.origin.z)*_part(0,0).global_basis.z.length()
		check(absf(top_distance-moved.z)<.0001,"Top run advances by the scaled rolling distance")
	for side in 2:
		for number in range(2,7):
			var current:=_rotor(0,side,number)
			check(current.z>0,"Track %d roller %d turns forward on a step"%[side,number])
		check(_rotor(0,side,2).is_equal_approx(_rotor(0,0,2)),"Both belts run together on a straight road")
		if can_read_shoes:check(not first.is_equal_approx(_shoe(side)),"Belt links advance on both sides")
	for wheel in 4:
		check(_rotor(1,wheel,0).z>0,"Red team's independent wheel %d rolls forward"%wheel)
	var red_distance:float=page.stage.pawns[1].root.position.distance_to(red_start)
	var red_angle:=Vector3.UP.signed_angle_to(_rotor(1,0,0),Vector3.RIGHT)
	var wheel_radius:float=Bricks.catalog().wheel.h*Assembly.UNIT*.5*_part(1,0).global_basis.z.length()
	check(absf(wheel_radius*red_angle-red_distance)<.0001,"Wheel travel matches the scaled tyre radius")
	page.stage.between(page.sim,0.0)
	check(_same(start,_pose()),"Interpolation at zero restores the previous local pose")
	page.stage.between(page.sim,.5)
	var middle:=_pose()
	check(not _same(start,middle) and not _same(middle,end),"Interpolation moves rollers between ticks")
	var mid_angle:=Vector3.UP.signed_angle_to(_rotor(0,0,2),Vector3.RIGHT)
	page.stage.between(page.sim,.5)
	check(_same(middle,_pose()),"Sampling twice at the same time cannot double the wheel travel")
	page.stage.between(page.sim,1.0)
	check(_same(end,_pose()),"Interpolation reaches the same pose as single stepping")
	var angle:=Vector3.UP.signed_angle_to(_rotor(0,0,2),Vector3.RIGHT)
	check(mid_angle>0 and is_equal_approx(2.0*mid_angle,angle),"Half the straight travel gives half a turn increment")
	page._process(.4)
	check(page.sim.ticks==1 and _same(end,_pose()),"Pause freezes the belts and the wheels")
	return [start,end]

func _delivery():
	var u:Dictionary=page.sim.units[0]
	for j in 300:
		if u.wait>0:break
		page._single_step()
	check(u.wait>0 and u.load,"The blue vehicle stops to load at the central depot")
	var parked:=_rotor(0,0,2)
	var shoe:=_shoe(0)
	for j in int(u.wait):
		page._single_step()
		check(parked.is_equal_approx(_rotor(0,0,2)) and shoe.is_equal_approx(_shoe(0)),"Loading does not spin the blue track")
	var old_yaw:float=u.yaw
	page._single_step()
	check(not is_equal_approx(u.yaw,old_yaw),"Route turns from the depot toward home")
	check(not _rotor(0,0,2).is_equal_approx(_rotor(0,1,2)),"Inside and outside belts travel different distances on a turn")
	for j in 300:
		if u.wait>0:break
		page._single_step()
	check(u.wait>0 and not u.load and u.delivered==1,"Vehicle stops again to unload")
	parked=_rotor(0,1,4)
	page._single_step()
	check(parked.is_equal_approx(_rotor(0,1,4)),"Unloading freezes the return trip's track phase")

func _replay_speed():
	# Play the same .36 seconds as eight slow frames or one fast frame.
	page._begin(true)
	page.speed=.5
	for i in 8:page._process(.09)
	var slow:=_pose()
	var where:Vector3=page.stage.pawns[0].root.position
	check(page.sim.ticks==3 and where.z>8.0,"Slow playback moves forward, interpolating the last tick")
	page._begin(true)
	page.speed=4.0
	page._process(.09)
	check(page.sim.ticks==3 and where.is_equal_approx(page.stage.pawns[0].root.position),"Fast playback reaches the same position")
	check(_same(slow,_pose()),"Replay wheel phase is independent of frame rate and fast-forward")
	page._toggle_pause()
	page._process(.2)
	check(_same(slow,_pose()),"Pausing between ticks freezes the interpolated wheels")

func _closeup():
	page._begin(true)
	var camera:Transform3D=page.stage.cam.transform
	var old_zoom:float=page.stage.zoom
	var initial:=_pose()
	var b:=page.closeup_button
	check(b.is_visible_in_tree() and b.text=="轮履特写","A transport gets a close-up control")
	b.pressed.emit()
	check(page.focus_i==0 and page.stage.zoom>old_zoom and b.text=="退出特写","Close-up targets first vehicle")
	check(page.sim.ticks==0 and _same(initial,_pose()),"Camera changes do not run the simulation")
	b.pressed.emit()
	check(page.focus_i==-1 and page.stage.cam.transform.is_equal_approx(camera) and page.stage.zoom==old_zoom,"Return to previous map camera")
	page._focus(1)
	b.pressed.emit()
	check(page.focus_i==1,"Close-up respects the selected team's vehicle")
	page._single_step()
	var at:Vector3=page.stage.pawns[1].root.position
	page._toggle_pause()
	page._process(.01)
	check(page.stage.pawns[1].root.position.z>at.z,"Resuming a single step never rolls the chassis backward")
	check(page.stage.focus.is_equal_approx(page.stage.pawns[1].root.position),"The camera tracks the rendered pose")
	b.pressed.emit()
	check(page.focus_i==1 and page.stage.focus.is_equal_approx(page.stage.pawns[1].root.position),"Restore tracking at the new position")
	b.pressed.emit()
	page._begin(true)
	check(page.focus_i<0 and page.stage.zoom==old_zoom and page.closeup_button.text=="轮履特写","Replay discards prior close-up state")
	page._stop()
	page.board.units=[[0,1,8*32+16]]
	page._begin(false)
	check(page._vehicle_index()<0,"Foot-only teams do not offer a wheel close-up")
	for button in page.hud.find_children("*","Button",true,false):
		if button.text=="轮履特写":check(false,"No vehicle camera without a vehicle")

func _run():
	var host:=TestHost.new()
	host.data.world=Sim.create_map(32,true)
	host.data.world.units=[[0,0,8*32+16],[1,0,6*32+16]]
	var red:Array=Bricks.presets()["闪电越野车"]
	red[0].c="ff3333"
	host.data.world_teams=[{},{"parts":red,"program":{},"actor":{},"title":"四轮测试车"}]
	root.add_child(page)
	page.size=Vector2(1440,812)
	page.setup(host,"battle")
	page.set_process(false)
	page._begin(false)
	var poses:Array=_straight()
	_delivery()
	host.data.world_replay=JSON.parse_string(JSON.stringify(host.data.world_replay))
	host.data.parts=[]
	host.data.world_teams=[{},{}]
	page._begin(true)
	check(_same(poses[0],_pose()),"Replay starts with both original models and reset wheel angles")
	page._single_step()
	check(_same(poses[1],_pose()),"Replay produces the original rolling pose independent of changed designs")
	_replay_speed()
	_closeup()
	page.queue_free()
	await process_frame
	print("World drive: %d checks, %d failures, belt transform readback %s"%[checks,failures,can_read_shoes])
	quit(0 if failures==0 else 1)

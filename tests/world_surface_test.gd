extends "res://tests/world_test.gd"
## Exercise actual wheel paths and footfalls, with a second pass through the
## saved replay at a different display rate. No user profile is read.
const Surface=preload("res://shared/rendering/world/world_surface.gd")
var page:=World.new()
var fx:Surface

func _counts()->Array:
	return fx._batches.map(func(m):return m.visible_instance_count)

func _signature()->Array:
	var samples:=[]
	for group in fx._items:
		for f in group:
			samples.append([f.born,f.center,f.velocity,f.dimensions,f.tint])
	return samples

func _to_x(index:int,x:float):
	for j in 190:
		if page.sim.units[index].pos.x>=x:return
		page._single_step()
	check(false,"Could not reach course position "+str(x))

func _drive():
	page._begin(false)
	page._toggle_closeup()
	check(_counts()==[0,0,0,0,0],"Standing at spawn leaves no tracks")
	var lanes:Array=page.stage.pawns[0].drive.lanes
	check(lanes.size()==2 and lanes[0].track and lanes[1].track,"Two independent ground contact strips")
	_to_x(0,9.8)
	var sand:Array=fx._items[fx.MARK].filter(func(f):return f.center.z>14 and f.center.x>7 and f.dimensions.z>.1)
	check(sand.size()>6 and _counts()[fx.PUFF]>0,"Dry sand produces tread bars and dust")
	for lane in lanes:
		var bank:=sand.filter(func(f):return is_equal_approx(f.center.z,16-lane.x))
		check(bank.size()>=3,"Track offset follows the actual assembly")
		if bank.size()>=3:
			check(is_equal_approx(bank[2].center.x-bank[1].center.x,fx.GROUSER),"Tread pitch is distance based")
			check(is_equal_approx(bank[1].dimensions.x,lane.width),"Print width matches its belt")
	check(fx._items[fx.DROP].is_empty(),"Dry road and sand have no water")
	_to_x(0,13.0)
	check(fx._items[fx.CHIP].any(func(f):return f.center.x>10.5 and f.tint.r<.8),"Mud flicks up dark clods")
	_to_x(0,15.6)
	var t:int=page.sim.ticks
	var saved:=_signature()
	var counts:=_counts()
	check(counts[fx.DROP]>0 and counts[fx.RIPPLE]>0,"Moving through the ford makes spray and wakes")
	check(not fx._items[fx.MARK].any(func(f):return f.center.x>13.5 and f.center.x<17.5),"No tracks float in the water")
	var actor:Dictionary=page.stage.pawns[0]
	var velocity:float=actor.from.distance_to(actor.target)/Sim.STEP
	check("浅滩" in page.unit_label.text and ("%.1f 格/秒"%velocity) in page.unit_label.text and velocity<page.sim.units[0].speed,"HUD displays actual wading speed")
	if DisplayServer.get_name()!="headless":
		var drop:Transform3D=fx._batches[fx.DROP].get_instance_transform(0)
		check(drop.origin.y>fx.WATER_Y and drop.origin.y<1.6,"Airborne spray is above the water")
		fx.draw_at(t*Sim.STEP)
		check(fx._batches[fx.DROP].get_instance_transform(0).is_equal_approx(drop),"Sampling again does not advance gravity")
	fx.step(page.sim,page.stage.pawns)
	page._process(.2)
	check(_signature()==saved and counts==_counts(),"Paused effects freeze and repeated ticks are idempotent")
	page._begin(true)
	page.speed=4.0
	for j in t/4:page._process(.1)
	for j in t%4:page._process(.025)
	check(page.sim.ticks==t and _signature()==saved,"Fast replay regenerates the same effects")
	_to_x(0,21)
	check(fx._items[fx.MARK].any(func(f):return f.center.x>18 and f.tint.b>f.tint.r),"Snow leaves blue impressions")
	_to_x(0,25)
	check(fx._items[fx.CHIP].any(func(f):return f.center.x>22 and f.tint.g>f.tint.r),"Grass throws green blades")
	_to_x(1,15.6)
	check(fx._items[fx.DROP].any(func(f):return f.center.z<13),"Walkers also splash in the ford")
	var feet:Array=fx._items[fx.MARK].filter(func(f):return f.center.z<13 and f.dimensions.z>.12)
	check(feet.size()>1 and (feet[0].center.z-12)*(feet[1].center.z-12)<0,"Footprints alternate on the walking lane")
	fx.draw_at(page.sim.ticks*Sim.STEP+10.0)
	check(_counts()==[0,0,0,0,0],"Old effects expire")
	page._stop()
	check(fx._items.all(func(group):return group.is_empty()),"Deployment removes particles and tracks")

func _tyres(host):
	host.data.parts=Bricks.presets()["闪电越野车"]
	page.board.units=[[0,0,16*32+5]]
	page._begin(false)
	_to_x(0,9.8)
	var lanes:Array=page.stage.pawns[0].drive.lanes
	check(lanes.size()==2 and not lanes[0].track and not lanes[1].track,"Front and rear tyres share two wheel paths")
	var marks:Array=fx._items[fx.MARK]
	check(marks.size()>=4 and is_equal_approx(marks[-1].center.x,marks[-2].center.x) and not is_equal_approx(marks[-1].center.z,marks[-2].center.z),"Paired tyre grooves")
	page.sim.units[0].wait=10
	var saved:=_signature()
	for i in 10:page._single_step()
	check(_signature()==saved and _counts()[fx.PUFF]==0,"Waiting vehicles stop throwing dust")
	page._stop()

func _pickup():
	page.board=Sim.create_map(32,true)
	page.board.units=[[0,3,16*32+11]]
	page._begin(false)
	var pad:Node3D=page.stage._depot
	check(is_equal_approx(pad.scale.y,1.0),"The pickup point is visible from a distance")
	_to_x(0,14.2)
	check(pad.scale.y>.2 and pad.scale.y<1.0,"The depot retracts as a visitor approaches")
	_to_x(0,16.0)
	var u:Dictionary=page.sim.units[0]
	check(u.load and is_equal_approx(pad.scale.y,.2) and page.stage._crystals.position.y < -2,"No crystals cover the loading robot")
	var parked:=pad.transform
	page._process(.4)
	check(pad.transform.is_equal_approx(parked),"Pause freezes the loading platform")
	for i in 24:page._single_step()
	check(is_equal_approx(pad.scale.y,1.0) and u.load and u.pos.x<13.45,"The depot rises after the robot leaves with the cargo")
	page._stop()

func _weather_and_limits():
	var sim:=Sim.new()
	var data:=_fixture(32,4)
	sim.start(data)
	var p:=Vector3(4,0,10)
	var index:=32*10+4
	for pair in [[0,0],[0,9],[0,41],[0,6],[3,3],[3,2],[4,1],[0,Sim.SHALLOW]]:
		fx.reset()
		sim.weather=pair[0]
		sim.board.tiles[index]=pair[1]
		fx._contact(sim,p,0,0,1,1,1,{},false)
		match pair[1]:
			0,9,41:check(_signature().is_empty(),"Deep water, rocks and cliffs are never stamped")
			6:check(fx._items[fx.MARK].size()==2 and fx._items[fx.PUFF].is_empty() and fx._items[fx.DROP].is_empty(),"A dry bridge has no spray or dust")
			3:check(fx._items[fx.MARK].is_empty() and not fx._items[fx.DROP].is_empty(),"Rain adds spray to roads")
			2:check(not fx._items[fx.DROP].is_empty() and fx._items[fx.MARK][0].tint.r<.5,"Wet sand darkens into mud")
			1:check(fx._items[fx.MARK][0].tint.b>.8 and not fx._items[fx.PUFF].is_empty(),"Snowfall covers other ground")
			Sim.SHALLOW:check(fx._items[fx.MARK].is_empty() and not fx._items[fx.RIPPLE].is_empty(),"A ford produces only water effects")
	for k in fx.CAP.size():
		for j in fx.CAP[k]+5:fx._add(k,0,1,p,Vector3.ONE,Color.WHITE)
	fx.draw_at(.1)
	check(_counts()==fx.CAP,"A crowded scene stays inside the rendering budgets")
	for k in fx.CAP.size():check(fx._items[k].size()==fx.CAP[k],"Reused slots in effect pool %d"%k)

func _run():
	var host:=TestHost.new()
	host.data.world=Sim.create_course()
	root.add_child(page)
	page.size=Vector2(1440,812)
	page.setup(host,"battle")
	page.set_process(false)
	fx=page.stage.surface
	_drive()
	_tyres(host)
	_pickup()
	_weather_and_limits()
	page.queue_free()
	await process_frame
	print("World surfaces: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

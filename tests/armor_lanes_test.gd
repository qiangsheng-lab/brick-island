extends "res://tests/support/ui_test.gd"
const Lanes=preload("res://core/strategy/armor_lanes.gd")
const Battle=Lanes.Battle

func _readings():
	for n in Battle.FIELD_SIZES:
		for field in 3:
			var s:=Battle.new()
			s.start(Battle.scenario(field,field,field,(field+1)%3,n))
			for i in 3:
				var road:=Lanes.slowest(s,i)
				if road.tile<0:check(road.scale==1.,"Clear approach")
				else:check(road.scale==Battle.terrain_scale(road.tile) and road.scale<1.,"Terrain penalty comes from the driving rule")
				if n==64 and field==0 and i==0:check(road.tile==Battle.SHALLOW and road.scale==.55,"Northern ford")
			var before:=s.snap.duplicate(true)
			var control:=Battle.new()
			control.start(before.duplicate(true))
			for tick in 228:
				if s.finished():break
				if tick==1 or tick==128:
					s.issue(field)
					control.issue(field)
				s.step()
				control.step()
				var frame:=Lanes.read(s)
				for row in frame.rows:
					var i:int=row.index
					for side in 2:check(row.active[side]+row.repair[side]==2+field,"No tank counted twice")
					check(s.pressure[i]==row.near[0]-row.near[1],"Live counts match capture rule")
					if row.trend.is_empty():continue
					# Hold the count fixed, as in the explanation, and check
					# the exact first tick at which ownership would change.
					var amount:int=row.control
					var owner:int=row.owner
					for j in row.trend.ticks:
						amount=clampi(amount+row.delta,-100,100)
						if amount==100:owner=0
						elif amount==-100:owner=1
						elif (owner==0 and amount<=0) or (owner==1 and amount>=0):owner=-1
						if j<row.trend.ticks-1:check(owner==row.owner,"No early handover")
					check(owner==row.trend.owner,"Conditional prediction agrees with every lane")
			check(s.snap==control.snap and s.score==control.score and s.events==control.events and s.units==control.units,
				"Reading advice never changes the match %d / %d"%[n,field])
	var threatened:={"active":[1,3],"near":[1,2],"owner":0,"delta":-5,"rival":false,"control":75}
	check(Lanes.priority(threatened)==Lanes.Choice.DEFEND and Lanes.trend(threatened)=={"ticks":15,"owner":-1},"A threatened beacon goes neutral first")
	threatened.active[0]=0
	check(Lanes.priority(threatened)==Lanes.Choice.WATCH,"Do not point to a column still repairing")
	check(Battle.capture_delta(-4)==-10 and Battle.capture_delta(4)==10,"Capped capture speed")

func _bounds(p):
	for i in 3:await process_frame
	var screen:=root.get_visible_rect().grow(1)
	var rects:=[]
	for b in p._modal.find_children("*","Button",true,false):
		var area:Rect2=b.get_global_rect()
		check(screen.encloses(area) and area.size.y>=48,"Touch target for "+b.text)
		for other in rects:check(not area.grow(-1).intersects(other),"Distinct controls")
		rects.append(area)
	for child in p._modal.find_children("*","Label",true,false):
		check(screen.encloses(child.get_global_rect()),"Readable "+child.text)

func _tablet():
	root.size=Vector2i(1280,720)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	for route in ["游戏乐园","钢铁洪流","远征","12 对 12","开始对抗"]:await _tap(route)
	var p=game.page
	p.set_process(false)
	var moves:Dictionary=p.sim.snap.duplicate(true)
	await _tap("三线态势")
	await _bounds(p)
	var frozen:int=p.sim.ticks
	p._process(.5)
	check(frozen==p.sim.ticks,"An open board freezes a running army")
	await _tap("看南线")
	check(not is_instance_valid(p._modal) and p.stage.focus.z==Battle.Fields.lanes(128)[2],"Camera moves to the actual expedition beacon")
	check(p.sim.snap==moves and p.playing,"Looking at a lane is free")
	await _tap("暂停")
	await _tap("三线态势")
	await _tap("北线突击")
	check(not p.playing and p.sim.snap.orders==[[frozen+1,0]],"One paid order queued on a paused tick")
	await _tap("三线态势")
	check(_find("中线突击").disabled,"No second order on the same tick")
	await _tap("返回战场")
	await _tap("单步")
	check(p.sim.active_lane[0]==0,"Next tick executes the chosen lane")
	await _tap("三线态势")
	check(_find("北线突击").disabled and _find("看北线")!=null,"Observation remains available on cooldown")
	game._back()
	check(not is_instance_valid(p._modal) and not p.playing,"Back preserves a manual pause")
	p._begin(true)
	await _tap("三线态势")
	var copy:Dictionary=p.sim.snap.duplicate(true)
	check(_find("南线突击").disabled,"No order button during a replay")
	p.send_lane(2)
	check(p.sim.snap==copy and is_instance_valid(p._modal),"Replay is read-only even if an old button fires")
	await _tap("看中线")
	check(p.sim.snap==copy and not is_instance_valid(p._modal),"Replays allow the same reading tools")
	game.queue_free()
	for i in 3:await process_frame

func _run():
	_readings()
	await _tablet()
	print("Lane reports and orders: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

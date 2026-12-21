extends SceneTree
const Props=preload("res://shared/rendering/world/world_props.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
var fx:=Props.new()
var checks:=0
var errors:=0

func _initialize():call_deferred("_run")

func check(ok:bool,text:String):
	checks+=1
	if not ok:
		push_error(text)
		errors+=1

func _fixture(mode:int)->Dictionary:
	var board:=Sim.create_map(32,true)
	var hub:int=board.marks[2]
	board.mode=mode
	board.units=[[0,3,hub-1]]
	if mode==2:board.units=[[0,2,int(board.marks[1])-3]]
	if mode==4:board.units=[[0,2,hub],[1,3,hub+3],[1,1,hub+2]]
	return {"map":board,"stats":{"speed":1,"grip":1},"rules":{"goal":10,"time":480,"wave":10,"pace":1,"route":0}}

func _shot(mode:int):
	var state:=Sim.new()
	state.start(_fixture(mode))
	fx.reset()
	fx.step(state,[])
	state.step()
	var before:=state.units.duplicate(true)
	fx.step(state,[])
	fx.step(state,[])
	check(state.units==before,"No mutation of actors or targets")
	check(fx._events.size()==1,"Only one event despite duplicate tick sampling")
	var e:Dictionary=fx._events[0]
	var target:Dictionary=state.units[state.units[0].hit_index]
	check(e.kind==("catch" if mode==2 else "slow"),"Tower effect matches game mode")
	check(e.end.distance_to(target.pos+Vector3.UP*(1.2 if mode==2 else 1.05))<.001,"Bubble flies to actual hit target")
	check(target.active==(mode!=2),"Cloud capture still triggers after hiding the pawn")
	fx.draw_at(.1)
	check(fx._bubbles.visible_instance_count>0,"Visible bubble trail before impact")
	var early:=fx._bubbles.get_instance_transform(0)
	fx.draw_at(.5)
	check(fx._blocks.visible_instance_count>0 and fx._bubbles.visible_instance_count>0,"Popping foam and glints on impact")
	fx.draw_at(.1)
	check(fx._bubbles.get_instance_transform(0).is_equal_approx(early),"Resampling gives the original in-flight position")
	if DisplayServer.get_name()!="headless":
		fx.draw_at(.15)
		check(not early.is_equal_approx(fx._bubbles.get_instance_transform(0)),"Flight advances with simulation time")
	for j in 5:
		state.step()
		fx.step(state,[])
	check(fx._events.size()==1,"Cooldown never emits extra shots")
	fx.draw_at(2)
	check(fx._bubbles.visible_instance_count==0 and fx._blocks.visible_instance_count==0,"Nothing remains after a burst")

func _cargo(mode:int)->Array:
	fx.reset()
	var state:=Sim.new()
	state.start(_fixture(mode))
	fx.step(state,[])
	check(fx._events.is_empty(),"Initial deployment has no flash")
	var snapshot:=[]
	for j in 80:
		state.step()
		fx.step(state,[])
		if not fx._events.is_empty() and is_equal_approx(fx._events.back().time,j*Sim.STEP):
			var e:Dictionary=fx._events.back()
			fx.draw_at(e.time+.38)
			check(fx._blocks.visible_instance_count==12 and fx._bubbles.visible_instance_count==0,"Cargo has one bounded spray")
			snapshot.append([e.kind,e.angle,e.end,fx._blocks.get_instance_transform(1),fx._blocks.get_instance_color(2)])
		if state.units[0].delivered==1:break
	if mode==1:check(snapshot.size()==1 and snapshot[0][0]=="claim","Standing on the capture point only flashes once")
	else:
		var suffix:="_wood" if mode==3 else ""
		check(snapshot.size()==2 and snapshot[0][0]=="take"+suffix and snapshot[1][0]=="deliver"+suffix,"Pickup and deposit have distinct effects")
	return snapshot

func _run():
	root.add_child(fx)
	_shot(2)
	_shot(4)
	var crystal:=_cargo(0)
	check(crystal==_cargo(0),"Replaying gives identical snapshots")
	var wood:=_cargo(3)
	if DisplayServer.get_name()!="headless":check(crystal[0][4]!=wood[0][4],"Timber and crystal chips have different colours")
	_cargo(1)
	fx.reset()
	for i in 400:fx._emit("deliver",Vector3.ZERO,Vector3.ONE,i,i%2)
	fx.draw_at(.2)
	check(fx._events.size()==fx.LIMIT and fx.get_child_count()==2,"Heavy activity never grows the pool")
	fx.reset()
	check(fx._events.is_empty() and fx._blocks.visible_instance_count==0 and fx._bubbles.visible_instance_count==0,"Replay clears every visible batch")
	fx.free()
	print("World props: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

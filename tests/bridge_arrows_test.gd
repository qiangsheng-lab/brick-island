extends SceneTree
## Contact arrows, support readings and picking on the deformed bridge.
const Board=preload("res://features/bridge/bridge_board.gd")
const Diagram=preload("res://features/bridge/bridge_diagram.gd")
const Session=preload("res://features/bridge/bridge_session.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
var checks:=0
var errors:=0

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		errors+=1
		push_error("Bridge arrows: "+description)

func _initialize():
	call_deferred("_run")

func _run():
	for index in Rules.levels().size():
		var run:=Session.new()
		run.setup(index)
		run.replace(Rules.solution(run.level))
		var board:=Board.new()
		root.add_child(board)
		board.size=Vector2(1005,588)
		board.setup(run)
		check(not board.show_forces,"Load overlay is opt-in")
		board.show_forces=true
		check(not board._forces_visible(),"No test loads while building")
		check(run.start(false),"Reference bridge can be tested")
		for frame in run.report.frames:
			run.frame=frame
			var total:float=frame.reactions.reduce(func(a,b):return a+b,0.0)
			var wheels:=board._loaded_axles()
			check(is_equal_approx(total,frame.dead_load+wheels.size()*run.tested*.5),"Visible wheels and bridge weight balance the reactions")
			check(wheels.all(func(x):return x>0 and x<run.level.n),"Wheel arrows stay off the banks")
		run.advance(1.0)
		board.refresh()
		check(board._forces_visible() and board._loaded_axles().size()==2,"Both contacts shown during crossing")
		await process_frame
		run.advance(10.0)
		board.refresh()
		check(run.phase=="result" and board._forces_visible(),"Replay shows reactions for peak stress")
		await process_frame
		board.free()
		await _inspect(run)
	print("Bridge arrows: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _button(view:Diagram,p:Vector2,press:bool):
	var event:=InputEventMouseButton.new()
	event.position=p
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=press
	view._gui_input(event)

func _inspect(run:Session):
	run.phase="inspect"
	run.frame=Rules.analyze(run.level,run.parts,run.tested,1.0)
	var view:=Diagram.new()
	root.add_child(view)
	view.size=Vector2(960,588)
	view.setup(run)
	var moves:=[]
	var picks:=[]
	view.moved.connect(func(x):moves.append(x))
	view.inspected.connect(func(id):picks.append(id))
	var deck:=view.slot_center(0)
	_button(view,deck,true)
	_button(view,deck,false)
	check(moves.size()==1 and is_equal_approx(moves[0],.5) and picks.is_empty(),"Regular experiments still move the truck on a deck tap")
	view.inspect_parts=true
	for mode in 3:
		view.mode=mode
		check(view._forces_visible()==(mode==0),"Only the support view includes wheel loads")
		for id in run.parts:
			var part:Dictionary=run.slots[id]
			var point:=view._location(part.a).lerp(view._location(part.b),.5)
			_button(view,point,true)
			_button(view,point+Vector2(1,1),false)
			check(picks==[id] and moves.size()==1,"A tap picks the visible member without moving the truck")
			picks.clear()
			view.selected_part=id
		await process_frame
	_button(view,Vector2(480,100),true)
	_button(view,Vector2(480,100),false)
	check(is_equal_approx(moves.back(),run.level.n*.5),"Empty space still moves the truck")
	_button(view,deck,true)
	var drag:=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=deck+Vector2(400,0)
	view._gui_input(drag)
	_button(view,drag.position,false)
	check(picks.is_empty() and moves.size()==3,"Dragging from a deck member moves the truck without picking")
	_button(view,Vector2(10,100),true)
	_button(view,Vector2(10,100),false)
	check(is_equal_approx(moves.back(),-Rules.AXLE_OFFSET),"Inspection includes the approach with both wheels on land")
	view.free()

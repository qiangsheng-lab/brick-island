extends SceneTree
## Execute with godot --headless -s res://tests/code_test.gd.
## Uses real models and integration methods, with no reads/writes to user saves.
const VM = preload("res://core/programming/code_vm.gd")
const Editor = preload("res://features/programming/code.gd")
const Sim = preload("res://core/simulation/world_sim.gd")
var failed := 0
var checks := 0

class TestHost extends "res://app/main.gd":
	var writes := 0
	func _ready():
		data = Storage.fresh()
		theme = Theme.new()
		theme.default_font = preload("res://assets/sans.otf")
	func save():
		writes += 1
	func toast(_message:String):
		pass

func _init():
	_test_vm()
	_run.call_deferred()

func check(value:bool, label:String):
	checks += 1
	if not value:
		failed += 1
		push_error("code_test: "+label)

func _test_vm():
	for title in VM.EXAMPLES:
		var src:Dictionary = VM.EXAMPLES[title].duplicate(true)
		var normalized := VM.normalize(src)
		var result := Editor.rules(src)
		check(result.error=="",title+" should compile")
		check(result==Editor.rules(JSON.parse_string(JSON.stringify(src))),title+" JSON round trip")
		check(VM.normalize(normalized)==normalized,title+" canonical representation")
	var square := VM.new()
	var actions:Dictionary = square.run({},true)
	check(square.state.a==4 and square.state.xy.is_zero_approx(),"square returns to start after 4 iterations")
	check(actions.commands.size()==8 and actions.commands[1].op=="turn","motor commands")
	var sensors := VM.new()
	sensors.run(VM.EXAMPLES["感应停车"])
	check(sensors.state.dist==2 and sensors.result.right==0,"simulated distance sensor")
	var module := VM.new()
	module.run(VM.EXAMPLES["模块接力"],true)
	check(module.result.commands[0].n==5 and module.result.commands[2].n==3,"pass arguments")
	check(module.result.action=="跳舞","broadcast crosses scripts")
	var calculator := VM.new()
	calculator.run({"start":[["repeat",3],["if_score",1],["mul",4],["else"],["set",2],["end"],["end"],
		["push"],["set",0],["pop"],["copy"],["div",2]]})
	check(calculator.state.a==16 and calculator.state.b==32 and calculator.stack.is_empty(),"nested branches, list and math")
	var invalid := Editor.rules({"start":[["goal",31],["send",0]],"a":[["send",0]]})
	check(invalid.error!="" and invalid.goal==10,"recursive draft cannot change rules")
	var expensive := VM.new()
	expensive.run({"start":[["repeat",20],["repeat",20],["add",1],["end"],["end"]]},true)
	check(expensive.result.error!="" and expensive.trace.size()==VM.MAX_STEPS,"safe instruction budget")
	check(Editor.rules({"start":[["end"]]}).error!="","bad bracket")
	check(Editor.rules({"start":[["repeat",20],["at",5,0],["end"]]}).error!="","event limit")
	check(Editor.rules({"start":[["set",[]],["div",0],["goal",-9],["nonsense"]]}).goal==1,"data validation")
	var mechanical := Editor.rules({"start":[["left",-25],["right",80],["pace",140],["turn",90],["stop"]]})
	check(is_equal_approx(mechanical.commands[0].left,-0.25) and is_equal_approx(mechanical.commands[0].pace,1.4) and mechanical.left==0,"per-command motor settings")

func _pointer(where:Vector2, down:bool):
	var e := InputEventMouseButton.new()
	e.position = where
	e.global_position = where
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed = down
	root.push_input(e,true)

func _run():
	var host := TestHost.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Editor.new()
	host.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.setup(host)
	await process_frame
	await process_frame
	var tap:Vector2 = panel.library.get_child(0).get_global_rect().get_center()
	_pointer(tap,true)
	_pointer(tap,false)
	check(host.writes==1 and panel._current().back()[0]=="move","tap inserts and saves")
	await process_frame
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = panel.tiles[1].get_global_rect().get_center()-Vector2(0,12)
	drag.global_position = drag.position
	_pointer(panel.library.get_child(1).get_global_rect().get_center(),true)
	root.push_input(drag,true)
	_pointer(drag.position,false)
	check(panel._current()[1][0]=="turn","drag inserts inside loop")
	panel._pick(1)
	panel._set_param(45)
	check(host.rules().commands.front().n==45,"edited parameter propagated")
	panel._restore(false)
	check(host.rules().commands.front().n==90,"undo")
	panel._restore(true)
	check(host.rules().commands.front().n==45,"redo")
	panel._step()
	check(panel.index==0 and panel.tiles[0].active,"single stepping highlights line")
	panel._reset()
	panel._load_template(VM.EXAMPLES["及时雨"])
	var snapshot := {"rules":host.rules(),"stats":host.stats(),"map":Sim.create_map()}
	check(snapshot.rules.events.size()==3,"compiled schedule reaches world")
	var sim := Sim.new()
	sim.start(snapshot)
	var original_count := sim.units.size()
	for tick in 49: sim.step()
	check(sim.weather==0,"weather unchanged before deadline")
	sim.step()
	check(sim.weather==3,"time-based map trigger")
	sim.score[0]=1
	sim.step()
	sim.step()
	check(sim.units.size()==original_count+1,"combined score trigger fires once")
	host.queue_free()
	await process_frame
	print("code_test: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

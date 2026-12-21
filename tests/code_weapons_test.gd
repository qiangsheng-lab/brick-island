extends "res://tests/code_test.gd"
## Use the existing in-memory game host and emulated tablet gestures. The
## preview can configure equipment but cannot create parts or fire projectiles.
const Weapons=preload("res://core/weapons/weapons.gd")

func _test_vm():
	var legacy:=Editor.rules({})
	check(legacy.weapon==0 and legacy.aim==0,"Older programs use all connected weapons and nearest priority")
	for op in ["weapon","aim"]:
		var choices:Array=VM.OPTIONS[op]
		check(VM.BLOCKS[op][4]==choices.size()-1,"Every weapon choice has a valid VM argument")
		for i in choices.size():
			var rows:={"start":[[op,i]]}
			var rules:=Editor.rules(JSON.parse_string(JSON.stringify(rows)))
			check(rules[op]==i and rules.commands.is_empty() and rules.events.is_empty(),"Policy setting survives JSON, without a movement command or timed event")
			check(choices[i] in VM.caption([op,i]),"Trace names the selected option")
	var clamped:=Editor.rules({"start":[["weapon",999],["aim",-4]]})
	check(clamped.weapon==5 and clamped.aim==0,"Corrupt policy indices are clamped")
	var vm:=VM.new()
	var result:=vm.run({"start":[["weapon",1],["m1",2],["aim",1]],
		"m1":[["if_score",5],["weapon",5],["else"],["weapon",3],["end"]]},true)
	check(result.weapon==3 and result.aim==1,"Final executed settings pass through modules and conditions")
	check(vm.trace.front().weapon==1 and vm.trace.front().aim==0,"First trace entry is independent of later changes")
	check(vm.trace.back().weapon==3 and vm.trace.back().aim==1,"Last trace matches active policies")
	var invalid:=Editor.rules({"start":[["weapon",5],["aim",1],["send",0]],"a":[["send",0]]})
	check(invalid.error!="" and invalid.weapon==0 and invalid.aim==0,"Invalid drafts discard partial weapon settings")

func _tap_at(p:Vector2):
	_pointer(p,true)
	await process_frame
	_pointer(p,false)
	await process_frame
	await process_frame

func _tap_option(host:TestHost,caption:String):
	var chosen:Button
	for button in host.dialog.find_children("*","Button",true,false):
		check(root.get_visible_rect().encloses(button.get_global_rect()),"Option fits the tablet")
		if button.text==caption:chosen=button
	check(is_instance_valid(chosen),"Find weapon option "+caption)
	if chosen:await _tap_at(chosen.get_global_rect().get_center())

func _vehicle(host:TestHost)->Dictionary:
	var sim:=Sim.new()
	var board:=Sim.create_map(32,true)
	board.units=[[0,0,16*32+5]]
	sim.start({"rules":host.rules(),"map":board,"stats":host.stats(),"parts":host.data.parts})
	return sim.units.front()

func _run():
	root.size=Vector2i(1440,900)
	var host:=TestHost.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.data.program={"start":[]}
	var panel:=Editor.new()
	host.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_top=88
	panel.setup(host)
	await process_frame
	await process_frame
	await _tap_at(panel.slot_buttons[1].get_global_rect().get_center())
	for tile in panel.library.get_children():
		if tile.row[0] not in ["weapon","aim"]:continue
		check(panel.library_scroll.get_global_rect().encloses(tile.get_global_rect()),"The new block is visible without scrolling")
		check(tile.field.end.x<tile.size.x-33,"Parameter does not cover insert control")
		await _tap_at(tile.get_global_rect().get_center())
	check(panel.program.start==[["weapon",0],["aim",0]],"Tap both power blocks")
	check("积木拼装" in panel.status.text,"Unarmed designs show installation help")
	for i in 2:
		var tile=panel.tiles[i]
		await _tap_at(tile.global_position+tile.field.get_center())
		check(is_instance_valid(host.dialog),"Tap parameter opens the choice dialog")
		await _tap_option(host,Weapons.MODES[2] if i==0 else Weapons.AIM[1])
	check(host.rules().weapon==2 and host.rules().aim==1,"Typed settings reach game rules")
	check(Weapons.MODES[2] in panel.monitor[5].text and Weapons.AIM[1] in panel.monitor[5].text,"Preview shows the configured weapon and target priority")
	panel._restore(false)
	check(host.rules().aim==0 and host.rules().weapon==2,"Undo changes priority alone")
	panel._restore(true)
	check(host.rules().aim==1,"Redo restores priority")
	panel._step()
	check(Weapons.AIM[0] in panel.monitor[5].text,"Step preview shows only instructions executed so far")
	panel._step()
	check(Weapons.AIM[1] in panel.monitor[5].text,"Target policy changes at its own instruction")
	panel.free()
	host.data.parts=[
		{"kind":"battery","x":0,"y":0,"z":0,"r":0,"c":"3366ee"},
		{"kind":"frost_cannon","x":0,"y":5,"z":0,"r":0,"c":"77bbdd"},
		{"kind":"shield_emitter","x":2,"y":5,"z":0,"r":0,"c":"20aa70"}]
	panel=Editor.new()
	host.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_top=88
	panel.setup(host)
	await process_frame
	check("冰晶、护盾" in panel.status.text,"Selecting a cannon keeps the shield active")
	var car:=_vehicle(host)
	check(car.weapons==["frost_cannon","shield_emitter"] and car.aim==1,"The simulator reads the saved code and connected hardware")
	panel._pick(0)
	panel._set_param(3)
	check("只有护盾" in panel.status.text,"Selecting an absent cannon never simulates a shot")
	panel._set_param(5)
	check("关闭" in panel.status.text and _vehicle(host).weapons.is_empty(),"Disable also switches off the shield")
	panel._load_template(VM.EXAMPLES["武器护航"])
	check(host.rules().weapon==0 and host.rules().aim==1,"Escort example arms only real equipment and prioritizes the leader")
	host.queue_free()
	await process_frame
	print("Code weapons: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

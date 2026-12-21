extends SceneTree
## godot --headless -s res://tests/people_test.gd
## Exercise the character workshop through a private, in-memory save file.

const People = preload("res://features/characters/people.gd")
const Model = preload("res://shared/rendering/people_model.gd")

class MemoryHost:
	var data := {"actor":{}}
	var saved := ""
	func save():
		saved = JSON.stringify(data)
	func toast(_message): pass
	func go(_tab): pass

var host := MemoryHost.new()
var page
var failures: Array[String] = []
var checks := 0

func _init():
	call_deferred("_run")

func _check(ok:bool, message:String):
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _open():
	page = People.new()
	root.add_child(page)
	page.size = Vector2(1440,812)
	page.setup(host)

func _tap(button:Button):
	var point := button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.pressed = pressed
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		root.push_input(event,true)
		await process_frame

func _button(label:String) -> Button:
	for item in page.right.get_children():
		if item is Button and item.text == label:
			return item
	_check(false,"Button not found "+label)
	return Button.new()

func _run():
	root.size = Vector2i(1440,900)
	_open()
	await process_frame
	_check(page.slots.size()==3,"First run has three example crew members")
	await _tap(_button("猫耳帽"))
	_check(host.data.actor.hat=="猫耳帽","Touch selection updates active character")
	await _tap(_button("装备"))
	await _tap(_button("能量盾"))
	_check(host.data.actor.gear=="能量盾","Equipped shield is visible outside the editor")
	page._select(3)
	page._choose_prop("role","机器人")
	page._choose_prop("tip","星翼")
	_check(page.slots.size()==4 and page.slots[0].role=="工程师","Duplicate has an independent role")
	await _tap(_button("动作"))
	page._add_frame()
	_check(page.actor.frames.size()==4 and page.frame==1,"Inserts after current keyframe")
	var readout := Label.new()
	page._adjust(115,1,readout)
	readout.free()
	page._frame_duration(3)
	_check(page.actor.frames[1].sec==1.0,"Transition duration persists")
	_check(page.actor.frames[0].pose[1]==0 and page.slots[0].frames[1].pose[1]==30,"No shared poses between frames or slots")
	var actor = People.make(host.data.actor)
	root.add_child(actor)
	actor.act("custom")
	actor.sample(.5)
	_check(is_equal_approx(actor._arms[0].rotation_degrees.x,-115),"Custom pose reaches its keyed angle")
	actor.sample(.25)
	_check(is_equal_approx(actor._arms[0].rotation_degrees.x,-57.5),"Interpolates between poses")
	actor.act("walk")
	actor.sample(.14)
	var pose:Transform3D = actor._legs[0].transform
	actor.sample(.56)
	actor.sample(.14)
	_check(actor._legs[0].transform.is_equal_approx(pose),"Seek and replay use the same animation phase")
	actor.queue_free()
	await _tap(_button("导演"))
	page._add_shot()
	page._speaker()
	_check(page.on_stage==0 and page.active==3,"Switching the speaker retains the director")
	page._edit_shot("line","水晶岛集合")
	page._play_story()
	page._process(2.1)
	_check(page.shot==1 and page.caption.text=="水晶岛集合","The next shot displays its own dialogue")
	for _i in 3:page._process(4.0)
	_check(not page.shooting and page.shot==0,"The film returns to shot one")
	# Simulate process death, reload JSON and verify the second copy as well.
	page.queue_free()
	await process_frame
	host.data = JSON.parse_string(host.saved)
	_open()
	_check(page.active==3 and page.actor.role=="机器人","Saved active slot reopens")
	_check(page.actor.story[1].line=="水晶岛集合" and page.actor.frames[1].pose[1]==115,"Timeline and pose survive serialization")
	for member in host.data.actor.members:
		_check(not member.has("members"),"Saved slot structure is not recursive")
	page._tab(2)
	for _i in 7:page._delete_frame()
	_check(page.actor.frames.size()==1,"At least one frame remains")
	page._tab(3)
	for _i in 7:page._delete_shot()
	_check(page.actor.story.size()==1,"At least one shot remains")
	for dimensions in [Vector2(1440,992),Vector2(1740,812)]:
		page.size = dimensions
		_check(not page.left.get_rect().intersects(page.preview.get_rect()) and not page.preview.get_rect().intersects(page.right.get_rect()),"Preview stays clear of controls")
	for i in People.GEARS.size():
		var model := People.make({"gear":People.GEARS[i]})
		for a in Model.ACTIONS:
			model.act(a)
			model.sample(1.35)
			_check(model._body.transform.is_finite(),"Finite body pose in "+a)
		model.free()
	page.queue_free()
	await process_frame
	print("People workshop: ", checks, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Pointer-driven tablet flow. Only the animation clock is accelerated.
const Vault=preload("res://core/storage/storage.gd")
var game
var checks:=0
var errors:=0

func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		printerr("Run via tools/test.sh using isolated temporary storage.")
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool, description:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(description)

func _find(label:String)->Button:
	var scope:Node=game.dialog if is_instance_valid(game.dialog) else game
	var fallback:Button
	for b in scope.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion(): continue
		if b.text==label or b.tooltip_text==label or b.name==label: return b
		if b.text.replace(" ","").contains(label.replace(" ","")): fallback=b
	return fallback

func _click(point:Vector2):
	if not root.get_visible_rect().has_point(point):
		check(false,"Tap outside visible area: "+str(point))
		quit(1)
		await process_frame
		return
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
		await process_frame

func _tap(label:String):
	await process_frame
	await process_frame
	var b:=_find(label)
	if not b or b.disabled:
		check(false,"Missing or disabled button: "+label)
		quit(1)
		await process_frame
		return
	await _click(b.get_global_rect().get_center())

func _profile(index:int):
	await _tap("家庭档案与设置")
	await _tap("切换档案")
	await _tap(game.vault.store.profiles[index].name)
	check(game.vault.store.active==index and game.current=="studio","Profile change starts at home")

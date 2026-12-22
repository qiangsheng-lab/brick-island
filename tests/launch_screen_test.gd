extends "res://tests/support/ui_test.gd"
## Use the real main scene. A menu embedded by a test, preview or editor
## should not acquire a splash overlay when it enters the tree.

func _start():
	if change_scene_to_file("res://main.tscn") != OK:
		push_error("Could not start the game")
		quit(1)
		return
	await scene_changed
	game = current_scene
	game.vault.store.sound = false
	await process_frame

func _check_cover(language: String):
	var cover := game.get_node_or_null("LaunchScreen") as Control
	check(cover != null, "Cold launch displays the cover")
	if not cover:
		return
	check(cover.get_global_rect() == root.get_visible_rect(), "Cover fits expanded tablet viewport")
	check(cover._title.resource_path == "res://assets/launch/wordmark-" + language + ".svg", "Use saved menu language")
	check(cover._art.resource_path == "res://assets/launch/crossing.png", "Continue the island scene when the localized title appears")
	check(cover._art.get_size().aspect() == Vector2(4,3).aspect(), "Use the uncropped tablet scene")
	check(game.current == "studio" and game._history.is_empty(), "Home is ready without an extra navigation step")

func _check_home():
	check(not game.has_node("LaunchScreen"), "Release the cover after dismissal")
	check(game.current == "studio" and not is_instance_valid(game.dialog), "The first tap never opens a menu")
	check(game._history.is_empty(), "No launch page in Back history")

func _run():
	root.size = Vector2i(1440, 1080)
	await _start()
	_check_cover("zh")
	var button := _find("动手创造")
	await _click(button.get_global_rect().get_center())
	_check_home()
	await _tap("动手创造")
	check(game.current == "create", "A subsequent tap reaches the menu")
	game.home()
	await process_frame
	_check_home()
	await _tap("English · Preview")
	game.flush()

	root.size = Vector2i(1920, 1080)
	await _start()
	_check_cover("en")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	_check_home()

	await _start()
	_check_cover("en")
	var touch := InputEventScreenTouch.new()
	touch.position = _find("Library").get_global_rect().get_center()
	for down in [true, false]:
		touch.pressed = down
		root.push_input(touch, true)
		await process_frame
	_check_home()

	await _start()
	_check_cover("en")
	await create_timer(1.7).timeout
	_check_home()
	check(_find("Library") != null, "Automatic entry preserves language")
	game.flush()

	# A damaged primary save leaves a notification. An unsupported newer
	# version opens a read-only warning. Neither may hide behind the art.
	var file := FileAccess.open(Vault.FILE, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	await _start()
	check(game.vault.recovered and not game.has_node("LaunchScreen"), "Show backup recovery immediately")
	file = FileAccess.open(Vault.FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": Vault.Schema.VERSION + 1, "profiles": []}))
	file.close()
	await _start()
	check(game.vault.read_only and is_instance_valid(game.dialog) and not game.has_node("LaunchScreen"), "Show save protection immediately")
	unload_current_scene()
	await process_frame
	print("Launch checks: %d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)

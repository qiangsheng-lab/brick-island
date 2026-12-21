extends "res://tests/support/ui_test.gd"

const Words = preload("res://locales/menu_text.gd")
const Nav = preload("res://app/navigation/navigation.gd")
const ArmorFields = preload("res://core/maps/armor_fields.gd")
const Chapters = preload("res://core/maps/world_battlefields.gd")

func _catalogs():
	var words := Words.new()
	for invalid in [null, "ru", 0, {}, []]:
		words.select(invalid)
		check(words.locale == "zh_CN", "Invalid or absent preferences use Chinese")
	var token := RegEx.create_from_string("%[.0-9]*[dfs]")
	for pair in [[Words.ZH.TITLES, Words.EN.TITLES], [Words.ZH.HINTS, Words.EN.HINTS], [Words.ZH.MESSAGES, Words.EN.MESSAGES]]:
		var zh: Dictionary = pair[0]
		var en: Dictionary = pair[1]
		check(zh.size() == en.size(), "Catalog sizes agree")
		for key in zh:
			var translated: String = en.get(key, "")
			check(not translated.strip_edges().is_empty(), "English translation for " + key)
			var slots := func(match_): return match_.get_string()
			check(token.search_all(zh[key]).map(slots) == token.search_all(translated).map(slots), "Format slots for " + key)
	for field in ArmorFields.NAMES.size():
		check(words.text("field.%d" % field) == ArmorFields.NAMES[field], "Field index stable")
	for chapter in Chapters.NAMES.size():
		check(words.text("chapter.%d" % chapter) == Chapters.NAMES[chapter], "Chapter index stable")

func _start():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound = false
	await process_frame
	await process_frame

func _layout(scope: Control):
	await process_frame
	await process_frame
	for label in scope.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.autowrap_mode: continue
		var font: Font = label.get_theme_font("font")
		var size: int = label.get_theme_font_size("font_size")
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		check(width <= label.size.x + 1, "Label fits: %s (%d/%d)" % [label.text, width, label.size.x])
	for button in scope.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			check(root.get_visible_rect().encloses(button.get_global_rect()), "Button in viewport: " + button.text)

func _menus():
	for hub in Nav.GROUPS:
		game.go(hub)
		await _layout(game.page)
		await _layout(game.bar)
		for tab in Nav.GROUPS[hub]:
			var button := _find(Words.EN.TITLES[tab])
			check(button != null and button.accessibility_description == Words.EN.HINTS[tab], "Accessible English route " + tab)
		game.home()

func _run():
	_catalogs()
	root.size = Vector2i(1440, 900)
	await _start()
	check(_find("动手创造") != null, "Default menu in Chinese")
	game.data.title = "任务 Build"
	var original: Dictionary = game.data.duplicate(true)
	await _tap("English · Preview")
	check(game.recent_card().caption.ends_with(original.title), "Project name preserved")
	await _menus()
	root.size = Vector2i(1440, 1080)
	await _menus()
	await _tap("Library")
	await _layout(game.dialog)
	await _tap("Manage")
	await _layout(game.dialog)
	game.close_dialog()
	await _tap("Profiles and settings")
	await _layout(game.dialog)
	await _tap("My stars")
	await _layout(game.dialog)
	await _tap("Captain")
	check(game.current == "custom" and game.data == original, "Guide opens chooser without editing a project")
	await _tap("Defense")
	check(game.current == "battle" and game.data.world.mode == 2, "Task dispatch uses stable index")
	game.home()
	var recent: Dictionary = game.vault.profile().recent.duplicate(true)
	check(game.recent_card().caption.ends_with("Defense"), "Recent task in English")
	game.flush()
	game.free()
	await _start()
	check(game.words.locale == "en" and _find("Play again") != null, "Language and recent activity survive restart")
	await _tap("Play again")
	check(game.current == "battle" and game.data.world.mode == 2, "Replay uses stable task ID")
	var page: Control = game.page
	await _tap("Profiles and settings")
	await _tap("Parent settings")
	await _layout(game.dialog)
	await _tap("简体中文")
	check(_find("开源许可与署名") != null and game.page == page, "Return to Chinese without recreating the running page")
	game.home()
	check(game.recent_card().caption.ends_with("泡泡塔防") and game.vault.profile().recent == recent, "Changing language preserves recent data")
	game.free()
	await process_frame
	print("Menu locale checks: %d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)

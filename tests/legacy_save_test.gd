extends "res://tests/support/ui_test.gd"
## Synthetic family archive written by Storage.archive() at 2a1101b. Keep the
## original bytes and digest so a matching writer/reader bug cannot mask drift.
const Modes = preload("res://core/simulation/game_modes.gd")

func _run():
	var raw := FileAccess.get_file_as_string("res://tests/legacy_v1.fixture")
	var payload: String = JSON.parse_string(raw).payload
	var original: Dictionary = JSON.parse_string(payload)
	var choices := Vault.unpack(raw)
	check(choices.size() == 5, "Import four current works and one older version, excluding trash")
	if choices.size() == 5:
		check(choices[2].work == original.profiles[2].work, "Import the complete map and vehicle")
		check(choices[3].work.title == "昨天的作品", "Preserve the earlier version")

	var file := FileAccess.open(Vault.FILE, FileAccess.WRITE)
	file.store_string(payload)
	file.close()
	var vault := Vault.new()
	vault.open()
	check(vault.state == Vault.LoadState.READY and vault.store == original, "Read the pre-refactor save")
	check(vault.write(), "Save in the same format")
	check(JSON.parse_string(FileAccess.get_file_as_string(Vault.FILE)) == original, "Round trip every field")
	check(Vault.unpack(vault.archive()) == choices, "Re-export the same five choices")

	root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.vault.store.active == 2 and game.data.title == "旧版塔防", "Open the saved profile")
	game.open_recent()
	await process_frame
	check(game.current == "battle" and game.page.board.mode == Modes.Id.DEFENSE, "Resume the stored mode")
	check(game.page.board.tiles == original.profiles[2].work.world.tiles, "Keep custom terrain")
	check(game.vault.profile().campaign["0"].stars == 2, "Keep campaign progress")
	check(game.vault.profile().trash[0].work.title == "测试履带车", "Keep deleted works recoverable")
	game.queue_free()
	await process_frame
	await process_frame
	print("Legacy save: %d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)

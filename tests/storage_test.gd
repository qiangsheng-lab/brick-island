extends SceneTree
const Vault = preload("res://core/storage/storage.gd")
const BACKUP = Vault.FILE + ".backup"
var checks := 0

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		push_error(message)

func put(path: String, data: Variant) -> String:
	var text := JSON.stringify(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return text

func _initialize():
	if OS.get_environment("BRICK_TEST") != "1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		quit(2)
		return
	call_deferred("exercise")

func exercise():
	var vault := Vault.new()
	vault.open()
	check(vault.state == Vault.LoadState.NEW and not vault.read_only, "First launch")
	var legacy := vault.store.duplicate(true)
	legacy.profiles[0].work.title = "旧作品"
	legacy.profiles[0].work.erase("modules")
	legacy.profiles[0].erase("trash")
	legacy.erase("mirror")
	legacy.extra = {"keep": 9}
	var safe := put(BACKUP, legacy)
	for bad in [4, -1, 0.5, "2", null]:
		var broken := legacy.duplicate(true)
		broken.active = bad
		put(Vault.FILE, broken)
		vault.open()
		check(vault.recovered and vault.profile().work.title == "旧作品", "Bad active index recovers")
		check(vault.write() and FileAccess.get_file_as_string(BACKUP) == safe, "Leave good backup intact")
	vault.open()
	check(not vault.recovered and vault.store.extra.keep == 9, "Preserve unknown fields")
	check(vault.profile().trash == [] and vault.profile().work.modules == [], "Supply legacy defaults")
	var broken_map := legacy.duplicate(true)
	var work: Dictionary = broken_map.profiles[0].work
	work.world = preload("res://core/simulation/world_sim.gd").create_map()
	work.world.tiles[0] = null
	check(Vault.Schema.decode(broken_map).is_empty(), "Reject unusable terrain")
	work.world.tiles[0] = 1
	work.world_teams = []
	check(Vault.Schema.decode(broken_map).is_empty(), "Reject incomplete team slots")
	work.world_teams = [{}, {}]
	check(not Vault.Schema.decode(broken_map).is_empty(), "Keep valid version 1 boards and team slots")
	var invalid := legacy.duplicate(true)
	invalid.profiles[2].work.parts = null
	put(Vault.FILE, invalid)
	vault.open()
	check(vault.recovered, "Check every profile before accepting a file")
	var bad_backup := put(BACKUP, invalid)
	vault.open()
	check(vault.state == Vault.LoadState.DAMAGED and not vault.write(), "Do not overwrite unreadable saves")
	check(FileAccess.get_file_as_string(BACKUP) == bad_backup, "Preserve damaged backup")
	var future := legacy.duplicate(true)
	future.version = 2
	put(Vault.FILE, legacy)
	put(BACKUP, future)
	vault.open()
	check(vault.read_only and not vault.write(), "Protect a newer backup during rotation")
	var original := put(Vault.FILE, future)
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.vault.state == Vault.LoadState.NEWER and is_instance_valid(game.dialog), "Explain read-only mode")
	game.go("games")
	check(game.saver.is_stopped(), "No autosave while protected")
	game.flush()
	check(FileAccess.get_file_as_string(Vault.FILE) == original and FileAccess.get_file_as_string(BACKUP) == original, "Preserve both future files")
	game.free()
	put(Vault.FILE, legacy)
	put(BACKUP, legacy)
	vault.open()
	check(not vault.read_only, "Reopen a compatible file")
	for i in 63:
		vault.checkpoint(str(i))
	var p := vault.profile()
	check(p.versions.size() == 40 and p.trash.size() == 20, "Normal history caps")
	var restored: String = p.trash[0].note
	vault.trash(0, true)
	check(p.versions.front().note == restored and p.versions.size() == 40, "Keep restored item and respect cap")
	vault.checkpoint("after undo")
	check(p.versions.size() == 40 and p.trash.size() == 20, "Caps survive another save")
	await process_frame
	print("Storage checks: ", checks)
	quit()

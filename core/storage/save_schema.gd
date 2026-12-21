extends RefCounted
## Decode only JSON data. Keep version 1 and preserve unknown fields on round trips.
const Modes = preload("res://core/simulation/game_modes.gd")
const Bricks = preload("res://core/building/part_catalog.gd")
const VERSION = 1
const PROFILE_COUNT = 4

static func newer(obj: Variant) -> bool:
	return obj is Dictionary and typeof(obj.get("version")) in [TYPE_INT, TYPE_FLOAT] and obj.version > VERSION

static func decode(obj: Variant) -> Dictionary:
	if not obj is Dictionary or obj.get("version") != VERSION:
		return {}
	if not obj.get("profiles") is Array or obj.profiles.size() != PROFILE_COUNT:
		return {}
	# Older family backups can omit preferences, trash and module lists.
	obj.merge({"active": 0, "sound": true, "mirror": false})
	if not _index(obj.active, PROFILE_COUNT) or not obj.sound is bool or not obj.mirror is bool:
		return {}
	for profile in obj.profiles:
		if not profile is Dictionary or not profile.get("name") is String or not _work_ok(profile.get("work")):
			return {}
		profile.merge({"versions": [], "trash": []})
		for history in [profile.versions, profile.trash]:
			if not history is Array:
				return {}
			for entry in history:
				if not entry is Dictionary or not _work_ok(entry.get("work")):
					return {}
				entry.merge({"name": entry.work.title, "stamp": "", "note": ""})
				for field in ["name", "stamp", "note"]:
					if not entry[field] is String:
						return {}
	return obj

static func _index(value: Variant, size: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 0 and value < size and value == floorf(value)

static func _work_ok(work: Variant) -> bool:
	if not work is Dictionary or not work.get("title") is String:
		return false
	work.merge({"modules": [], "actor": {}, "program": {}, "world": {}})
	for key in ["actor", "program", "world"]:
		if not work[key] is Dictionary:
			return false
	if not work.get("parts") is Array or not work.modules is Array:
		return false
	for part in work.parts:
		if not part is Dictionary or not Bricks.catalog().has(part.get("kind")):
			return false
		if not part.get("c") is String or not Color.html_is_valid(part.c):
			return false
		for coord in ["x", "y", "z", "r"]:
			if typeof(part.get(coord)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(part[coord]):
				return false
	if work.has("world_teams"):
		if not work.world_teams is Array or work.world_teams.size() != 2:
			return false
		for team in work.world_teams:
			if not team is Dictionary:
				return false
	var world: Dictionary = work.world
	if world.is_empty():
		return true
	if not _index(world.get("n"), 129) or int(world.n) not in [32, 64, 128]:
		return false
	var size := int(world.n) * int(world.n)
	if not world.get("tiles") is Array or world.tiles.size() != size:
		return false
	if not world.get("marks") is Array or world.marks.size() != 3 or not world.get("units") is Array:
		return false
	for tile in world.tiles:
		if typeof(tile) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(tile) or tile < 0 or tile != floorf(tile):
			return false
	for cell in world.marks:
		if not _index(cell, size):
			return false
	for unit in world.units:
		if not unit is Array or unit.size() < 3 or not _index(unit[0], 2) or not _index(unit[1], 4) or not _index(unit[2], size):
			return false
	world.merge({"name": "我的地图", "mode": Modes.Id.CRYSTAL, "weather": 0})
	return world.name is String and _index(world.mode, Modes.TITLES.size()) and _index(world.weather, 6)

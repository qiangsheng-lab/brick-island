extends RefCounted
## Stable route keys are also used in family profiles. Task order is independent of saved mode IDs.
const SCRIPTS = {
	"build": "res://features/workshop/workshop.gd",
	"lab": "res://features/test_drive/lab.gd",
	"people": "res://features/characters/people.gd",
	"code": "res://features/programming/code.gd",
	"map": "res://features/map_editor/world.gd",
	"battle": "res://features/map_editor/world.gd",
	"campaign": "res://features/campaign/campaign.gd",
	"armor": "res://features/armor/armor.gd",
	"seek": "res://features/hide_seek/seek.gd",
	"bridge": "res://features/bridge/bridge.gd",
}
const Modes=preload("res://core/simulation/game_modes.gd")
const MODES=Modes.TITLES
const GROUPS = {
	"studio":["create","experiments","games"],
	"create":["build","people","map","code"],
	"experiments":["lab","bridge","range"],
	"games":["armor","campaign","seek","custom"],
	"custom":["task0","task1","task2","task3","task4"]
}
const Chinese = preload("res://locales/zh_CN.gd")
const TITLES = Chinese.TITLES
const HINTS = Chinese.HINTS
const QUESTS = [
	["build",Chinese.MESSAGES["quest.build"],Chinese.MESSAGES["goal.build"],"2867f6"],
	["lab",Chinese.MESSAGES["quest.lab"],Chinese.MESSAGES["goal.lab"],"ed7a27"],
	["people",Chinese.MESSAGES["quest.people"],Chinese.MESSAGES["goal.people"],"08a58d"],
	["code",Chinese.MESSAGES["quest.code"],Chinese.MESSAGES["goal.code"],"8255d9"],
	["map",Chinese.MESSAGES["quest.map"],Chinese.MESSAGES["goal.map"],"4a9f32"],
	["battle",Chinese.MESSAGES["quest.battle"],Chinese.MESSAGES["goal.battle"],"eb5663"]
]

# Optional in old family files. Never count arbitrary keys (or truthy
# strings imported from a damaged backup) as completed activities.
static func stars(profile:Dictionary,quests:Array=QUESTS)->Dictionary:
	var badges=profile.get("badges")
	var earned:={}
	var upcoming:=""
	for quest in quests:
		var key:String=quest[0]
		var done=badges.get(key) if badges is Dictionary else null
		if done is bool and done:earned[key]=true
		elif upcoming.is_empty():upcoming=key
	return {"earned":earned,"score":earned.size(),"next":upcoming}

static func parent(tab:String)->String:
	if tab=="battle": return "custom"
	for section in GROUPS:
		if tab in GROUPS[section]: return section
	return "studio"


# Older profiles have no recent entry. Treat partial records as navigation
# hints only, never as trusted indexes or a request to load a saved game.
static func last_activity(profile:Dictionary)->Dictionary:
	var entry=profile.get("recent")
	if not entry is Dictionary: return {}
	var tab=entry.get("tab")
	if not tab is String or (tab not in SCRIPTS and tab!="range"): return {}
	var record:={"tab":tab}
	match tab:
		"lab","range":
			var key:="car" if tab=="lab" else "weapon"
			if entry.get(key) is String: record[key]=entry[key]
		"battle":
			if _index(entry.get("mode")): record.mode=int(entry.mode)
		"armor","campaign":
			record.options={}
			if entry.get("options") is Dictionary:
				for key in ["field","force","formation","rival","chapter","route","field_size"]:
					var value=entry.options.get(key)
					if _index(value):record.options[key]=int(value)
	return record

static func _index(value:Variant)->bool:
	return value is int or (value is float and is_finite(value) and value==floorf(value))

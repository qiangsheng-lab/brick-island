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
const TITLES = {
	"studio":"首页","create":"动手创造","experiments":"工程实验","games":"游戏乐园",
	"build":"积木拼装","people":"人物设计","map":"地图编辑","code":"积木编程",
	"lab":"试车场","bridge":"造桥挑战","range":"武器靶场",
	"armor":"钢铁洪流","campaign":"经典战役","seek":"积木躲猫猫","custom":"自定义推演",
	"battle":"自定义推演","task0":MODES[0],"task1":MODES[1],"task2":MODES[2],
	"task3":MODES[3],"task4":MODES[4]
}
const HINTS = {
	"create":"拼积木、造人物、画地图、编程","experiments":"试车、造桥、试射","games":"躲猫猫、坦克对战、塔防",
	"build":"从空白底板或模型开始","people":"换造型、职业和动作",
	"map":"画地形、摆建筑、铺路线","code":"给车辆、人物和关卡编程序",
	"lab":"换车、换路面，观察动力和传动","bridge":"用有限的积木造桥，比比承重","range":"试射、看射程和充能时间",
	"armor":"指挥坦克争夺三条战线","campaign":"六场战役，选关夺星",
	"seek":"找小猫、藏小猫，和家人轮流玩","custom":"塔防、占点等 5 种地图任务",
	"task0":"把水晶运回自己的城堡","task1":"在旗帜附近坚持得分","task2":"摆好泡泡塔，拦住云团",
	"task3":"运送建材，完成桥梁工程","task4":"不限比分，自由观察和试车"
}
const QUESTS = [
	["build","小小设计师","给作品加积木或换颜色","2867f6"],
	["lab","试车员","去试车场，开动你的车","ed7a27"],
	["people","造型师","改变队员的造型或职业","08a58d"],
	["code","小小程序员","改一段程序，看看效果","8255d9"],
	["map","造岛师","在地图上画出喜欢的地形","4a9f32"],
	["battle","指挥官","布好队伍，开始推演","eb5663"]
]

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
				for key in ["field","force","formation","rival","chapter","route"]:
					var value=entry.options.get(key)
					if _index(value):record.options[key]=int(value)
	return record

static func _index(value:Variant)->bool:
	return value is int or (value is float and is_finite(value) and value==floorf(value))

extends RefCounted
const Bricks=preload("res://core/building/model_presets.gd")
const FILE="user://atelier.json"
const NAMES=["小小工程师","家人一号","家人二号","家人三号"]
const Schema = preload("res://core/storage/save_schema.gd")
const MAX_VERSIONS = 40
const MAX_TRASH = 20
enum LoadState { NEW, READY, BACKUP, DAMAGED, NEWER }
var state := LoadState.NEW
var read_only: bool:
	get: return state in [LoadState.DAMAGED, LoadState.NEWER]
var store:Dictionary
var recovered:=false

static func fresh(title:="极光号履带车")->Dictionary:
	return {"title":title,"parts":Bricks.starter(),"actor":{},"world":{},"program":{},"modules":[]}

func profile()->Dictionary:
	return store.profiles[int(store.active)]

func open():
	recovered = false
	state = LoadState.NEW
	# Check both versions before rotating either file. A downgraded app must
	# not erase the only copy of a save it cannot understand.
	var candidates: Array = []
	for filename in [FILE, FILE + ".backup"]:
		var obj: Variant = null
		if FileAccess.file_exists(filename):
			state = LoadState.DAMAGED
			var parser := JSON.new()
			if parser.parse(FileAccess.get_file_as_string(filename)) == OK:
				obj = parser.data
				if Schema.newer(obj):
					state = LoadState.NEWER
					break
		candidates.append(obj)
	for i in candidates.size():
		store = Schema.decode(candidates[i])
		if not store.is_empty():
			if state != LoadState.NEWER:
				recovered = i == 1
				state = LoadState.BACKUP if recovered else LoadState.READY
			return
	store = {"version": Schema.VERSION, "active": 0, "profiles": [], "mirror": false, "sound": true}
	for n in NAMES:
		store.profiles.append({"name": n, "work": fresh(), "versions": [], "trash": []})

func write()->bool:
	if read_only: return false
	var tmp:=FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not tmp: return false
	tmp.store_string(JSON.stringify(store,"",false))
	tmp.flush()
	var written:=tmp.get_error()==OK
	tmp.close()
	if not written: return false
	if not recovered and FileAccess.file_exists(FILE):
		if DirAccess.rename_absolute(FILE,FILE+".backup")!=OK: return false
	if DirAccess.rename_absolute(FILE+".new",FILE)!=OK: return false
	recovered=false
	state=LoadState.READY
	return true

func checkpoint(note:String=""):
	var p:=profile()
	var stamp:=Time.get_datetime_string_from_system(false,true)
	p.versions.push_front({"name":p.work.title,"note":note,"stamp":stamp,"work":p.work.duplicate(true)})
	_trim(p)

func _trim(p: Dictionary):
	while p.versions.size() > MAX_VERSIONS:
		p.trash.push_front(p.versions.pop_back())
	if p.trash.size() > MAX_TRASH:
		p.trash.resize(MAX_TRASH)

func recover(i:int):
	var p:=profile()
	var chosen:Dictionary=p.versions[i].work.duplicate(true)
	checkpoint("切换前")
	p.work=chosen

func trash(i:int,undo:bool):
	var p:=profile()
	if undo: p.versions.push_front(p.trash.pop_at(i))
	else:
		p.trash.push_front(p.versions.pop_at(i))
	_trim(p)

# A checksum covers the exact JSON string, including saved float precision.
# Never deserialize exported games as Objects, scripts or executable resources.
func archive()->String:
	var payload:=JSON.stringify(store,"",false)
	return JSON.stringify({"format":"BrickCommander-1","digest":payload.sha256_text(),"payload":payload})

static func unpack(raw:String)->Array:
	var json:=JSON.new()
	if json.parse(raw)!=OK or not json.data is Dictionary: return []
	var packet:Dictionary=json.data
	if packet.get("format")!="BrickCommander-1" or not packet.get("payload") is String: return []
	var text:String=packet.payload
	if text.sha256_text()!=packet.get("digest"): return []
	if json.parse(text)!=OK or not json.data is Dictionary: return []
	var obj := Schema.decode(json.data)
	if obj.is_empty(): return []
	var choices:=[]
	for p in obj.profiles:
		choices.append({"label":p.name+"   /   "+p.work.title+"   ·   当前作品","work":p.work})
		for item in p.versions:
			choices.append({"label":p.name+"   /   "+item.work.title+"   ·   "+str(item.get("stamp","")),"work":item.work})
	return choices

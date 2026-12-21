extends RefCounted
const Bricks=preload("res://bricks.gd")
const FILE="user://atelier.json"
const NAMES=["小小工程师","家人一号","家人二号","家人三号"]
var store:Dictionary
var recovered:=false

static func fresh(title:="极光号履带车")->Dictionary:
	return {"title":title,"parts":Bricks.starter(),"actor":{},"world":{},"program":{},"modules":[]}

func profile()->Dictionary:
	return store.profiles[int(store.active)]

func open():
	for filename in [FILE,FILE+".backup"]:
		if not FileAccess.file_exists(filename): continue
		var parser:=JSON.new()
		if parser.parse(FileAccess.get_file_as_string(filename))!=OK: continue
		var obj=parser.data
		if obj is Dictionary and obj.get("version")==1 and obj.get("profiles") is Array and obj.profiles.size()==4:
			store=obj
			recovered=filename!=FILE
			return
	store={"version":1,"active":0,"profiles":[],"mirror":false,"sound":true}
	for n in NAMES: store.profiles.append({"name":n,"work":fresh(),"versions":[],"trash":[]})

func write()->bool:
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
	return true

func checkpoint(note:String=""):
	var p:=profile()
	var stamp:=Time.get_datetime_string_from_system(false,true)
	p.versions.push_front({"name":p.work.title,"note":note,"stamp":stamp,"work":p.work.duplicate(true)})
	if p.versions.size()>40:
		p.trash.push_front(p.versions.pop_back())
		if p.trash.size()>20: p.trash.pop_back()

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
		if p.trash.size()>20: p.trash.pop_back()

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
	var obj:Dictionary=json.data
	if obj.get("version")!=1 or not obj.get("profiles") is Array or obj.profiles.size()!=4: return []
	var choices:=[]
	for p in obj.profiles:
		if not p is Dictionary or not p.get("name") is String or not p.get("versions") is Array: return []
		if not _work_ok(p.get("work")): return []
		choices.append({"label":p.name+"   /   "+p.work.title+"   ·   当前作品","work":p.work})
		for item in p.versions:
			if not item is Dictionary or not _work_ok(item.get("work")): return []
			choices.append({"label":p.name+"   /   "+item.work.title+"   ·   "+str(item.get("stamp","")),"work":item.work})
	return choices

static func _work_ok(work:Variant)->bool:
	if not work is Dictionary or not work.get("title") is String: return false
	for key in ["actor","program","world"]:
		if not work.get(key) is Dictionary: return false
	if not work.get("parts") is Array or not work.get("modules") is Array: return false
	for p in work.parts:
		if not p is Dictionary or not Bricks.catalog().has(p.get("kind")): return false
		if not p.get("c") is String or not Color.html_is_valid(p.c):return false
		for coord in ["x","y","z","r"]:
			if typeof(p.get(coord)) not in [TYPE_FLOAT,TYPE_INT]: return false
	if not work.world.is_empty():
		var w:Dictionary=work.world
		if typeof(w.get("n")) not in [TYPE_INT,TYPE_FLOAT] or int(w.n) not in [32,64,128] or not w.get("tiles") is Array or w.tiles.size()!=int(w.n)*int(w.n): return false
		if not w.get("marks") is Array or w.marks.size()!=3 or not w.get("units") is Array: return false
	return true

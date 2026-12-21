extends RefCounted
## Only the reviewed catalogue bundled with the game is loaded. Save keys
## are numeric level IDs. Never assign an ID from its position in the file.
const PATH:="res://data/bridge_levels.json"
const VERSION:=1
const MAX_LEVELS:=64
static var _cache:Array=[]

static func all()->Array:
	if _cache.is_empty():
		_cache=decode(FileAccess.get_file_as_string(PATH))
		if _cache.is_empty():push_error("Invalid or missing bridge catalogue: "+PATH)
	return _cache.duplicate(true)

static func decode(text:String)->Array:
	var json:=JSON.new()
	if json.parse(text)!=OK:return []
	var source:Variant=json.data
	if not source is Dictionary or source.size()!=2 or not _integer(source.get("version"),VERSION,VERSION):return []
	var entries:Variant=source.get("levels")
	if not entries is Array or entries.size()<4 or entries.size()>MAX_LEVELS:return []
	var levels:=[]
	levels.resize(entries.size())
	for entry in entries:
		if not entry is Dictionary or not _integer(entry.get("id"),0,entries.size()-1):return []
		var id:=int(entry.id)
		if levels[id]!=null or not _valid(entry):return []
		# JSON numbers arrive as floats. Convert once before indexing slots.
		for field in ["id","n","budget","par","target"]:
			entry[field]=int(entry[field])
		for positions in [entry.piers,entry.anchors]:
			for i in positions.size():positions[i]=int(positions[i])
		levels[id]=entry
	return levels

static func _integer(value:Variant,low:int,high:int)->bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value>=low and value<=high and value==int(value)

static func _line(value:Variant,limit:int)->bool:
	return value is String and value.length()<=limit and not value.strip_edges().is_empty() and "\n" not in value and "\r" not in value

static func _positions(values:Variant,low:int,high:int)->bool:
	if not values is Array:return false
	for value in values:
		if not _integer(value,low,high):return false
		low=int(value)+1
	return true

static func _valid(entry:Dictionary)->bool:
	if entry.size()!=9 or not _line(entry.get("title"),8) or not _line(entry.get("tip"),64):return false
	if not _integer(entry.get("n"),2,12) or not _integer(entry.get("target"),1,39):return false
	var n:=int(entry.n)
	if not _positions(entry.get("piers"),1,n-1) or not _positions(entry.get("anchors"),0,n-1):return false
	var anchors:Array=entry.anchors
	if anchors.size()==1 or (anchors.is_empty() and entry.piers.is_empty()):return false
	# Full deck, all piers and one continuous chord joining the paired braces.
	var cost:int=n+entry.piers.size()+2*anchors.size()
	if not anchors.is_empty():cost+=int(anchors.back()-anchors.front())
	return _integer(entry.get("par"),cost,cost) and _integer(entry.get("budget"),cost+1,4*n-1+entry.piers.size())

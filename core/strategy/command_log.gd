extends RefCounted
## Human gestures and AI decisions enter the same tick-indexed log. Only
## executed orders survive in a replay, never selection, camera or drafts.
const LIMIT := 4
const MOVE := ["move", "attack_move", "guard", "escort", "retreat", "focus", "harvest", "deliver", "repair"]
const ACTIONS := ["build", "train", "cancel", "rally", "service", "skill"]
const FORMS := ["column", "line", "spread"]
const FORMS_TEXT := ["纵队", "横队", "分散"]
const CAPTIONS := {"move":"移动", "attack_move":"进攻", "guard":"防守", "escort":"护送",
	"retreat":"撤退", "focus":"集火", "harvest":"采集", "deliver":"运输", "repair":"抢修",
	"build":"建造", "train":"生产", "cancel":"取消", "rally":"集结", "service":"维修", "skill":"战法"}
var pending := []
var read_only := false
var _record := []
var _cursor := 0

static func order(side: int, action: String, ids: Array, target := -1, item := "", append := false, form := "column") -> Dictionary:
	return {"team":side, "action":action, "ids":ids.duplicate(), "target":target,
		"item":item, "append":append, "form":form}

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and absf(value)<1e9 and int(value)==value

# JSON numbers are floats. Validate before indexing any board, catalogue or army.
static func decode(data: Variant) -> Dictionary:
	if not data is Dictionary or not _number(data.get("team")) or int(data.team) not in [0,1]: return {}
	if not data.get("action") is String or (data.action not in MOVE and data.action not in ACTIONS): return {}
	if not data.get("item") is String or not data.get("append") is bool: return {}
	if not data.get("form") is String or data.form not in FORMS or not _number(data.get("target")): return {}
	if not data.get("ids") is Array or data.ids.size()>32: return {}
	var ids := []
	for id in data.ids:
		if not _number(id) or id<0 or int(id) in ids: return {}
		ids.append(int(id))
	return order(data.team, data.action, ids, data.target, data.item, data.append, data.form)

func begin(snapshot: Dictionary, replay: bool):
	pending.clear()
	_cursor=0
	read_only=replay
	_record=[]
	if not replay:
		snapshot.commands=_record
		return
	if not snapshot.get("commands") is Array: return
	var last := 1
	for row in snapshot.commands:
		if not row is Dictionary or not _number(row.get("tick")) or row.tick<last: continue
		var clean:=decode(row)
		if clean.is_empty(): continue
		last=int(row.tick)
		clean.tick=last
		_record.append(clean)

func undo() -> bool:
	if read_only or pending.is_empty(): return false
	pending.pop_back()
	return true

func submit(sim, request: Dictionary) -> String:
	if read_only: return "回放中只能观察"
	if sim.finished(): return "本局已结束"
	var clean:=decode(request)
	if clean.is_empty(): return "指令无效"
	if pending.size()>=64: return "请先执行已安排的指令"
	var reason:String=sim.validate_order(clean, pending)
	if reason.is_empty(): pending.append(clean)
	return reason

func advance(sim):
	if read_only:
		while _cursor<_record.size() and _record[_cursor].tick<=sim.ticks:
			var recorded:Dictionary=_record[_cursor]
			_cursor+=1
			if recorded.tick==sim.ticks and sim.validate_order(recorded,[]).is_empty():
				sim.execute_order(recorded)
		return
	for cmd in pending:
		# Recheck after earlier orders in the same tick, e.g. competing sites.
		var reason:String=sim.validate_order(cmd,[])
		if not reason.is_empty():
			if cmd.team==0: sim.note(reason)
			continue
		cmd.tick=sim.ticks
		sim.execute_order(cmd)
		_record.append(cmd)
	pending.clear()

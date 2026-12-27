extends RefCounted
## A fresh observer per round, including replays. Only read committed state
## at the end of a tick. No commands, RNG, pathfinding or profile writes.
const Lessons = preload("res://core/strategy/stratagems.gd")
const Classic = preload("res://core/simulation/campaign_sim.gd")
const Strategy = preload("res://core/strategy/strategy_sim.gd")
const Missions = Strategy.Front.Missions

var index := -1
var rts := false
var card:Dictionary
var task:Dictionary
var answer := -1
var times:Array[int] = []
var evidence:Array[String] = []
var needs := ""
var missed := ""
var cue := false
var hint := ""
var _sample := -1
var _prior_score := 0
var _used_at := -1
var _detours := {}
var _streak := 0
var _cargo := {}
var _chosen := {}
var _escort := {}
var _towers := 0
var _catches := 0
var _during := 0
var _clouds := 0

func _init(s):
	rts = s is Strategy
	if not (rts or s is Classic) or not s.board.has("battlefield"): return
	var id := int(s.board.battlefield)
	if id < 0 or id >= Lessons.BOOK.size() or s.mode != Missions.Fields.MODES[id]: return
	index = id
	card = Lessons.BOOK[id]
	task = Lessons.task(id, rts)
	if not rts: needs = _formation(s)

func _formation(s) -> String:
	# A child can remove the starting pieces. A solo round is still legal,
	# even when there are too few pieces for this optional exercise.
	var count := 0
	var defense:bool = s.mode == Classic.Modes.Id.DEFENSE
	for u in s.units:
		if u.team != 0: continue
		if defense and u.kind == 2: count += 1
		elif not defense and u.kind != 2 and u.speed > .01 and not u.path.is_empty(): count += 1
	var minimum := 2 if index in [0,1,2] else 1
	if count >= minimum: return ""
	var pieces := "座泡泡塔" if defense else "位能出发的蓝队伙伴"
	return "这次跟练需要 %d %s，现在有 %d。回到布阵补齐，或点「重置」。" % [minimum,pieces,count]

func complete() -> bool:
	return times.size() == 2

func _mark(tick:int, detail:String):
	times.append(tick)
	evidence.append(detail)

func observe(s):
	if index < 0 or not needs.is_empty() or not missed.is_empty() or s.ticks <= _sample: return
	# The first catch earns the seal. Keep counting through the last active
	# tick so the family can compare the entire six-second interval.
	if complete() and (index not in [2, 5] or s.ticks >= _used_at + Strategy.Front.SKILL_TICKS): return
	_sample = s.ticks
	# Evaluate a one-shot order against the state the child could see when
	# pressing the button. A new load or wave in this tick is too late.
	var action:int = s.front.used if rts else s.current_order()
	var issued := action >= 0 and _used_at < 0 and _sample > 0
	if issued: _used_at = _sample
	cue = false
	match index:
		0: _split(s)
		1, 4: _supply(s, action if issued else -1)
		2, 5: _defend(s, action if issued else -1)
		3: _summit(s, action if issued else -1)
	_prior_score = s.score[0]
	if complete() or not missed.is_empty(): cue = false

func _split(s):
	if rts:
		var flag:bool = s.owners[0] == 0
		var post:int = s.post_owners.find(0)
		var name:String = "北站" if post == 0 else "南站"
		if times.is_empty() and (flag or post >= 0):
			_mark(_sample, "中央旗变蓝" if flag else name + "变蓝")
		if flag and post >= 0: _mark(_sample, "中央旗和" + name + "都变蓝了")
		hint = "分队去中央旗和北站"
		if flag: hint = "旗已变蓝，再守住一座站"
		elif post >= 0: hint = name + "变蓝，再让旗变蓝"
		return
	var direct := -1
	var wing := -1
	for u in s.units:
		if u.team != 0 or u.kind == 2 or not u.active or u.path.is_empty(): continue
		# A change of preference at the flag is not evidence of a detour.
		# The unit has to cross the actual waypoint used by WorldSim.route.
		if u.preference in [1, 2] and not s.dispatch.moves.has(u.id):
			var turn:int = s.route_turn(u.preference)
			if u.path[u.index] == turn and not _detours.has(u.id):
				_detours[u.id] = true
				if times.is_empty():
					_mark(_sample, "%d 号经过%s转弯点" % [u.id + 1, Missions.ROUTES[u.preference]])
		if not u.hold or u.wait or u.repair: continue
		if _detours.has(u.id): wing = u.id
		elif u.preference == 0: direct = u.id
	if wing >= 0 and direct >= 0:
		_mark(_sample, "%d 号和 %d 号一起守旗" % [wing + 1, direct + 1])
	hint = "指挥调度，分一位走上路" if times.is_empty() else "等两路伙伴在旗边会合"

func _summit(s, action:int):
	if times.is_empty():
		if action == 0: _mark(_sample, "双方都是 0 分时鸣鼓")
		elif action == 1: missed = "这次用了冰晶，鸣鼓的机会留到下一局。"
		elif s.score[0] or s.score[1]: missed = "已经有人得分了。下一局试试在出发时鸣鼓。"
	if s.score[1] and _prior_score == 0 and missed.is_empty():
		missed = "两队同时得分了。" if s.score[0] else "红队先得了分。"
	if times.is_empty() or not missed.is_empty():
		hint = "派两人去中央，同时鸣鼓" if rts else "出发时点鸣鼓加速"
		return
	if _sample % 10 == 0:
		_streak = _streak + 1 if s.score[0] > _prior_score else 0
		if _streak == 3: _mark(_sample, "蓝队先得分，连续 3 秒加分")
	hint = "等蓝队先得分" if not s.score[0] else "蓝队连续得分 %d / 3 秒" % _streak

static func _loaded(u:Dictionary) -> bool:
	return u.team == 0 and u.active and u.kind != 2 and u.load and not u.get("ore", 0)

func _supply(s, action:int):
	var grain := index == 1
	var drum := (grain and not rts) or (not grain and rts)
	var need := 2 if grain else 1
	if drum and action >= 0:
		if action != 0: missed = "这次用了冰晶，下一局试试给返程的伙伴鸣鼓。"
		elif _cargo.size() < need:
			missed = "鸣鼓时有 %d 位伙伴带粮，还需要 %d 位。" % [_cargo.size(), need - _cargo.size()] if grain else "鸣鼓时还没有伙伴装好水。"
		else:
			_chosen = _cargo.duplicate()
			_mark(_sample, "%d 人带粮时鸣鼓" % _chosen.size() if grain else "带水返程时鸣鼓")
	if not grain and not rts:
		# 'home' is a live assignment, not a pending command in the snapshot.
		for id in _cargo:
			if s.dispatch.moves.get(id, {}).get("action") == "home":
				_chosen[id] = _cargo[id]
				if times.is_empty(): _mark(_sample, "%d 号带水接到回营令" % [id + 1])
			else:
				_chosen.erase(id)
	# An interrupted batch cannot be replaced by a later delivery, nor by
	# another unit's point. A fresh escort or return order may qualify again.
	for id in _chosen.keys():
		var u:Dictionary = s.units[id]
		if u.delivered > _chosen[id]:
			_mark(_sample, "%d 号送回了这%s" % [id + 1, "袋粮" if grain else "壶水"])
			return
		if not _loaded(u): _chosen.erase(id)
	if drum and not times.is_empty() and _chosen.is_empty():
		missed = "这次加速的伙伴没能带回原来那一批。"
	_cargo.clear()
	for u in s.units:
		if _loaded(u): _cargo[u.id] = u.delivered
	if grain and rts:
		_guard(s)
		hint = "选轻车，护送运输车" if _chosen.is_empty() else "已护送，等这批粮到家"
	elif drum:
		cue = _cargo.size() >= need and _used_at < 0
		hint = "带粮 %d 人，等两人再鸣鼓" % _cargo.size() if grain else "等运输车装好水"
		if cue: hint = "已有 %d 人带粮，现在鸣鼓" % _cargo.size() if grain else "水已装好，点战法鸣鼓"
		if _used_at >= 0: hint = "已鸣鼓，观察返程"
	else:
		cue = not _cargo.is_empty() and _chosen.is_empty()
		hint = "等伙伴取水"
		if cue: hint = "调度 %d 号，点返回蓝营" % (int(_cargo.keys()[0]) + 1)
		elif not _chosen.is_empty(): hint = "等伙伴送水到家"

func _guard(s):
	var near := {}
	for u in s.units:
		var target := Strategy.Duties.escorted_cargo(s, u)
		if target < 0: continue
		var v:Dictionary = s.units[target]
		# Count a guarded load once per tick even with multiple companions.
		near[v.id] = int(_escort.get(v.id, 0)) + 1
		if near[v.id] >= 10:
			_chosen[v.id] = v.delivered
			if times.is_empty(): _mark(_sample, "%d 号带粮，有人护送满 1 秒" % v.serial)
	_escort = near

func _defend(s, action:int):
	var chain := index == 2
	if action >= 0:
		if chain:
			if action != 0: missed = "本局用了冰晶。试试让两座塔一起连发。"
			elif _towers < 2: missed = "连发前只有 %d 座塔就位。先等两座塔都能工作。" % _towers
		else:
			if action != 1: missed = "本局发动了连发。下次留住冰晶，等云团靠近。"
			elif _clouds < 3: missed = "减速时路上有 %d 只云团。等至少 3 只再试。" % _clouds
			else: _mark(_sample, "路上有 %d 只云团时减速" % _clouds)
	var towers := []
	var clouds := []
	var caught := 0
	for u in s.units:
		if u.kind == 4 and u.active and u.wait == 0: clouds.append(u)
		if u.team != 0 or u.kind != 2 or (rts and u.design != "tower"): continue
		caught += u.delivered
		if u.active and not u.repair and not u.offline and not u.get("left", 0): towers.append(u)
	_towers = towers.size()
	_clouds = clouds.size()
	if not chain: caught = s.score[0]
	if chain and _towers >= 2 and times.is_empty(): _mark(_sample, "%d 座塔就位" % _towers)
	if _used_at >= 0 and missed.is_empty():
		_during += caught - _catches
		if caught > _catches:
			var detail := ("连发期间塔" if chain else "减速期间") + "共拦了 %d 只" % _during
			if complete(): evidence[1] = detail
			else: _mark(_sample, detail)
		elif not complete() and _sample - _used_at + 1 >= Strategy.Front.SKILL_TICKS:
			missed = "6 秒过去了，塔还没拦到云团。" if chain else "减速的 6 秒里没拦到云团。"
	cue = _used_at < 0 and (_towers >= 2 if chain else _clouds >= 3) and _in_reach(s, towers, clouds)
	_catches = caught
	if chain:
		hint = "先在路旁准备两座塔" if _towers < 2 else "塔已就位，等云团靠近"
		if cue: hint = "云团已到塔边，试试全塔连发"
	else:
		hint = "先在蓝营前方建塔" if not _towers else "路上 %d 只，等一群靠近塔" % _clouds
		if cue: hint = "路上 %d 只，试试冰晶减速" % _clouds
	if _used_at >= 0: hint = "观察这 6 秒能否拦到云团"

func _in_reach(s, towers:Array, clouds:Array) -> bool:
	# Observe after movement and before the next targeting pass. Waiting
	# until the first interception can leave a long gap on a wide river.
	for tower in towers:
		# Leave a square of approach for a child to see the slowed cloud
		# move. Being nearby is a prompt, never proof of an interception.
		var reach := Strategy.Fire.reach(tower) if rts else sqrt(Classic.TOWER_RANGE_SQUARED)
		var radius_sq := (reach + 1.0) * (reach + 1.0)
		for cloud in clouds:
			if tower.pos.distance_squared_to(cloud.pos) > radius_sq: continue
			if not rts or s.grid.clear_shot(tower.pos, cloud.pos): return true
	return false

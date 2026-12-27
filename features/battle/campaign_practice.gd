extends RefCounted
## Optional teaching aids. Only this UI layer may pause or award a seal.
## A replay can display the same two pieces of evidence, never earn a seal.
const UI = preload("res://shared/ui/ui.gd")
const Challenge = preload("res://core/strategy/campaign_challenge.gd")
const Lessons = Challenge.Lessons
const READING := 4
const MISSION := 5
const STORE := "campaign_seals"
var prior_reading := ""
var _banner:Button
var _prompted := false
var _tone := ""

func active() -> bool:
	return is_instance_valid(_banner) and _banner.is_inside_tree() and not _banner.is_queued_for_deletion()

func reset():
	prior_reading = ""
	_hide_hints()

func _hide_hints():
	if active():
		_banner.hide()
		_banner.queue_free()
	_banner = null
	_prompted = false
	_tone = ""

static func entry(host, index:int, rts:bool) -> String:
	var known := Lessons.earned(host.progress(STORE), index, rts)
	return ("已集印" if known else "兵法课") + "  ·  " + Lessons.BOOK[index].name

static func report(p, col:Control):
	var q:Challenge = p.study.watch.challenge
	if q.index < 0: return
	var status := "实战任务  %d / 2" % q.times.size()
	if q.complete(): status = "任务完成" if p.replaying else "已获兵法印"
	var text := "%s    ·    %s    ›" % [q.card.name, status]
	var link:Button = p._button(col,text,p.study.open.bind(p,MISSION),"soft",0,50,18)
	link.name = "LessonReport"
	link.tooltip_text = "兵法复盘"

func toggle(p, opening:bool):
	if active():
		# The comparison belongs to the two runs, independent of coaching.
		_hide_hints()
		return
	var q:Challenge = p.study.watch.challenge
	if p.replaying or p.sim.finished() or q.index < 0: return
	if q.rts: p.guide.reset()
	_banner = p._button(p.hud,"",p.study.open.bind(p,MISSION),"dark",372,54,17)
	_banner.name = "PracticeCue"
	_banner.tooltip_text = "跟练提示"
	_banner.anchor_left = .5
	_banner.anchor_right = .5
	_banner.offset_left = -166 if q.rts else -206
	_banner.offset_right = 206
	_banner.offset_top = 19 if q.rts else 96
	_banner.offset_bottom = _banner.offset_top + 54
	_banner.add_theme_font_override("font", UI.BOLD)
	# Allow formation, building and escort orders at time zero. For lessons
	# about cargo or approaching clouds, the natural first action is to watch.
	if opening and (q.index in [0,3] or (q.rts and q.index != 4)):
		if p.playing: p._toggle_pause()
		p.host.toast("开局已暂停，先安排队伍，准备好再点「继续」。")
	if q.cue: _pause_for_choice(p)
	refresh(p)

func after_step(p):
	if p.replaying or p.tab != "campaign": return
	var q:Challenge = p.study.watch.challenge
	if q.index < 0: return
	if q.complete() and q.times[1] == p.sim.ticks:
		var book:Dictionary = p.host.progress(STORE)
		if not Lessons.earned(book, q.index, q.rts):
			book[Lessons.key(q.index,q.rts)] = true
			p.host.save_progress(STORE, book)
			p.host.toast("获得兵法印   " + q.card.name + "    ·    战报里可以回看这两步")
	if active() and q.cue and not _prompted and not p.sim.finished():
		_pause_for_choice(p)

func _pause_for_choice(p):
	_prompted = true
	if p.playing: p._toggle_pause()
	p.host.toast("跟练暂停了。看看场上发生了什么，选好指令再继续。")

static func _planned(p, q:Challenge) -> bool:
	if q.rts:
		for order in p.sim.logbook.pending:
			match int(q.index):
				0:
					if order.action == "move" and p.sim.logbook.pending.size() >= 2: return true
				1:
					if order.action == "escort": return true
				_:
					if order.action == "skill": return true
		return false
	if q.index in [0,4]:
		for u in p.sim.units:
			if u.team == 0 and not p.sim.dispatch.pending(u.id,false).is_empty(): return true
	return p.sim.snap.get("order",{}).get("tick",0) > p.sim.ticks

func refresh(p):
	if not active(): return
	var q:Challenge = p.study.watch.challenge
	var tone := "dark"
	var msg := q.hint
	if q.complete():
		tone = "primary"
		msg = q.card.name + "已完成，点这里回看"
	elif not q.missed.is_empty():
		msg = "这次错过了，点这里找原因"
	elif not p.playing and _planned(p,q):
		msg = "已安排，点继续看结果"
	elif q.cue: tone = "orange"
	if tone != _tone:
		_tone = tone
		UI.skin(_banner,tone,17)
	_banner.text = "%d/2   %s  ›" % [q.times.size(),msg]

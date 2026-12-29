extends SceneTree
## Drive every mission with the same orders available from the tablet.
## No speed/health adjustments, spawned helpers or score edits in these runs.
const S = preload("res://core/strategy/strategy_sim.gd")
const C = S.Front.Missions
const Arena = preload("res://core/strategy/strategy_map.gd")
const Classic = preload("res://core/simulation/campaign_sim.gd")
const Study = preload("res://core/strategy/field_study.gd")
const Challenge = Study.Challenge
const Lessons = Challenge.Lessons
var checks := 0
var errors := 0

func check(ok:bool, message:String):
	checks += 1
	if not ok:
		errors += 1
		push_error(message)

func classic(i:int, n := 32) -> Classic:
	var teams := [C.standard(false), C.standard(true)]
	for t in teams:
		t.stats = S.R.Physics.analyze(t.parts)
		t.rules = S.R.VM.evaluate(t.program)
	var s := Classic.new()
	s.start({"map":C.create(i,n), "teams":teams, "rules":C.scenario(i,n), "seed":4729+i, "integrity":1})
	return s

func strategy(i:int, n:=32, level:=0) -> S:
	var s := S.new()
	s.start(S.snapshot(Arena.make(C.Fields.create(i,n)).map, level))
	return s

func _order(s, name:String, units:Array, at:int):
	check(s.issue(name, units, at).is_empty(), "Accept " + name)

func _setup(s, i:int):
	if s is Classic:
		if i == 0: check(s.dispatch.submit(s,[1],"route",1).is_empty(), "Assign one upper route")
		if i == 3: check(s.issue(0), "Drum before scoring")
		return
	match i:
		0:
			_order(s, "move", [4], s.board.marks[2])
			_order(s, "move", [3], s.board.posts[0])
		1: _order(s, "escort", [4], 3)
		2, 5:
			for j in 2:
				var built := false
				var site:int = s.board.marks[0] + 4 + (s.n if not j else -s.n)
				for cell in s.grid.around(site, 6):
					if s.issue("build",[1+j],cell,"tower").is_empty():
						built = true
						break
				check(built, "Two real sites at the road near blue camp")
		3:
			_order(s,"move",[3,4],s.board.marks[2])
			_order(s,"skill",[],0)

func _respond(s, q:Challenge):
	var skill := 1 if q.index == 5 else 0
	if q.rts: _order(s, "skill", [], skill)
	elif q.index == 4:
		var id := int(q._cargo.keys()[0])
		check(s.dispatch.submit(s,[id],"home").is_empty(), "Water on board")
	else: check(s.issue(skill), "Use one skill")

func _replay(s, q:Challenge):
	var replay:Variant
	if q.rts:
		replay = S.new()
		replay.start(JSON.parse_string(JSON.stringify(s.snap)), true)
	else:
		replay = Classic.new()
		replay.start(s.snap.duplicate(true))
	var other := Challenge.new(replay)
	other.observe(replay)
	check(not other.complete() and other._used_at == -1, "Do not read future orders at replay start")
	for tick in s.ticks:
		replay.step()
		other.observe(replay)
	check(other.times == q.times and other.evidence == q.evidence, "Same moments in replay " + s.board.name)
	check(replay.events == s.events and replay.score == s.score, "Observer never drives play")

func _exercise(i:int, n:int, level:int):
	var s:Variant = strategy(i,n,level) if level >= 0 else classic(i,n)
	var label := "%s %d level %d" % [s.board.name,n,level]
	var w := Study.new()
	w.begin(s)
	var q := w.challenge
	check(q.index == i and q.rts == (level >= 0) and not q.complete(), label)
	check(q.task.steps.size() == 2 and q.task.plan != "" and q.task.how != "" and q.task.learn != "" and q.task.retry != "", label)
	_setup(s,i)
	for t in 1200:
		if q.cue: _respond(s,q)
		s.step()
		w.observe(s)
		q.observe(s) # A repeat read does not extend a one-second escort.
		if s.finished() or not q.missed.is_empty(): break
		if q.complete() and (i not in [2,5] or s.ticks >= q._used_at + 70): break
	check(q.complete(), label + " " + q.missed)
	if not q.complete(): return
	check(q.times[0] <= q.times[1] and q.times[1] <= s.ticks and q.evidence.size() == 2, label + " evidence")
	if i in [2,5]:
		check(q.times[1] >= q._used_at and q.times[1] < q._used_at + S.Front.SKILL_TICKS, "Catch inside window")
		check(q._during >= 1, "At least one real catch")
	if level < 1: _replay(s,q)

func _no_free_seals():
	for i in 6:
		var s := classic(i)
		var q := Challenge.new(s)
		q.observe(s)
		q.answer = q.card.answer
		while not s.finished():
			s.step()
			q.observe(s)
		check(not q.complete(), "No automatic seal for a right answer or a win " + s.board.name)
	for i in [1,2,3,5]:
		var s := classic(i)
		var q := Challenge.new(s)
		q.observe(s)
		check(s.issue(1 if i in [3,5] else 0), "Wrong timing or choice")
		for t in 300:
			s.step()
			q.observe(s)
		check(not q.missed.is_empty() and not q.complete(), "Explain a missed opportunity " + s.board.name)
	var game := strategy(4)
	var attempt := Challenge.new(game)
	attempt.observe(game)
	_order(game, "skill", [], 0)
	check(attempt.times.is_empty(), "Draft skills do not count")
	game.logbook.pending.clear()
	for t in 200:
		game.step()
		attempt.observe(game)
	check(attempt.times.is_empty() and attempt.missed.is_empty() and game.score[0] > 0, "Cancelled skill, ordinary delivery")
	var river := classic(4)
	var water := Challenge.new(river)
	water.observe(river)
	while not water.cue and not river.finished():
		river.step()
		water.observe(river)
	_respond(river, water)
	river.step()
	water.observe(river)
	check(river.dispatch.submit(river,[0],"resume").is_empty(), "Cancel the return before arrival")
	for t in 160:
		river.step()
		water.observe(river)
	check(river.score[0] > 0 and water.times.size() == 1, "Other deliveries or a cancelled order do not finish the task")

func _escort_boundary():
	var s := strategy(1)
	var q := Challenge.new(s)
	q.observe(s)
	_order(s,"escort",[4],3)
	# The same batch must have a continuous escort, with no double counting.
	while not s.units[3].load and s.ticks < 150:
		s.step()
		q.observe(s)
	check(s.units[3].load, "Truck picked up food")
	for j in 5:
		s.step()
		q.observe(s)
		q.observe(s)
	_order(s,"guard",[4],-1)
	s.step()
	q.observe(s)
	for t in 90:
		s.step()
		q.observe(s)
	check(s.score[0] > 0 and q.times.is_empty(), "A short or interrupted escort is insufficient")

func _book():
	check(Lessons.BOOK.size() == C.MISSIONS.size(), "All six campaigns have a lesson")
	var seen := []
	for card in Lessons.BOOK:
		check(card.number not in seen and card.number >= 1 and card.number <= 36, "Different stratagem")
		seen.append(card.number)
		for key in ["title","chapter","quote","plain","name","meaning","story","ask","why","reflect"]:
			check(not card[key].is_empty(), key)
		check(card.options.size() == 2 and card.answer in [0,1], "A choice with feedback")
	var book := {"classic/2":true,"rts/2":1,"rts/1":"bad","rts/-1":true}
	check(Lessons.count(book,false) == 1 and Lessons.count(book,true) == 0, "Read only valid earned stamps")
	var plain := S.new()
	plain.start(S.snapshot(Arena.make(Arena.World.create_map(32,true)).map,0))
	check(Challenge.new(plain).index == -1, "A custom board has no campaign lesson")

func _initialize():
	_book()
	_no_free_seals()
	_escort_boundary()
	for level in range(-1,3):
		for size in [32,64,128]:
			for chapter in C.MISSIONS.size(): _exercise(chapter,size,level)
	print("Campaign lessons and replays: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

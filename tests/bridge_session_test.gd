extends SceneTree
## No scene or filesystem state needed. Exercise the same time steps as the UI.
const Session=preload("res://features/bridge/bridge_session.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
var checks:=0
var errors:=0

func check(value:bool,message:String):
	checks+=1
	if not value:
		errors+=1
		push_error("Bridge session: "+message)

func _initialize():
	_build()
	_clock()
	_scoring()
	_storage()
	for i in Rules.levels().size():
		_level(i)
	print("Bridge session: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _build():
	var s:=Session.new()
	s.setup(0)
	var starter:=s.parts.duplicate()
	check(s.gap()==1 and s.recommendation()==1,"First hint completes the road")
	check(not s.start(false) and not s.start(true) and s.phase=="build","Do not drive across a gap")
	check(not s.toggle(-1) and not s.toggle(s.slots.size()),"Outside the board")
	check(not s.replace([0,0]) and not s.replace([1.5]) and not s.replace(starter),"No history for malformed or identical edits")
	check(s.undo_stack.is_empty() and s.parts==starter,"Rejected changes are side-effect free")
	var full:=range(s.level.budget)
	check(s.replace(full) and s.parts==full,"Exact budget allowed")
	full.clear()
	check(s.parts.size()==s.level.budget,"A caller cannot alter the active design by reference")
	check(not s.toggle(s.level.budget) and s.undo_stack.size()==1,"Out-of-budget placement not recorded")
	check(s.recommendation() in s.parts,"At budget, suggest reclaiming a spare part")
	s.undo()
	check(s.parts==starter,"Undo returns to prior draft")
	s.undo(true)
	check(s.parts.size()==s.level.budget,"Redo restores a full draft")
	s.undo()
	check(s.toggle(1) and s.redo_stack.is_empty(),"New edit cancels the redo branch")
	for i in Session.HISTORY+6:s.toggle(0)
	check(s.undo_stack.size()==Session.HISTORY,"History bounded")
	check(s.replace([]) and s.gap()==0,"Clear is allowed")
	s.undo()
	check(s.gap()==-1,"Clear can be undone")

func _clock():
	var s:=Session.new()
	s.setup(0)
	var design:=Rules.solution(s.level)
	s.replace(design)
	var before:=s.save_data()
	check(s.start(false) and s.phase=="run" and s.report.ok,"Ready to test a passing design")
	s.advance(.2)
	var x:float=s.frame.x
	var elapsed:float=s.progress
	check(elapsed>0 and elapsed<1 and s.passed==0 and s.record.peak==0,"No award before the actual crossing")
	check(not s.start(true) and not s.toggle(0),"Cannot mutate the running simulation")
	s.undo()
	check(s.parts==design,"Undo blocked while moving")
	s.paused=true
	s.advance(100.0)
	check(s.phase=="run" and s.frame.x==x and s.progress==elapsed,"Pause freezes the truck")
	s.paused=false
	s.speed=4
	s.advance(.2)
	check(is_equal_approx(s.progress,5*elapsed) and s.frame.x>x,"Fast-forward scales the same clock")
	s.edit()
	check(s.phase=="build" and s.save_data()==before and s.report.is_empty(),"Stopping a run retains draft and grants no record")
	s.advance(1.0)
	check(s.passed==0 and s.progress==0.0,"Build phase ignores leftover ticks")
	s.replace(range(s.level.n))
	check(s.start(false) and s.report.frames.front().ok and s.report.frames.back().ok and not s.report.ok,"Unsafe middle on an otherwise passable route")
	s.speed=4
	s.advance(100.0)
	check(s.phase=="result" and s.passed==0 and s.record.peak==0,"A single long tick cannot bypass an unsafe intermediate sample")
	check(s.frame.peak>1 and s.frame.weak in s.parts,"Failure points at an installed, overloaded part")
	s.edit()
	check(s.parts==range(s.level.n),"Failed design remains editable")

func _scoring():
	var s:=Session.new()
	s.setup(0)
	var cheap:=Rules.solution(s.level)
	var heavy:=cheap+[4]
	check(s.replace(heavy) and s.frame.effective<heavy.size(),"Loose parts consume budget but add no strength")
	s.selected=1
	s.start(false)
	s.advance(10)
	check(s.passed==1 and s.record.fewest==0 and Session.stars(s.record,s.level)==1,"A small load gives a crossing star, not target credit")
	s.edit()
	s.selected=s.level.target
	s.start(false)
	s.advance(10)
	check(s.record.fewest==heavy.size() and Session.stars(s.record,s.level)==2,"Over-par target crossing gives two stars")
	s.edit()
	s.selected=s.level.target+1
	s.start(false)
	s.advance(10)
	check(s.record.peak==s.level.target+1,"A heavier successful crossing raises the load record")
	s.edit()
	s.replace(cheap)
	s.selected=s.level.target
	s.start(false)
	s.advance(10)
	check(s.record.strongest==heavy and s.record.lightest==cheap and Session.stars(s.record,s.level)==3,"Highest load and fewest pieces can belong to different designs")
	s.edit()
	s.selected=s.level.target+1
	s.start(false)
	s.advance(10)
	check(s.record.strongest==cheap,"Break load ties in favor of fewer pieces")
	var earned:=s.record.duplicate(true)
	s.edit()
	s.selected=Session.MAX_LOAD
	s.start(false)
	s.advance(10)
	check(s.passed==0 and not s.report.ok and s.record==earned,"Overload never replaces an earned record")

func _storage():
	var s:=Session.new()
	s.setup(0)
	var defaults:=s.save_data()
	check(Session.stars(defaults,s.level)==0,"Fresh family record")
	for malformed in [null,"6",true,-1,2.5,Session.MAX_LOAD+1]:
		check(Session.stars({"peak":malformed,"fewest":s.level.par},s.level)==0,"Invalid raw load cannot award stars before setup")
	check(Session.stars({"peak":s.level.target,"fewest":1},s.level)==2,"Impossible part count cannot award the efficiency star")
	for bad in [null,{},[null],[true],[1,1],[1.25],[-1],[16],range(8)]:
		s.setup(0,{"parts":bad,"lightest":bad,"strongest":bad,"selected":"4","peak":-1,"fewest":100})
		check(s.save_data()==defaults,"Invalid stored arrays and record fields revert to valid defaults")
	s.setup(0,{"parts":[],"selected":0,"peak":41,"fewest":1})
	check(s.parts.is_empty() and s.selected==s.level.target and s.record.peak==0 and s.record.fewest==0,"Empty draft persists and out-of-bounds counters reset")
	s.setup(0)
	s.replace(Rules.solution(s.level))
	s.start(false)
	s.advance(10)
	var saved:=s.save_data()
	var expected:=saved.duplicate(true)
	saved.parts.clear()
	saved.strongest.clear()
	check(s.save_data()==expected,"Export returns independent design snapshots")
	var round_trip:Dictionary=JSON.parse_string(JSON.stringify(expected))
	s.setup(0,round_trip)
	round_trip.lightest.clear()
	check(s.save_data()==expected and s.parts[0] is int,"JSON number normalization, isolated records")
	check(s.phase=="build" and s.undo_stack.is_empty() and s.redo_stack.is_empty() and s.passed==0,"Reload restores a draft, not an active test")

func _level(i:int):
	var s:=Session.new()
	s.setup(i)
	var level:=s.level
	var solution:=Rules.solution(level)
	# Start with a wasteful full budget; each hint must make forward progress.
	s.replace(range(level.budget))
	for step in 2*level.budget:
		var id:=s.recommendation()
		if id<0:break
		if not s.toggle(id):break
	check(s.recommendation()==-1 and s.parts.size()==solution.size() and solution.all(func(id):return id in s.parts),"Guidance reaches a valid design without exceeding the limit")
	check(s.start(false) and s.report.ok,"Recommended solution passes "+level.title)
	s.advance(20.0)
	check(s.phase=="result" and s.passed==level.target and s.record.fewest<=level.par and Session.stars(s.record,level)==3,"All levels permit a three-star crossing")
	var projected:=0
	for load_value in range(1,Session.MAX_LOAD+1):
		if not Rules.scan(level,solution,load_value).ok:break
		projected=load_value
	s.setup(i,{"parts":solution})
	check(s.start(true) and s.tested==1,"Progressive mode always begins with the lightest load")
	var seen:=[]
	for tick in 5000:
		if s.phase!="run":break
		if seen.is_empty() or seen.back()!=s.tested:seen.append(s.tested)
		s.advance(.06)
	check(s.phase=="result" and seen==range(1,mini(projected+1,Session.MAX_LOAD)+1),"No skipped weights in progressive mode")
	check(s.passed==projected and s.record.peak==projected and s.record.strongest==solution,"Stop at the first overload and keep the last completed crossing")
	check(s.record.fewest==solution.size() and s.record.lightest==solution,"Progressive run can earn a material-efficiency record")

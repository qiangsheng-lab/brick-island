extends RefCounted
## One editable bridge. The animation replays the same load cases used for scoring.
const Rules=preload("res://features/bridge/bridge_rules.gd")
const MAX_LOAD=40
const HISTORY=50
var index:int
var level:Dictionary
var slots:Array
var parts:Array
var record:Dictionary
var selected:int
var phase:="build"
var undo_stack:=[]
var redo_stack:=[]
var report:Dictionary={}
var frame:Dictionary={}
var tested:=0
var passed:=0
var progressive:=false
var paused:=false
var speed:=1
var progress:=0.0
var _time:=0.0
var _cursor:=0
var _model:Dictionary={}
var _delay:=0.0

static func number(v:Variant,lo:int,hi:int,fallback:int)->int:
	if typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=lo and v<=hi and int(v)==v:return int(v)
	return fallback

static func clean(raw:Variant,total:int,limit:int,fallback:Array)->Array:
	if not raw is Array or raw.size()>limit:return fallback.duplicate()
	var parsed:=[]
	for value in raw:
		var id:=number(value,0,total-1,-1)
		if id<0 or id in parsed:return fallback.duplicate()
		parsed.append(id)
	return parsed

static func stars(saved:Dictionary,lv:Dictionary)->int:
	var record_load:=number(saved.get("peak"),1,MAX_LOAD,0)
	if record_load<1:return 0
	if record_load<lv.target:return 1
	return 3 if number(saved.get("fewest"),lv.n,lv.par,0)>0 else 2

func setup(id:int,saved:Dictionary={}):
	index=id
	level=Rules.levels()[index]
	slots=Rules.slots(level)
	var starter:=range(level.n)
	if index==0:starter.erase(1)
	parts=clean(saved.get("parts"),slots.size(),level.budget,starter)
	selected=number(saved.get("selected"),1,MAX_LOAD,level.target)
	record={"peak":number(saved.get("peak"),0,MAX_LOAD,0),"fewest":number(saved.get("fewest"),level.n,level.budget,0)}
	for key in ["strongest","lightest"]:
		record[key]=clean(saved.get(key),slots.size(),level.budget,[])
	undo_stack=[]
	redo_stack=[]
	edit()

func save_data()->Dictionary:
	var data:=record.duplicate(true)
	data.parts=parts.duplicate()
	data.selected=selected
	return data

func gap()->int:
	for i in level.n:
		if i not in parts:return i
	return -1

func edit():
	phase="build"
	_model={}
	paused=false
	report={}
	passed=0
	tested=0
	progress=0
	progressive=false
	frame=Rules.analyze(level,parts,0.0,level.n*.5)

func replace(next:Array)->bool:
	if phase!="build" or next==parts or next.size()>level.budget:return false
	if clean(next,slots.size(),level.budget,[-1])!=next:return false
	undo_stack.append(parts.duplicate())
	if undo_stack.size()>HISTORY:undo_stack.pop_front()
	redo_stack.clear()
	parts=next.duplicate()
	edit()
	return true

func toggle(i:int)->bool:
	if i<0 or i>=slots.size():return false
	var next:=parts.duplicate()
	if i in next:next.erase(i)
	else:next.append(i)
	return replace(next)

func undo(redo:=false):
	var source:=redo_stack if redo else undo_stack
	var sink:=undo_stack if redo else redo_stack
	if phase!="build" or source.is_empty():return
	sink.append(parts.duplicate())
	parts=source.pop_back()
	edit()

func recommendation()->int:
	if gap()>=0 and parts.size()<level.budget:return gap()
	var design:=Rules.solution(level)
	var missing:=-1
	for id in design:
		if id not in parts:
			missing=id
			break
	if parts.size()>=level.budget or missing<0:
		for id in parts:
			if id not in design:return id
	return missing

func start(auto_load:bool)->bool:
	if phase!="build" or gap()>=0:return false
	phase="run"
	paused=false
	progressive=auto_load
	passed=0
	speed=2 if auto_load else 1
	_test(1 if auto_load else selected)
	return phase=="run"

func _test(weight:int):
	tested=weight
	_model=Rules.prepare(level,parts,weight)
	report=Rules.sweep(_model)
	if report.get("frames",[]).is_empty():
		edit()
		return
	_time=0.0
	_cursor=0
	_delay=0.0
	progress=0.0
	frame=report.frames[0]

func _success():
	passed=tested
	if passed>record.peak or (passed==record.peak and parts.size()<record.strongest.size()):
		record.peak=passed
		record.strongest=parts.duplicate()
	if passed>=level.target and (not record.fewest or parts.size()<record.fewest):
		record.fewest=parts.size()
		record.lightest=parts.duplicate()

func _finish():
	phase="result"
	frame=report
	progress=1.0

func advance(delta:float):
	if paused or phase!="run":return
	var dt:=delta*speed
	if _delay>0.0:
		_delay-=dt
		if _delay<=0.0:_test(tested+1)
		return
	var frames:Array=report.frames
	_time+=dt
	progress=clampf(_time/(2.55+level.n*.36),0,1)
	var x:=lerpf(frames[0].x,frames.back().x,progress)
	# Never skip an unsafe load case, even with fast-forward or a slow tablet.
	while _cursor<frames.size() and frames[_cursor].x<=x:
		if not frames[_cursor].ok:
			_finish()
			return
		_cursor+=1
	if progress>=1.0 or _cursor>=frames.size():
		if report.ok:_success()
		if report.ok and progressive and tested<MAX_LOAD:
			frame=frames.back()
			_delay=.48
		else:_finish()
		return
	# The governing part can change between samples. Re-evaluate at the
	# visible wheel positions so every arrow and the gauge use one load case.
	frame=Rules.at(_model,x)
	if not frame.ok:_finish()

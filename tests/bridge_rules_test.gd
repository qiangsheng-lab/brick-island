extends SceneTree
const Rules=preload("res://features/bridge/bridge_rules.gd")
var checks:=0
var errors:=0

func check(condition:bool,why:String):
	checks+=1
	if not condition:
		errors+=1
		push_error("Bridge: "+why)

func _initialize():
	var levels:=Rules.levels()
	check(levels.size()>=4,"original levels retained")
	if levels.size()<4:
		quit(1)
		return
	for level in levels:
		_level(level)
	_structure(levels)
	_validation(levels)
	print("Bridge rules: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _level(level:Dictionary):
	var n:int=level.n
	var reference:=Rules.solution(level)
	var slots:=Rules.slots(level)
	var all:=range(n)
	check(slots.size()==4*n-1+level.piers.size(),"slot count")
	check(slots[0].kind=="deck" and slots[n].kind=="brace" and slots[3*n].kind=="beam","slot order")
	for i in n:
		check(slots[n+2*i].b==slots[n+2*i+1].a,"shared lower V joint")
	for i in level.piers.size():
		var pier:Dictionary=slots[4*n-1+i]
		check(pier.kind=="pier" and pier.a==Vector2(level.piers[i],0) and pier.b==Vector2(level.piers[i],1.7),"pier position")
	check(reference.size()<=level.par and level.par<level.budget,"reference cost leaves room")
	var bare:=Rules.scan(level,all,level.target)
	var start:=Time.get_ticks_usec()
	var sol:=Rules.scan(level,reference,level.target)
	var us:=Time.get_ticks_usec()-start
	print(level.title," n ",n," slots ",reference," target ",level.target," bare ",bare.peak," improved ",sol.peak," scan ",us," us")
	check(not bare.ok and bare.reason in ["overload","deflection"],"unsupported deck fails")
	check(sol.ok and sol.reason=="ok" and sol.peak<bare.peak,"example passes")
	check(sol.effective==level.par and sol.weak in reference,"active members and weak location")
	check(sol.stress.size()==slots.size() and sol.dy.size()==n*2+1,"display vectors")
	check(not Rules.scan(level,reference,40).ok,"extreme overload")
	check(Rules.scan(level,reference,level.target+1).peak>sol.peak,"more load changes result")
	check(is_equal_approx(sol.frames.front().x,-.32) and is_equal_approx(sol.frames.back().x,n+.32),"whole truck crosses both banks")
	var last:float=-.5
	var seen:=false
	for f in sol.frames:
		check(f.x>last and f.x-last<=.25,"ordered samples")
		last=f.x
		check(f.ok and f.weak in reference and f.peak<=sol.peak and is_equal_approx(f.peak,f.stress.max()),"peak envelope")
		check(is_zero_approx(f.dy[0]) and is_zero_approx(f.dy[n]),"both banks stay fixed")
		if is_equal_approx(f.x,sol.x): seen=true
		for i in slots.size():
			if i not in reference and f.stress[i]!=0.0: check(false,"uninstalled slot carries force")
	check(seen,"worst point included")
	check(is_equal_approx(sol.peak,Rules.analyze(level,reference,level.target,sol.x).peak),"same result on demand")
	var symmetric_piers:bool=level.piers.all(func(x):return n-x in level.piers)
	var symmetric_anchors:bool=level.anchors.all(func(x):return n-1-x in level.anchors)
	if symmetric_piers and symmetric_anchors:
		var reflected:=Rules.analyze(level,reference,level.target,n-sol.x)
		check(is_equal_approx(reflected.peak,sol.peak),"symmetric designs")
		for i in n+1:
			check(is_equal_approx(sol.dy[i],reflected.dy[n-i]),"symmetric deflection")
	for i in range(n*9):
		var test:=Rules.analyze(level,reference,level.target,i/9.0)
		check(test.peak<=sol.peak+1e-8,"intermediate positions stay below envelope")
	var shuffled:=reference.duplicate()
	shuffled.reverse()
	check(Rules.scan(level,shuffled,level.target)==sol,"assembly order does not matter")
	var copy:Array=sol.frames[0].dy.duplicate()
	sol.dy[1]=100.0
	check(sol.frames[0].dy==copy and not sol.frames[0].has("frames"),"no circular references or aliasing")

func _structure(levels:Array):
	var level:Dictionary=levels[0]
	var bare:=Rules.analyze(level,range(4),0.0,2.0)
	# Simply supported beam under the dead load at its three interior nodes.
	check(is_equal_approx(bare.dy[2],.065*19.0/600.0),"dead weight")
	var pier:=Rules.analyze(level,Rules.solution(level),5.0,2.0)
	var plain:=Rules.analyze(level,range(4),5.0,2.0)
	check(pier.dy[2]<plain.dy[2]*.05,"pier actually resists the central load")
	var six:Dictionary=levels[1]
	var alone:=Rules.scan(six,range(6),4)
	var loose:=Rules.scan(six,range(6)+[18,19],4)
	check(loose.effective==6 and loose.peak==alone.peak,"floating rods do not support road")
	var v:=Rules.scan(six,range(6)+[8,9],4)
	check(v.effective==6 and v.stress[8]==0.0 and not v.ok,"isolated V cannot carry load")
	var missing:=Rules.solution(six)
	missing.erase(20)
	var broken:=Rules.scan(six,missing,4)
	check(broken.effective==6 and not broken.ok,"a break in the chord disconnects anchors")
	var tall:=Rules.scan(levels[3],range(8),2.0)
	check(tall.reason=="deflection" and tall.weak<8,"overly flexible span")
	var full:Dictionary=levels[3].duplicate()
	full.budget=31
	var all:=Rules.scan(full,range(31),12.0)
	check(all.effective==31 and all.ok,"fully braced truss works at higher loads")
	var unsupported:=Rules.scan(full,range(31),21.0)
	check(not unsupported.ok and unsupported.reason=="overload" and unsupported.weak>=24,"chord overload")

func _validation(levels:Array):
	var first:Dictionary=levels.front()
	for bad in [[-1],[16],[1.25],[null],[true],["3"],[0,0]]:
		check(Rules.scan(first,bad,1.0).reason=="invalid","bad part rejected")
	check(Rules.scan(first,range(8),5).reason=="budget","budget applies even to loose parts")
	check(Rules.scan(first,[0,1,3,15],1.0).weak==2,"first missing deck slot")
	check(Rules.scan(first,[],1.0).frames.is_empty(),"no road gives no animation")
	check(Rules.scan({},[],1.0).reason=="invalid","missing level data")
	check(Rules.analyze(first,range(4),-1.0,0.0).reason=="invalid","negative loads rejected")
	check(Rules.analyze(first,range(4),1.0,NAN).reason=="invalid","invalid position rejected")
	check(Rules.analyze(first,JSON.parse_string("[0,1,2,3,15]"),5.0,2.0).ok,"loaded save accepts integer-valued floats")

extends SceneTree
## Independent checks using the published forces, slot geometry and beam cuts.
const Rules=preload("res://features/bridge/bridge_rules.gd")
const EPS=1e-7
var checks:=0
var errors:=0

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		errors+=1
		push_error("Bridge physics: "+description)

func _initialize():
	var levels:=Rules.levels()
	_simple_beam(levels[0])
	_signs(levels)
	for level in levels:
		_crossings(level)
	print("Bridge physics: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _simple_beam(level:Dictionary):
	var bare:=range(4)
	var dead:=Rules.analyze(level,bare,0.0,0.0)
	var frame:=Rules.analyze(level,bare,4.0,1.32)
	# Two axle loads of 2 at x=1 and x=1.64 on a simply supported span of 4.
	check(is_equal_approx(dead.reactions[0],.13) and is_equal_approx(dead.reactions[4],.13),"uniform dead weight shared by banks")
	check(is_equal_approx(frame.reactions[0]-.13,2.68) and is_equal_approx(frame.reactions[4]-.13,1.32),"wheel reactions by lever rule")
	check(is_equal_approx(frame.weights[1]-dead.weights[1],2.72) and is_equal_approx(frame.weights[2]-dead.weights[2],1.28),"axle load split between joints")
	check(is_equal_approx(frame.moments[2]-dead.moments[2],2.64),"positive midspan moment from section cut")
	check(frame.axial.all(func(f):return f==0.0),"bare deck bends without axial force")
	var entry:=Rules.analyze(level,bare,4.0,0.0)
	check(is_equal_approx(entry.reactions[0]+entry.reactions[4],2.26),"only front axle is on the bridge")
	var empty:=Rules.analyze(level,bare,4.0,-Rules.AXLE_OFFSET)
	check(empty.weights==dead.weights and empty.reactions==dead.reactions,"truck off deck leaves only self weight")

func _signs(levels:Array):
	var first:Dictionary=levels[0]
	var pier:=Rules.analyze(first,Rules.solution(first),5.0,2.0)
	check(pier.reactions[2]>0.0 and pier.axial[15]==-pier.reactions[2],"pier pushes up in compression")
	check(pier.moments[2]<0.0,"hogging moment over central pier")
	var near_left:=Rules.analyze(first,Rules.solution(first),5.0,1.0)
	check(near_left.reactions[4]<0.0,"far bank hold-down retains negative sign")
	var second:Dictionary=levels[1]
	var truss:=Rules.analyze(second,Rules.solution(second),4.0,3.0)
	check(truss.axial[2]<0.0 and truss.axial[20]>0.0,"deck in compression and lower chord in tension")
	check(truss.axial[8]>0.0 and truss.axial[9]<0.0 and truss.axial[14]<0.0 and truss.axial[15]>0.0,"left and right diagonals use opposite signs")
	var loose:=Rules.analyze(second,range(6)+[8,9,19],4.0,3.0)
	check(loose.axial.all(func(a):return a==0.0),"dangling triangle and unterminated chord do not brace deck")

func _crossings(level:Dictionary):
	var n:int=level.n
	var slots:=Rules.slots(level)
	var parts:=Rules.solution(level)
	# Test the reference design at target and overload, then remove just
	# one member to leave an asymmetric bridge with a detached support.
	for run in [[parts,level.target],[parts,40],[parts.slice(0,-1),7]]:
		var scan:=Rules.scan(level,run[0],run[1])
		var label:String=level.title+" at "+str(run[1])
		check(scan.frames.size()>0 and _balanced(scan,run[0],slots,n),label+" worst frame balanced")
		check(scan.frames.all(func(f):return _balanced(f,run[0],slots,n)),label+" full crossing balanced")
		if run[1]==40: check(not scan.ok,label+" equilibrium reported in overload")
		check(scan.frames.front().weights==scan.frames.back().weights,label+" no axle weight on banks at ends")
		var axle:Array=scan.frames[0].weights.duplicate()
		for key in ["weights","reactions","moments","axial"]: scan[key][0]+=5.0
		check(scan.frames[0].weights==axle and scan.frames.all(func(f):return _balanced(f,run[0],slots,n)),label+" summary independently mutable")

func _joint(point:Vector2,n:int)->int:
	if point.y==0.0: return int(point.x)
	if point.y==1.0: return n+1+floori(point.x)
	return -1 # ground end of a pier

func _balanced(frame:Dictionary,parts:Array,slots:Array,n:int)->bool:
	if frame.axial.size()!=slots.size() or frame.weights.size()!=n+1 or frame.reactions.size()!=n+1 or frame.moments.size()!=n+1: return false
	if frame.moments[0]!=0.0 or frame.moments[n]!=0.0: return false
	# Treat the whole bridge first, without access to the solver's internal loads.
	var force:=0.0
	var torque:=0.0
	for i in n+1:
		var net:float=frame.weights[i]-frame.reactions[i]
		if not is_finite(net) or frame.weights[i]<0.0: return false
		force+=net
		torque+=net*i
	if absf(force)>EPS or absf(torque)>EPS: return false
	# Rebuild force equilibrium of each pin separately. At the deck the
	# change in bending moment over a unit segment gives its end shear.
	var fx:=[]
	var fy:=[]
	var supports:=[0,n]
	for i in 2*n+1:
		fx.append(0.0)
		fy.append(frame.weights[i] if i<=n else 0.0)
	fy[0]-=frame.reactions[0]
	fy[n]-=frame.reactions[n]
	for j in slots.size():
		var member:Dictionary=slots[j]
		var axial:float=frame.axial[j]
		if not is_finite(axial) or (j not in parts and axial!=0.0): return false
		var a:=_joint(member.a,n)
		var b:=_joint(member.b,n)
		var offset:Vector2=member.b-member.a
		var length:=sqrt(offset.x*offset.x+offset.y*offset.y)
		var x:=axial*offset.x/length
		var y:=axial*offset.y/length
		if member.kind=="deck": y+=frame.moments[b]-frame.moments[a]
		if member.kind=="pier" and j in parts:
			supports.append(a)
			if absf(axial+frame.reactions[a])>EPS: return false
			if absf(frame.reactions[a]-frame.dy[a]*Rules.PIER_STIFFNESS)>EPS:return false
		fx[a]+=x
		fy[a]+=y
		if b>=0:
			fx[b]-=x
			fy[b]-=y
	for i in 2*n+1:
		if i<=n and i not in supports and frame.reactions[i]!=0.0:return false
		if not is_finite(fy[i]) or absf(fx[i])>EPS or absf(fy[i])>EPS:return false
	return true

extends RefCounted
## Linear, small-displacement 2D toy bridge in grid lengths and game load
## units. The deck is a continuous beam pinned at the banks. A pair of
## diagonals acts as a pin joint for a straight lower chord. Two consecutive
## V anchors can be several panels apart. Loose links never add rigidity.
## Steel design, dynamic impact, fatigue and out-of-plane buckling are outside
## this game model. All coefficients below are tuned for play, not real loads.

const AXLE_OFFSET := 0.32
const DEFLECTION_LIMIT := 0.14
const DECK_WEIGHT := 0.065
const ROD_WEIGHT := 0.032
const BRACE_LENGTH := 1.118033988749895
const EA := 5400.0 # axial rigidity
const EI := 100.0 # deck bending rigidity
const PIER_STIFFNESS := 3500.0
const MOMENT_LIMIT := 3.8
const AXIAL_LIMIT := 42.0
const ROD_LIMIT := 24.0
const PIER_LIMIT := 23.0

static func levels()->Array:
	return [
		{"title":"溪谷第一桥","n":4,"piers":[2],"budget":7,"par":5,"target":5},
		{"title":"无墩小河","n":6,"piers":[],"budget":17,"par":13,"target":4},
		{"title":"双墩货运","n":8,"piers":[2,6],"budget":22,"par":17,"target":10},
		{"title":"峡谷长桥","n":8,"piers":[],"budget":27,"par":23,"target":6},
	]

static func slots(level:Dictionary)->Array:
	var result:=[]
	var n:=int(level.n)
	for i in n:
		result.append({"kind":"deck","a":Vector2(i,0),"b":Vector2(i+1,0)})
	for i in n:
		var joint:=Vector2(i+.5,1)
		result.append({"kind":"brace","a":Vector2(i,0),"b":joint})
		result.append({"kind":"brace","a":joint,"b":Vector2(i+1,0)})
	for i in n-1:
		result.append({"kind":"beam","a":Vector2(i+.5,1),"b":Vector2(i+1.5,1)})
	for i in level.piers:
		result.append({"kind":"pier","a":Vector2(i,0),"b":Vector2(i,1.7)})
	return result

static func solution(level:Dictionary)->Array:
	var n:=int(level.n)
	var parts:=range(n)
	for i in level.piers.size(): parts.append(4*n-1+i)
	var anchors:=[]
	if n==6: anchors=[1,4]
	if n==8: anchors=[0,2,5,7] if level.piers.is_empty() else [2,5]
	for i in anchors:
		parts.append(n+i*2)
		parts.append(n+i*2+1)
	if not anchors.is_empty():
		for i in range(anchors.front(),anchors.back()): parts.append(3*n+i)
	return parts

static func _zeros(count:int)->Array:
	var values:=[]
	values.resize(count)
	values.fill(0.0)
	return values

static func _empty(reason:String,n:=0,count:=0,weak:=-1,effective:=0)->Dictionary:
	return {"ok":false,"reason":reason,"weak":weak,"peak":0.0,"stress":_zeros(count),
		"dy":_zeros(2*n+1),"effective":effective}

static func _valid_integer(v:Variant,minimum:int,maximum:int)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=minimum and v<=maximum and int(v)==v

# One factorization serves the entire crossing, including free scrubbing at
# positions between scoring samples. No reference to the draft is retained.
static func prepare(level:Dictionary,parts:Array,units:float)->Dictionary:
	if not _valid_integer(level.get("n"),2,12) or not level.get("piers") is Array:
		return _empty("invalid")
	var n:=int(level.n)
	var count:int=4*n-1+level.piers.size()
	if level.piers.size()>=n or not _valid_integer(level.get("budget"),0,1000):
		return _empty("invalid",n,count)
	var supports:=[]
	for p in level.piers:
		if not _valid_integer(p,1,n-1) or int(p) in supports: return _empty("invalid",n,count)
		supports.append(int(p))
	if not is_finite(units) or units<0.0: return _empty("invalid",n,count)
	var selected:={}
	for part in parts:
		if not _valid_integer(part,0,count-1) or selected.has(int(part)):
			return _empty("invalid",n,count)
		selected[int(part)]=true
	if parts.size()>level.budget: return _empty("budget",n,count)
	var active:={}
	var gaps:=[]
	var weight:=_zeros(n+1)
	for i in n:
		if selected.has(i): active[i]=true
		else: gaps.append(i)
		weight[i]+=DECK_WEIGHT*.5
		weight[i+1]+=DECK_WEIGHT*.5
	var ties:=[]
	var left:=-1
	for i in n:
		if not selected.has(3*n+i-1): left=-1
		var s:=n+2*i
		# Even a dangling diagonal is hanging from the deck by one end.
		if selected.has(s): weight[i]+=BRACE_LENGTH*ROD_WEIGHT
		if selected.has(s+1): weight[i+1]+=BRACE_LENGTH*ROD_WEIGHT
		if selected.has(s) and selected.has(s+1):
			if left>=0:
				ties.append([left,i])
				for j in [left,i]:
					active[n+2*j]=true
					active[n+2*j+1]=true
				for j in range(left,i):
					active[3*n+j]=true
					weight[j+1]+=ROD_WEIGHT
			left=i
	var piers:=[]
	for i in supports.size():
		var slot:=4*n-1+i
		if selected.has(slot):
			active[slot]=true
			piers.append([supports[i],slot])
	if not gaps.is_empty(): return _empty("gap",n,count,gaps.front(),active.size())
	var model:={"n":n,"count":count,"effective":active.size(),"weight":weight,"ties":ties,"piers":piers,
		"active":active,"units":units,"dead_load":weight.reduce(func(a,b):return a+b,0.0)}
	_influences(model)
	return model

static func _matrix(rows:int,columns:int)->Array:
	var matrix:=[]
	for i in rows: matrix.append(_zeros(columns))
	return matrix

# Force method: the only redundant forces are axial forces in each bottom
# tie and reactions at pier springs. Flexibility is evaluated by virtual
# work. For a unit tie p..q, the V joints apply +1,-1,-1,+1 at deck
# nodes p,p+1,q,q+1. The deck carries the balancing horizontal compression.
# This condenses the free joints analytically, avoiding artificial supports
# and singular solves for unfinished structures. Down is positive.
static func _influences(m:Dictionary):
	var n:int=m.n
	var k:int=m.ties.size()+m.piers.size()
	var flex:=_matrix(n+1,n+1)
	var moment:=_matrix(n+1,n+1)
	for i in n+1:
		for j in n+1:
			# Simply-supported Euler-Bernoulli beam, unit point load at j.
			var a:=mini(i,j)
			var b:=n-maxi(i,j)
			moment[i][j]=a*b/float(n)
			flex[i][j]=moment[i][j]*(n*n-a*a-b*b)/(6.0*EI)
	m.flex=flex
	m.moment=moment
	var forces:=_matrix(k,n+1)
	var v_joint:=_matrix(k,n)
	var axial:=_matrix(k,n)
	var compliance:=_matrix(k,k)
	for r in m.ties.size():
		var a:int=m.ties[r][0]
		var b:int=m.ties[r][1]
		forces[r][a]+=1.0
		forces[r][a+1]-=1.0
		forces[r][b]-=1.0
		forces[r][b+1]+=1.0
		v_joint[r][a]=1.0
		v_joint[r][b]=-1.0
		for j in range(a,b+1): axial[r][j]=-.5 if j==a or j==b else -1.0
		compliance[r][r]=(b-a)/EA
	for i in m.piers.size():
		var r:int=m.ties.size()+i
		forces[r][m.piers[i][0]]=-1.0
		compliance[r][r]=1.0/PIER_STIFFNESS
	var response:=_matrix(k,n+1)
	for r in k:
		for i in n+1:
			if forces[r][i]==0.0: continue
			for j in n+1:
				response[r][j]-=forces[r][i]*flex[i][j]
	for r in k:
		for c in k:
			var value:float=compliance[r][c]
			for i in n+1: value-=response[r][i]*forces[c][i]
			for i in n:
				value+=axial[r][i]*axial[c][i]/EA
				value+=2.0*BRACE_LENGTH*1.25*v_joint[r][i]*v_joint[c][i]/EA
			compliance[r][c]=value
	# Compliance = positive spring terms + positive semi-definite strain
	# energy. Every pivot is positive. Solve for all unit loads in one pass.
	for r in k:
		var scale:float=1.0/compliance[r][r]
		for j in range(r+1,k): compliance[r][j]*=scale
		for j in n+1: response[r][j]*=scale
		for i in k:
			if i==r: continue
			var factor:float=compliance[i][r]
			for j in range(r+1,k): compliance[i][j]-=factor*compliance[r][j]
			for j in n+1: response[i][j]-=factor*response[r][j]
	m.response=response
	m.forces=forces
	m.axial=axial
	m.v_joint=v_joint

# Equilibrium data for every complete deck, even beyond its game load limit.
# weights (down), reactions (up) and moments (sagging positive) use deck
# node indices. Axial forces follow slots(), tension positive, compression
# negative. Forces are signed game units; moments use those units × grid span.
static func at(m:Dictionary,x:float)->Dictionary:
	if m.has("reason"):return m
	if not is_finite(x):return _empty("invalid",m.n,m.count)
	var units:float=m.units
	var n:int=m.n
	var external:Array=m.weight.duplicate()
	# Each axle rests on a deck block, distributing to its end joints.
	# An axle still over land is supported by the bank.
	for offset in [-AXLE_OFFSET,AXLE_OFFSET]:
		var wheel:float=x+offset
		if wheel<=0.0 or wheel>=n: continue
		var i:=floori(wheel)
		external[i]+=.5*units*(i+1-wheel)
		external[i+1]+=.5*units*(wheel-i)
	var total:=external.duplicate()
	var utilization:=_zeros(m.count)
	var axial:=_zeros(m.count)
	var reactions:=_zeros(n+1)
	var brace:=_zeros(n)
	for r in m.response.size():
		var force:=0.0
		for i in n+1: force+=external[i]*m.response[r][i]
		for i in n+1: total[i]+=force*m.forces[r][i]
		if r<m.ties.size():
			var a:int=m.ties[r][0]
			var b:int=m.ties[r][1]
			for j in range(a,b+1):
				axial[j]+=force*m.axial[r][j]
				brace[j]+=force*m.v_joint[r][j]
			for j in range(a,b):
				axial[3*n+j]=force
				utilization[3*n+j]=absf(force)/ROD_LIMIT
		else:
			var pier:Array=m.piers[r-m.ties.size()]
			reactions[pier[0]]=force
			axial[pier[1]]=-force
			utilization[pier[1]]=absf(force)/PIER_LIMIT
	# Balance the remaining deck loads about each bank. Each truss tie
	# contributes zero net force and zero moment to the bridge as a whole.
	for i in n+1:
		reactions[0]+=total[i]*(n-i)/n
		reactions[n]+=total[i]*i/n
	var moments:=_zeros(n+1)
	var dy:=_zeros(2*n+1)
	for i in range(1,n):
		for j in range(1,n):
			moments[i]+=m.moment[i][j]*total[j]
			dy[i]+=m.flex[i][j]*total[j]
	for i in n:
		var bending:=maxf(absf(moments[i]),absf(moments[i+1]))/MOMENT_LIMIT
		utilization[i]=bending+absf(axial[i])/AXIAL_LIMIT
		# Each V transfers the change in horizontal tie force through
		# opposite axial forces in its two equal-length diagonal bars.
		axial[n+2*i]=brace[i]*BRACE_LENGTH
		axial[n+2*i+1]=-axial[n+2*i]
		utilization[n+2*i]=absf(brace[i])*BRACE_LENGTH/ROD_LIMIT
		utilization[n+2*i+1]=utilization[n+2*i]
		dy[n+1+i]=.5*(dy[i]+dy[i+1])-.25*axial[i]/EA
	for pair in m.ties:
		var a:int=pair[0]
		var b:int=pair[1]
		# Intermediate nodes on a straight, taut lower chord follow the
		# chord instead of creating an invisible connection to the deck.
		for i in range(a+1,b):
			dy[n+1+i]=lerpf(dy[n+1+a],dy[n+1+b],float(i-a)/(b-a))
	var peak:float=utilization.max()
	var weak:=utilization.find(peak)
	var reason:="overload"
	for i in n:
		var sag:=maxf(absf(dy[i]),absf(dy[i+1]))/DEFLECTION_LIMIT
		utilization[i]=maxf(utilization[i],sag)
		if sag>peak:
			peak=sag
			weak=i
			reason="deflection"
	return {"ok":peak<=1.0,"reason":"ok" if peak<=1.0 else reason,"weak":weak,
		"peak":peak,"stress":utilization,"dy":dy,"effective":m.effective,"x":x,
		"reactions":reactions,"weights":external,"axial":axial,"moments":moments,
		"active":m.active.duplicate(),"dead_load":m.dead_load}

static func analyze(level:Dictionary,parts:Array,load_units:float,x:float)->Dictionary:
	return at(prepare(level,parts,load_units),x)

static func scan(level:Dictionary,parts:Array,load_units:float)->Dictionary:
	return sweep(prepare(level,parts,load_units))

static func sweep(m:Dictionary)->Dictionary:
	if m.has("reason"):
		m.frames=[]
		m.x=-AXLE_OFFSET
		return m
	var frames:Array[Dictionary]=[]
	var worst:Dictionary={}
	# Each half-axle load is affine between wheel/node crossings. All
	# utilization ratios are convex over each such interval, so endpoints
	# include the exact maximum; the extra samples smooth the animation.
	for i in m.n+1:
		for offset in [-AXLE_OFFSET,-.16,0.0,.16,AXLE_OFFSET,.5]:
			if i==m.n and offset>AXLE_OFFSET: break
			var f:=at(m,i+offset)
			frames.append(f)
			if worst.is_empty() or f.peak>worst.peak: worst=f
	var result:=worst.duplicate(true)
	result.frames=frames
	return result

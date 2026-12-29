extends RefCounted
## Simultaneous volleys. All target and cover tests happen before assigning
## damage. Guard intercepts create a halt, never an extra free shot.
const March=preload("res://core/turns/operations/march.gd")
const Plan=March.Plan
const Arena=Plan.Arena
const Squad=Arena.Squad
const Stance=Plan.Stance

static func _target(game,t:Dictionary,id:int,visible:Array)->int:
	if t.watch.has(id):return t.watch[id]
	var a:Arena=game.area
	var s:Dictionary=t.after
	var best:=-INF
	var target:=-1
	for foe in visible:
		if not March.can_hit(game,t.smoke,id,s.cells[id],s.cells[foe]):continue
		if t.orders[id].aim==foe:return foe
		var score:float=5.*s.load[foe]-a.distance(s.cells[id],s.cells[foe])/a.scale
		if score>best:
			best=score
			target=foe
	return target

static func _blocked(a:Arena,t:Dictionary,unit:int)->int:
	var defense:=0
	var s:Dictionary=t.after
	var side:=unit/5
	for role in 5:
		var id:=side*5+role
		if not s.life[id]:continue
		if id!=unit and (a.distance(s.cells[unit],s.cells[id])>3.*a.scale or not a.direct(s.cells[unit],s.cells[id])):continue
		var stance:int=t.orders[id].stance
		if stance==Stance.GUARD or (stance==Stance.ESCORT and unit%5==3):
			defense=maxi(defense,(4 if role==0 else 2)+int(side==0 and t.kit==3))
		elif role==0 and unit!=id and stance!=Stance.REST:defense=maxi(defense,1)
	if t.plans[side].art==Plan.Art.SPECIAL and t.captains[side]==1 and t.plans[side].driver==unit%5:
		defense+=6
	return defense

static func _flanked(a:Arena,s:Dictionary,shooters:Array,to:int)->bool:
	if shooters.size()<2:return false
	var center:=a.grid.xy(s.cells[to])
	for i in shooters.size():
		var p:=Vector2(a.grid.xy(s.cells[shooters[i]])-center)
		for j in i:
			var q:=Vector2(a.grid.xy(s.cells[shooters[j]])-center)
			if p.dot(q)<=0:return true
	return false

static func resolve(game,t:Dictionary):
	var a:Arena=game.area
	var s:Dictionary=t.after
	var shooters:=[[],[],[],[],[],[],[],[],[],[]]
	for side in 2:
		var visible:=Plan.Recon.contacts(a,s,side,t.weather)
		for role in 5:
			var id:=side*5+role
			if not s.life[id] or t.orders[id].stance in [Stance.REST,Stance.GUARD] or id in t.interceptors:continue
			var target:=_target(game,t,id,visible)
			if target>=0:shooters[target].append(id)
	# No side gains initiative by being enumerated first.
	for id in 10:
		if shooters[id].is_empty():continue
		var high:=0
		var power:=0
		for j in shooters[id]:
			var edge:=a.pos(s.cells[j]).y>a.pos(s.cells[id]).y+.4
			high+=int(edge)
			power+=Arena.HITS[j%5]+int(edge)
			t.shots.append({"from":j,"to":id,"watch":t.watch.has(j)})
		var cross:=2 if _flanked(a,s,shooters[id],id) else 0
		var cover:=1 if a.cover(s.cells[id]) else 0
		var shield:=_blocked(a,t,id)
		var loss:=clampi(power+cross-cover-shield,0,s.life[id])
		t.hits.append({"id":id,"power":power-high,"high":high,"cross":cross,"cover":cover,
			"shield":shield,"loss":loss,"shooters":shooters[id]})
	for hit in t.hits:
		var id:int=hit.id
		s.life[id]-=hit.loss
		if not s.life[id]:
			t.lost[id]=s.load[id]
			s.load[id]=0
			if id<5:s.disabled+=1

static func heal(t:Dictionary,id:int,value:int,why:String):
	var s:Dictionary=t.after
	if not s.life[id]:return
	var amount:=mini(value,Squad.HEALTH[id%5]-s.life[id])
	if amount<=0:return
	s.life[id]+=amount
	t.fixes.append({"id":id,"gain":amount,"why":why})

static func repairs(a:Arena,t:Dictionary):
	var s:Dictionary=t.after
	for side in 2:
		var base:int=a.board.marks[side]
		var fixer:=side*5+4
		var patient:=-1
		var need:=0
		var plan:Dictionary=t.plans[side]
		if plan.art==Plan.Art.SPECIAL and t.captains[side]==2:heal(t,side*5+plan.driver,6,"紧急维修")
		for role in 5:
			var id:=side*5+role
			if not s.life[id]:continue
			if t.orders[id].stance==Stance.REST:heal(t,id,7 if side==0 and t.kit==5 else 5,"休整")
			if a.distance(s.cells[id],base)<=a.radius(base):heal(t,id,2,"回营")
			elif s.owners[2]==side and a.distance(s.cells[id],a.posts[2])<=3.*a.scale:heal(t,id,2,"南站")
			if not s.life[fixer] or a.distance(s.cells[id],s.cells[fixer])>3.*a.scale or not a.direct(s.cells[id],s.cells[fixer]):continue
			var missing:int=Squad.HEALTH[role]-s.life[id]
			if missing>need:
				need=missing
				patient=id
		if patient>=0:heal(t,patient,3,"修理车")
	# A disabled toy spends a full round off the board before rejoining.
	for id in 10:
		if t.before.life[id]>0:continue
		var depot:int=a.board.marks[id/5]
		var choices:=a.grid.around(depot,4)
		if not choices.any(func(c):return a.reachable(c) and c not in s.cells):choices=a.grid.around(depot,a.n)
		for cell in choices:
			if not a.reachable(cell) or cell in s.cells:continue
			s.life[id]=Squad.HEALTH[id%5]
			s.cells[id]=cell
			t.fixes.append({"id":id,"gain":s.life[id],"why":"回营归队"})
			break

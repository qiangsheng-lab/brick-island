extends RefCounted
## Red commits before the child sees a new round. Decisions are a function
## of settled turns only. No draft or system clock enters the calculation.
const Squad=preload("res://core/turns/squad.gd")
const Field=Squad.Field

static func choose(game)->Dictionary:
	var r:int=game.number()
	var seed_:int=game.field.index+r-1
	var high:int=Field.feature(game.field,r)
	if high<0:high=seed_%3
	for side in [0,1]:
		for offset in 3:
			var lane:=(seed_+offset)%3
			if game.cargo[lane]==side:high=lane
	var plan:=Squad.formation([1,2,3,0][seed_%4])
	if game.level==1:
		var best:=-999
		# Hold a loaded road and look for vulnerable positions on the
		# previous turn, while keeping enough vehicles to contest a second.
		for j in 4:
			var trial:=Squad.formation((seed_+j)%4)
			var value:=0
			var line:=Squad.deploy(trial,game.hp[1],game.stock[1],game.field,game.weather(),game.cargo,1,0,game.rival)
			for lane in 3:
				var prior:=5
				if not game.history.is_empty():prior=game.history.back().sides[0].lines[lane].total
				var pressure:int=line.lines[lane].total
				value+=clampi(pressure-prior,-3,3)*(3 if high==lane else 1)
				if pressure>prior:value+=4
			if value>best:
				best=value
				plan=trial
	for id in Squad.NAMES.size():
		var life:int=game.hp[1][id]
		if life<=0:continue
		if life<=3 and plan.lanes[id]!=high:plan.orders[id]=Squad.Order.REST
		elif life*2<=Squad.HEALTH[id] or (id==0 and r%3==0):plan.orders[id]=Squad.Order.GUARD
	if game.level==0 and r%2==1:return plan
	for turn in 3:
		var lane:=(high+turn)%3
		for skill in [3,2,1]:
			if not Squad.can_cast(plan,skill,lane,game.hp[1],game.stock[1],game.field.land[lane]).is_empty():continue
			plan.target=lane
			plan.art=skill
			return plan
	return plan

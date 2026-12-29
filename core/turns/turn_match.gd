extends RefCounted
## Simultaneous orders, no frame time or randomness. Forecast and execution
## share one resolver. A log contains decisions, never trusted scores or HP.
const Squad=preload("res://core/turns/squad.gd")
const Field=Squad.Field
const AI=preload("res://core/turns/opponent.gd")
const Modes=Field.Modes
const LEVELS=["初试","挑战"]
const LIMIT=5
var field:Dictionary
var captain:int
var rival:int
var kit:int
var level:int
var red:Dictionary
var hp:=[Squad.HEALTH.duplicate(),Squad.HEALTH.duplicate()]
var stock:=[3,3]
var score:=[0,0]
var cargo:=[-1,-1,-1]
var history:=[]
var lesson_turn:=0
var breakdowns:=0

func _init(description:Dictionary,advisor:=0,module:=0,difficulty:=0):
	field=description.duplicate(true)
	captain=advisor
	kit=module
	level=difficulty
	rival=(int(field.index)+1)%3
	if kit==6:stock[0]=5
	if field.mode==Modes.Id.FREE:stock=[5,5]
	red=AI.choose(self)

func number()->int:
	return history.size()+1

func weather()->int:
	return Field.weather(field,number())

func feature()->int:
	return Field.feature(field,number())

func finished()->bool:
	if field.mode==Modes.Id.DEFENSE and score[1]>=LIMIT:return true
	if field.mode==Modes.Id.TRANSPORT and score[0]>=3:return true
	return history.size()>=Field.turns(field)

func result()->Dictionary:
	var practice:bool=field.mode==Modes.Id.FREE
	var won:bool=score[0]>score[1]
	if field.mode==Modes.Id.DEFENSE:won=score[1]<LIMIT
	if field.mode==Modes.Id.TRANSPORT:won=score[0]>=3
	won=won and finished() and not practice
	var stars:=1+int(lesson_turn>0)+int(breakdowns==0) if won else 0
	var draw:bool=score[0]==score[1] and field.mode not in [Modes.Id.DEFENSE,Modes.Id.TRANSPORT]
	return {"won":won,"stars":stars,"title":"练习完成" if practice else ("蓝队获胜" if won else ("平分秋色" if draw else "再试一局"))}

func start_plan(pattern:=0)->Dictionary:
	var plan:=Squad.formation(pattern)
	if not history.is_empty():plan.lanes=history.back().plans[0].lanes.duplicate()
	return plan

func legal(plan:Dictionary)->bool:
	if finished() or Squad.normal(plan).is_empty():return false
	return Squad.can_cast(plan,plan.art,plan.target,hp[0],stock[0],field.land[plan.target]).is_empty()

func _scores(t:Dictionary):
	var wins:=t.winners as Array
	var delta:=[0,0]
	var carried:=cargo.duplicate()
	var delivered:=[-1,-1,-1]
	var track:=[]
	for lane in 3:
		var winner:int=wins[lane]
		var points:=2 if lane==t.focus else 1
		var label:="平手" if winner<0 else ("蓝队" if winner==0 else "红队")
		match int(field.mode):
			Modes.Id.CRYSTAL,Modes.Id.TRANSPORT:
				if winner<0:
					if cargo[lane]>=0:label="待接应"
				elif winner==1 and field.mode==Modes.Id.TRANSPORT:
					label="被拦下" if cargo[lane]==0 else "未装货"
					carried[lane]=-1
				elif cargo[lane]==winner:
					delivered[lane]=winner
					carried[lane]=-1
					if field.mode==Modes.Id.TRANSPORT and score[0]+delta[0]>=3:
						label="桥已修好"
					else:
						delta[winner]+=1
						label+=("修桥" if field.mode==Modes.Id.TRANSPORT else "送达")
				else:
					carried[lane]=winner
					label+="装货"
			Modes.Id.DEFENSE:
				var leak:=winner==1
				delta[int(leak)]+=points
				label=("漏过" if leak else "拦住")+str(points)+"朵"
			_:
				if winner>=0:
					if field.tab=="armor":label+="占领"
					else:
						delta[winner]+=points
						label+=" +"+str(points)
		track.append(label)
	if field.tab=="armor":
		for side in 2:delta[side]=int(wins.count(side)>=2)
	t.delta=delta
	t.labels=track
	t.cargo=carried
	t.delivered=delivered
	t.score=[score[0]+delta[0],score[1]+delta[1]]

func _lesson(t:Dictionary)->bool:
	var plan:Dictionary=t.plans[0]
	var north:bool=t.winners[0]==0
	var south:bool=t.winners[2]==0
	var center:bool=t.winners[1]==0
	var holds:bool=t.focus>=0 and t.winners[t.focus]!=1 and plan.target==t.focus
	if field.tab=="campaign":
		match int(field.index):
			1:
				var hauler:int=plan.lanes[3]
				return t.delivered[hauler]==0 and 3 in t.sides[0].lines[hauler].crew
			3:return center and not history.is_empty() and history.back().winners[1]==0
			5:return t.no>=4 and holds and plan.art>0
	if field.tab=="armor":return north and south
	if field.mode==Modes.Id.DEFENSE:return holds and plan.art==Squad.Art.LOCAL
	if field.mode in [Modes.Id.CRYSTAL,Modes.Id.TRANSPORT]:
		var routes:=[]
		for turn in history+[t]:
			for lane in 3:
				if turn.delivered[lane]==0 and lane not in routes:routes.append(lane)
		return routes.size()>=2
	return center and (north or south)

func preview(blue:Dictionary)->Dictionary:
	if not legal(blue):return {}
	var plans:=[blue.duplicate(true),red.duplicate(true)]
	var sides:=[]
	for s in 2:
		sides.append(Squad.deploy(plans[s],hp[s],stock[s],field,weather(),cargo,s,kit if s==0 else 0,captain if s==0 else rival))
	var winners:=[]
	for lane in 3:
		var a:Dictionary=sides[0].lines[lane]
		var b:Dictionary=sides[1].lines[lane]
		winners.append(-1 if a.total==b.total else int(a.total<b.total))
		for s in 2:
			var dst:Dictionary=sides[s].lines[lane]
			if dst.target<0:continue
			var attack:int=sides[1-s].lines[lane].damage
			dst.blocked=mini(attack,dst.shield)
			dst.hit=mini(hp[s][dst.target],attack-dst.blocked)
	var t:={"no":number(),"focus":feature(),"weather":weather(),"plans":plans,"sides":sides,
		"winners":winners,"before":hp.duplicate(true),"previous":cargo.duplicate(),"hp":[],"stock":[]}
	for s in 2:
		t.hp.append(Squad.repair(sides[s],plans[s],hp[s],kit if s==0 else 0))
		if field.mode==Modes.Id.FREE:sides[s].after=5
		t.stock.append(sides[s].after)
	_scores(t)
	t.lesson=_lesson(t)
	return t

func advance(proposal:Variant)->bool:
	var plan:=Squad.normal(proposal)
	if not legal(plan):return false
	var t:=preview(plan)
	history.append(t)
	if not lesson_turn and t.lesson:lesson_turn=t.no
	breakdowns+=t.hp[0].count(0)
	hp=t.hp.duplicate(true)
	stock=t.stock.duplicate()
	score=t.score.duplicate()
	cargo=t.cargo.duplicate()
	if not finished():red=AI.choose(self)
	return true

func score_text(totals:Array)->String:
	match field.mode:
		Modes.Id.DEFENSE:return "拦住 %d  ·  漏过 %d 朵"%totals
		Modes.Id.TRANSPORT:return "桥面   %d / 3 段"%totals[0]
		Modes.Id.CRYSTAL:return "送达   蓝 %d  :  %d 红"%totals
	return "蓝队   %d  :  %d   红队"%totals

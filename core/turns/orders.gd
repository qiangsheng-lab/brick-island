extends RefCounted
## Drafts can be changed freely. Only advance() on the match consumes a turn.
const Match=preload("res://core/turns/turn_match.gd")
const Squad=Match.Squad
const Field=Match.Field
var game:Match
var draft:Dictionary
var view:Dictionary
var undo:=[]
var selected:=0
var notice:=""

func _init(current:Match,initial:Dictionary):
	game=current
	draft=initial.duplicate(true)
	view=game.preview(draft)
	for i in Squad.NAMES.size():
		if game.hp[0][i]>0:
			selected=i
			break

func lane()->int:
	return draft.lanes[selected]

func art_error(art:int,target:int)->String:
	return Squad.can_cast(draft,art,target,game.hp[0],game.stock[0],game.field.land[target])

func _check_skill(plan:Dictionary)->String:
	var error:=Squad.can_cast(plan,plan.art,plan.target,game.hp[0],game.stock[0],game.field.land[plan.target])
	if not error.is_empty():plan.art=0
	return error

func _revise(plan:Dictionary)->bool:
	notice=""
	if plan==draft:return false
	var error:=_check_skill(plan)
	if not error.is_empty():notice="已取消计策，"+error
	if not game.legal(plan):return false
	undo.append(draft)
	if undo.size()>40:undo.pop_front()
	draft=plan
	view=game.preview(plan)
	return true

func place(target:int)->bool:
	notice=""
	if target<0 or target>2 or target==lane():return false
	if not game.hp[0][selected]:
		notice="这辆车本回合要回营维修"
		return false
	if draft.lanes.count(target)>=3:
		notice="一路最多三辆车。先调走一辆，或点换阵。"
		return false
	var next:=draft.duplicate(true)
	next.lanes[selected]=target
	return _revise(next)

func order(which:int)->bool:
	if which<0 or which>=Squad.ACTIONS.size() or not game.hp[0][selected]:return false
	var next:=draft.duplicate(true)
	next.orders[selected]=which
	return _revise(next)

func _formation(index:int)->Dictionary:
	var next:=draft.duplicate(true)
	next.lanes=Squad.formation(index).lanes
	return next

func forecast(index:int)->Dictionary:
	if index<0 or index>=Squad.PATTERNS.size():return {}
	var plan:=_formation(index)
	_check_skill(plan)
	return game.preview(plan)

func form(index:int)->bool:
	if index<0 or index>=Squad.PATTERNS.size():return false
	return _revise(_formation(index))

func use(art:int,target:int)->bool:
	if art<0 or art>=Squad.COST.size() or target<0 or target>2:return false
	notice=art_error(art,target)
	if not notice.is_empty():return false
	var next:=draft.duplicate(true)
	next.art=art
	next.target=target
	return _revise(next)

func reverse()->bool:
	if undo.is_empty():return false
	notice=""
	draft=undo.pop_back()
	view=game.preview(draft)
	return true

func advice()->String:
	# Give one reason to reconsider the draft. Never take a turn for the child.
	for j in [0,1,2]:
		var lane_id:int=(lane()+j)%3
		var line:Dictionary=view.sides[0].lines[lane_id]
		if line.target>=0 and view.hp[0][line.target]==0:
			return "%s的%s会停一轮。试试掩护或换一辆顶在前面。"%[Field.LANE[lane_id],Squad.NAMES[line.target]]
	for road in 3:
		if game.cargo[road]==0 and view.winners[road]!=0:
			return "%s已经装好%s。要再赢这一路才能送回，能调一辆车来接应吗？"%[Field.LANE[road],Field.goods(game.field)]
	for id in [game.feature(),0,1,2]:
		if id<0:continue
		var need:int=view.sides[1].lines[id].total-view.sides[0].lines[id].total
		if game.field.mode==Field.Modes.Id.DEFENSE:need-=1
		if need<0:continue
		var strong:int=Squad.FAVORITE[game.field.land[id]]
		if draft.lanes[strong]!=id and game.hp[0][strong] and draft.lanes.count(id)<3:
			return "%s还差 %d 点。%s在%s上力量 +2，调过去试试？"%[Field.LANE[id],need+1,Squad.NAMES[strong],Field.TERRAIN[game.field.land[id]]]
		return "%s还差 %d 点。先看看换阵能否补上，再决定要不要用计。"%[Field.LANE[id],need+1]
	return "现在的安排够用了。看看谁可以掩护，能不能少损失一点耐久？"

extends RefCounted
## Blue decisions only. Rebuild enemy commitments from what was known at
## each turn, never from a saved score or a hidden unit supplied by a file.
const Game=preload("res://core/turns/operations/operation.gd")
const Records=preload("res://core/turns/records.gd")
const Field=Records.Field
const Arena=Game.Arena
const Plan=Game.Plan
const Schema=Records.Schema
const REV=1

static func options(book:Dictionary,tab:String,nav:Dictionary,mode:int)->Dictionary:
	var saved=Records.section(book,tab).get("map_options")
	var data:Dictionary=saved.duplicate() if saved is Dictionary else {}
	data.merge(nav,true)
	var kit:=Records.choice(data,"kit",Arena.KITS.size())
	var key:String=Records.KEYS[tab]
	var index:=Records.choice(data,key,Field.names(tab).size(),mode if tab=="battle" else 0)
	return {key:index,"field_size":Field.World.field_size(data),"captain":Records.choice(data,"captain",3),
		"kit":kit if Records.unlocked(book,kit) else 0,"pattern":Records.choice(data,"pattern",4),"level":Records.choice(data,"level",2)}

static func terrain(data:Variant)->Dictionary:
	if not data is Dictionary or not Schema._index(data.get("n"),129) or int(data.n) not in Field.World.FIELD_SIZES:return {}
	if not Schema._index(data.get("weather"),6) or not data.get("name") is String:return {}
	var copy:={"name":data.name.left(32),"weather":int(data.weather),"n":int(data.n),"marks":[],"tiles":[],"units":[]}
	for k in ["marks","tiles"]:
		var length:int=3 if k=="marks" else copy.n*copy.n
		if not data.get(k) is Array or data[k].size()!=length:return {}
		for v in data[k]:
			if not Schema._index(v,copy.n*copy.n if k=="marks" else 120):return {}
			if k=="tiles" and int(v)%20>Field.World.ICE:return {}
			copy[k].append(int(v))
	return copy

static func pack(game:Game,draft:Dictionary={})->Dictionary:
	var log:=[]
	for t in game.history:log.append(t.plans[0].duplicate(true))
	var a:=game.area
	var data:={"rev":REV,"tab":a.tab,"index":a.index,"n":a.n,"captain":game.captains[0],"kit":game.kit,
		"level":game.level,"pattern":game.shape,"log":log,"draft":draft.duplicate(true)}
	# A child's map can change after a match. Preserve only its terrain,
	# weather and three marks, no copies of the family's models or history.
	if a.tab=="battle":data.map=terrain(a.board)
	return data

static func _header(data:Variant,tab:String)->Dictionary:
	if not data is Dictionary or not Schema._index(data.get("rev"),REV+1) or data.rev!=REV:return {}
	if not tab in Records.KEYS or not data.get("tab") is String or data.tab!=tab:return {}
	if not Schema._index(data.get("n"),129) or int(data.n) not in Field.World.FIELD_SIZES:return {}
	if not data.get("log") is Array or data.log.size()>20:return {}
	var limits:={"index":Field.names(tab).size(),"level":2,"pattern":4,"captain":3,"kit":Arena.KITS.size()}
	for key in limits:
		if not Schema._index(data.get(key),limits[key]):return {}
	return {"index":int(data.index),"turn":data.log.size()+1}

# Home reads a short caption without generating terrain or running AI.
# Only restore() may accept orders and create a playable session.
static func hint(data:Variant,tab:String)->Dictionary:
	var summary:=_header(data,tab)
	if summary.is_empty() or not data.get("draft") is Dictionary:return {}
	if not data.draft.get("orders") is Array or data.draft.orders.size()!=5:return {}
	if tab=="battle" and not data.get("map") is Dictionary:return {}
	return summary

static func restore(data:Variant,tab:String,complete:bool)->Dictionary:
	if _header(data,tab).is_empty():return {}
	var board:Dictionary=terrain(data.get("map")) if tab=="battle" else Field.source(tab,int(data.index),int(data.n),{})
	if board.is_empty() or board.n!=data.n:return {}
	var a:=Arena.new(tab,int(data.index),board)
	if not a.err.is_empty() or data.log.size()>a.ceiling:return {}
	var game:=Game.new(a,int(data.captain),int(data.kit),int(data.level),int(data.pattern))
	for plan in data.log:
		if not game.advance(plan):return {}
	if complete!=game.finished():return {}
	var draft:={}
	if not complete:
		draft=Plan.normal(game,data.get("draft"),0)
		if draft.is_empty():return {}
	return {"game":game,"draft":draft}

static func before(game:Game,index:int)->Game:
	# New route cache too. Trial weather changes must not affect the replay.
	if index<0 or index>=game.history.size():return null
	var a:=game.area
	var trial:=Game.new(Arena.new(a.tab,a.index,a.board),game.captains[0],game.kit,game.level,game.shape)
	for j in index:
		if not trial.advance(game.history[j].plans[0]):return null
	return trial

# Two controlled experiments. The histories agree up to the decision.
# Neither branch gets new player orders afterwards. AI, traffic, weather,
# damage and repairs continue normally. Never reveal a live match's future.
static func project(game:Game,index:int,draft:Dictionary)->Array:
	if not game.finished() or index<0 or index>=game.history.size() or game.area.mode==Arena.M.FREE:return []
	var cases:=[]
	for first in [game.history[index].plans[0],draft]:
		var run:=before(game,index)
		if not run or not run.advance(first):return []
		while not run.finished():
			if not run.advance(run.start_plan()):return []
		cases.append(run)
	return cases

static func settle(book:Dictionary,game:Game)->bool:
	if not game.finished():return false
	var a:=game.area
	var entry:=Records.section(book,a.tab)
	entry.map_last=pack(game)
	entry.erase("map_resume")
	book[a.tab]=entry
	if a.tab=="battle" or not game.result().won:return false
	var reward:bool=a.tab=="campaign" and not Records.unlocked(book,a.index+1)
	var old:=Records.map_best(book,a.tab,a.index)
	if not book.get("map_stars") is Dictionary:book.map_stars={}
	book.map_stars[a.tab+"/"+str(a.index)]=maxi(old,game.result().stars)
	return reward

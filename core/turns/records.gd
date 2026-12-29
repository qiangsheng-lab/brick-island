extends RefCounted
## Optional, per-profile data. Validate and rebuild at most six decisions.
## Keep only the three terrain readings, never an extra copy of a child's map.
const Match=preload("res://core/turns/turn_match.gd")
const Field=Match.Field
const Squad=Match.Squad
const Schema=Squad.Schema
const VERSION=1
const KEYS={"campaign":"chapter","armor":"field","battle":"mode"}

static func choice(data:Dictionary,key:String,total:int,fallback:=0)->int:
	return int(data[key]) if Schema._index(data.get(key),total) else fallback

static func section(book:Dictionary,tab:String)->Dictionary:
	return book[tab] if book.get(tab) is Dictionary else {}

static func enabled(book:Variant,tab:String)->bool:
	if not book is Dictionary:return false
	var flag=section(book,tab).get("enabled")
	return flag is bool and flag

static func shared_choices(tab:String,state:Dictionary)->Dictionary:
	var key:String=KEYS[tab]
	var index:=choice(state,key,Field.names(tab).size(),-1)
	var shared:={}
	if index>=0:shared[key]=index
	if tab!="battle" and state.has("field_size"):shared.field_size=Field.World.field_size(state)
	return shared

static func best(book:Dictionary,tab:String,index:int)->int:
	if not book.get("stars") is Dictionary or tab=="battle":return 0
	return choice(book.stars,tab+"/"+str(index),4)

static func map_best(book:Dictionary,tab:String,index:int)->int:
	if not book.get("map_stars") is Dictionary or tab=="battle":return 0
	return choice(book.map_stars,tab+"/"+str(index),4)

static func drill(book:Dictionary,tab:String)->bool:
	var flag=section(book,tab).get("drill")
	return flag is bool and flag

static func unlocked(book:Dictionary,kit:int)->bool:
	if kit<=0 or kit>=Squad.KITS.size():return kit==0
	return best(book,"campaign",kit-1)>0 or map_best(book,"campaign",kit-1)>0

static func options(book:Dictionary,tab:String,state:Dictionary,mode:int)->Dictionary:
	var saved=section(book,tab).get("options")
	var data:Dictionary=saved.duplicate() if saved is Dictionary else {}
	data.merge(state,true)
	var kit:=choice(data,"kit",Squad.KITS.size())
	var key:String=KEYS[tab]
	var index:=choice(data,key,Field.names(tab).size(),mode if tab=="battle" else 0)
	return {key:index,"field_size":Field.World.field_size(data),"captain":choice(data,"captain",3),
		"kit":kit if unlocked(book,kit) else 0,"pattern":choice(data,"pattern",4),"level":choice(data,"level",2)}

static func pack(game:Match,draft:Dictionary={})->Dictionary:
	var log:=[]
	for t in game.history:log.append(t.plans[0].duplicate(true))
	return {"version":VERSION,"field":game.field.duplicate(true),"kit":game.kit,"captain":game.captain,
		"level":game.level,"moves":log,"draft":draft.duplicate(true)}

static func before_turn(game:Match,number:int)->Match:
	# Reconstruct the situation before both teams moved, so the opponent
	# and weather are identical. Never hand the original match to the draft.
	if number<1 or number>game.history.size():return null
	var sample:=Match.new(game.field,game.captain,game.kit,game.level)
	for i in number-1:
		if not sample.advance(game.history[i].plans[0]):return null
	return sample

static func _field(f:Variant,tab:String)->Dictionary:
	if not f is Dictionary or not f.get("tab") is String or f.tab!=tab or not tab in KEYS:return {}
	var index:=choice(f,"index",Field.names(tab).size(),-1)
	if index<0 or not Schema._index(f.get("weather"),6):return {}
	if not Schema._index(f.get("n"),129) or int(f.n) not in Field.World.FIELD_SIZES:return {}
	if not f.get("map") is String or f.map.length()>32 or not Schema._index(f.get("mode"),Field.Modes.TITLES.size()) or f.mode!=Field.mode(tab,index):return {}
	var data:={"tab":tab,"index":index,"name":Field.names(tab)[index],"mode":Field.mode(tab,index),
		"weather":int(f.weather),"n":int(f.n),"map":f.map}
	for key in ["land","cells"]:
		var a=f.get(key)
		if not a is Array or a.size()!=3:return {}
		data[key]=[]
		for v in a:
			if not Schema._index(v,Field.TERRAIN.size() if key=="land" else data.n*data.n):return {}
			data[key].append(int(v))
	for lane in [1,2]:
		if data.cells[lane]/data.n<=data.cells[lane-1]/data.n:return {}
	return data

static func _header(data:Variant,tab:String)->Dictionary:
	if not data is Dictionary or choice(data,"version",VERSION+1,-1)!=VERSION:return {}
	var f:=_field(data.get("field"),tab)
	if f.is_empty() or not data.get("moves") is Array or data.moves.size()>Field.turns(f):return {}
	if not Schema._index(data.get("level"),2) or not Schema._index(data.get("kit"),Squad.KITS.size()):return {}
	if not Schema._index(data.get("captain"),3):return {}
	return f

static func hint(data:Variant,tab:String)->Dictionary:
	var f:=_header(data,tab)
	if f.is_empty() or data.moves.size()>=Field.turns(f) or Squad.normal(data.get("draft")).is_empty():return {}
	return {"index":f.index,"turn":data.moves.size()+1}

static func restore(data:Variant,tab:String,complete:bool)->Dictionary:
	var f:=_header(data,tab)
	if f.is_empty():return {}
	var game:=Match.new(f,int(data.captain),int(data.kit),int(data.level))
	for plan in data.moves:
		if not game.advance(plan):return {}
	if complete!=game.finished():return {}
	var next:={}
	if not complete:
		next=Squad.normal(data.get("draft"))
		if not game.legal(next):return {}
	return {"game":game,"draft":next}

static func settle(book:Dictionary,game:Match)->bool:
	if not game.finished():return false
	var tab:String=game.field.tab
	var entry:=section(book,tab)
	entry.last=pack(game)
	entry.erase("resume")
	book[tab]=entry
	if tab=="battle":return false
	var index:int=game.field.index
	var stars:int=game.result().stars
	var old:=best(book,tab,index)
	if stars<=old:return false
	if not book.get("stars") is Dictionary:book.stars={}
	book.stars[tab+"/"+str(index)]=stars
	return tab=="campaign" and old==0 and not map_best(book,"campaign",index)

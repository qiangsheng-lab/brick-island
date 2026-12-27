extends RefCounted
## Optional, per-profile strategy records. A damaged replay must not block
## the workshop, another mode or another family member's saved worlds.
const Schema=preload("res://core/storage/save_schema.gd")
const Game=preload("res://core/strategy/strategy_sim.gd")
const R=Game.R

static func choice(data:Dictionary,key:String,count:int,otherwise:=0)->int:
	var v=data.get(key)
	return int(v) if Schema._index(v,count) else otherwise

static func key(b:Dictionary,level:int)->String:
	var field:int=b.get("battlefield",b.get("armor_index",b.mode))
	return "%d/%d/%d"%[b.n,field,level]

static func best(data:Dictionary,board:Dictionary,level:int)->int:
	var scores=data.get("stars")
	if not scores is Dictionary:return 0
	return choice(scores,key(board,level),4)

static func save(host,tab:String,sim:Game,minute:Dictionary={}):
	if sim.playback or sim.ticks<1:return
	var copy:=sim.snap.duplicate(true)
	copy.end_tick=sim.ticks
	if not minute.is_empty():copy.study_minute=minute.duplicate()
	host.save_progress("strategy_"+tab,copy)
	if tab!="campaign":return
	var stars:int=sim.front.assessment(sim).stars
	var prefs:Dictionary=host.progress("strategy")
	if stars<=best(prefs,sim.board,sim.level):return
	if not prefs.get("stars") is Dictionary:prefs.stars={}
	prefs.stars[key(sim.board,sim.level)]=stars
	host.save_progress("strategy",prefs)

static func _cells(cells:Variant,count:int,n:int)->bool:
	if not cells is Array or cells.size()!=count:return false
	for id in cells:
		if not Schema._index(id,n*n):return false
	return true

static func _board(b:Variant,tab:String)->bool:
	if not b is Dictionary or not Schema._work_ok({"title":"","parts":[],"world":b}):return false
	if not b.units.is_empty() or not b.get("spawns") is Array or b.spawns.size()!=2:return false
	if tab!="battle" and b.n==128:return false
	if b.has("battlefield")!=(tab=="campaign") or b.has("armor")!=(tab=="armor"):return false
	if tab=="campaign":
		if not Schema._index(b.battlefield,6) or not b.get("scenery") is Array:return false
		if Game.Front.Missions.Fields.MODES[b.battlefield]!=b.mode:return false
		for item in b.scenery:
			if not item is Array or item.size()!=4 or not item[0] is String:return false
			if not Schema._index(item[1],b.n) or not Schema._index(item[2],b.n) or not Schema._index(item[3],2):return false
	if tab=="armor" and (b.armor!=true or not Schema._index(b.get("armor_index"),3) or b.mode!=Game.Modes.Id.CAPTURE):return false
	if not _cells(b.get("flags"),(3 if tab=="armor" else 1) if b.mode==Game.Modes.Id.CAPTURE else 0,b.n):return false
	for name in ["posts","mines","gates"]:
		if not _cells(b.get(name),2,b.n):return false
	for a in b.spawns:
		if not _cells(a,4,b.n):return false
	if not b.get("sites",{}) is Dictionary or not b.get("blueprints",{}) is Dictionary:return false
	if not b.get("sites",{}).is_empty() and not b.has("blueprints"):return false
	for where in b.get("sites",{}):
		if not str(where).is_valid_int() or not Schema._index(int(where),b.n*b.n):return false
		if not b.sites[where] is String or not b.blueprints.has(b.sites[where]):return false
	for parts in b.get("blueprints",{}).values():
		if not Schema._work_ok({"title":"","parts":parts}):return false
	for tile in b.tiles:
		if tile>=140 or int(tile)%20>Game.ICE:return false
	return true

static func _chassis(row:Variant,name:String)->bool:
	if not row is Dictionary or row.get("name")!=name or not row.get("actor") is Dictionary:return false
	if not Schema._work_ok({"title":"","parts":row.get("parts")}):return false
	if not row.get("stats") is Dictionary or not row.get("rules") is Dictionary:return false
	if not row.get("tank") is bool or row.tank!=R.GUN.has(name) or not row.get("guns") is Array:return false
	for weapon in row.guns:
		if not R.Weapons.SPECS.has(weapon):return false
	if not row.get("title","") is String or not row.actor.get("role","") is String:return false
	if not row.rules.get("action","") is String or not row.actor.get("gear","") is String:return false
	if name=="worker":
		if row.actor.has("frames"):return false
		for k in row.actor:
			if not row.actor[k] is String:return false
		for k in ["suit","trim","skin","hair","energy"]:
			if row.actor.has(k) and not Color.html_is_valid(row.actor[k]):return false
	if not Schema._index(row.get("cost"),181) or row.get("width") not in [1,3,1.0,3.0]:return false
	for field in ["left","right","pace","aim","route","speed","grip"]:
		var v=row.stats.get(field) if field in ["speed","grip"] else row.rules.get(field)
		if not (v is float or v is int) or not is_finite(v) or absf(v)>10000:return false
	return R.KIND[name]!=0 or not row.parts.is_empty()

static func valid(data:Dictionary,tab:String)->bool:
	if data.get("strategy_version")!=Game.VERSION or data.get("integrity")!=1:return false
	if not Schema._index(data.get("level"),3) or not _board(data.get("map"),tab):return false
	if not data.get("rosters") is Array or data.rosters.size()!=2:return false
	for side in 2:
		var catalogue=data.rosters[side]
		if not catalogue is Dictionary:return false
		for name in R.KIND:
			if name=="custom" and not catalogue.has(name):continue
			if not _chassis(catalogue.get(name),name):return false
	if not data.get("commands") is Array or not data.get("rules") is Dictionary:return false
	if not Game.Orders._number(data.get("end_tick")) or data.end_tick<1 or data.has("services"):return false
	if data.map.mode!=Game.Modes.Id.FREE and data.end_tick>Game.Front.TIME*10:return false
	if not Game.Orders._number(data.get("seed")) or data.rules.has("events"):return false
	for k in ["goal","time","wave"]:
		if not Schema._index(data.rules.get(k),2000) or data.rules[k]<1:return false
	var last:=1
	for cmd in data.commands:
		if Game.Orders.decode(cmd).is_empty() or not Game.Orders._number(cmd.get("tick")):return false
		if cmd.tick<last or cmd.tick>data.end_tick:return false
		last=int(cmd.tick)
	return true

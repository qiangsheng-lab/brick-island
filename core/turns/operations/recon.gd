extends RefCounted
## Contacts belong to one observer team. A stale marker carries a cell
## and time only, never a live reference to the other vehicle.
const Arena=preload("res://core/turns/operations/arena.gd")

static func sources(a:Arena,s:Dictionary,team:int,weather:int)->Array:
	var views:=[]
	for unit in 5:
		var id:int=team*5+unit
		if s.life[id]<=0:continue
		var at:int=s.cells[id]
		views.append([at,a.sight(id,at,weather),false])
	views.append([a.board.marks[team],5.*a.scale,false])
	if s.owners[1]==team:views.append([a.posts[1],8.*a.scale,true])
	if s.radar[team]>=0:views.append([s.radar[team],8.*a.scale,true])
	return views

static func sees(a:Arena,views:Array,cell:int)->bool:
	for origin in views:
		if a.distance(origin[0],cell)>origin[1]:continue
		if origin[2] or a.direct(origin[0],cell):return true
	return false

static func contacts(a:Arena,s:Dictionary,team:int,weather:int)->Array:
	var views:=sources(a,s,team,weather)
	var known:=[]
	for role in 5:
		var id:=role+(1-team)*5
		if s.life[id] and sees(a,views,s.cells[id]):known.append(id)
	return known

static func update(a:Arena,s:Dictionary,turn:int):
	for team in 2:
		var views:=sources(a,s,team,a.weather(turn))
		var found:=contacts(a,s,team,a.weather(turn))
		s.seen[team]=found
		var hints:Dictionary=s.trail[team]
		for id in hints.keys():
			var last:Array=hints[id]
			if turn-last[1]>2 or sees(a,views,last[0]):hints.erase(id)
		for id in found:hints[id]=[s.cells[id],turn]

static func memory(s:Dictionary,team:int)->Array:
	var marks:=[]
	for id in s.trail[team]:
		if id not in s.seen[team]:marks.append(s.trail[team][id].duplicate())
	return marks

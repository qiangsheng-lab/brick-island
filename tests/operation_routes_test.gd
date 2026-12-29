extends SceneTree
## Every scored scenario must be winnable with no previous unlocks. The
## fixture contains player inputs only. Red orders, combat and stars are
## all recomputed by the game. Custom tasks use the plain starter map.
const Game=preload("res://core/turns/operations/operation.gd")
const Arena=Game.Arena
const Field=Arena.Field
const FIXTURE="res://tests/field_orders.fixture"
var seen:={}
var checks:=0
var errors:=0

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(message)

func _route(data:Dictionary):
	var tab:String=data.tab
	var n:=int(data.n)
	var index:=int(data.index)
	var level:=int(data.level)
	var key:="%s/%d/%d/%d"%[tab,index,n,level]
	check(not seen.has(key),"Duplicate route "+key)
	seen[key]=true
	var board:=Field.source(tab,index,n,Field.World.create_map(n))
	var area:=Arena.new(tab,index,board)
	if not area.err.is_empty():
		check(false,"Cannot open "+key)
		return
	var game:=Game.new(area,int(data.captain),0,level,int(data.pattern))
	for plan in data.orders:
		if not game.advance(plan):
			check(false,"Invalid player order at %s round %d"%[key,game.number()])
			return
	check(game.finished() and game.result().stars==3 and game.state.disabled==0,"Light gear no longer earns three stars at "+key)

func _initialize():
	var routes=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not routes is Array:
		push_error("Missing field orders")
		quit(1)
		return
	for data in routes:_route(data)
	for tab in ["campaign","armor","battle"]:
		for index in Field.names(tab).size():
			if Field.mode(tab,index)==Arena.M.FREE:continue
			for n in [32,64,128] if tab!="battle" else [32,64]:
				for level in 2:
					var key:="%s/%d/%d/%d"%[tab,index,n,level]
					check(seen.has(key),"No three-star route for "+key)
	print("Light gear: %d routes, %d checks, %d failures"%[seen.size(),checks,errors])
	quit(1 if errors else 0)

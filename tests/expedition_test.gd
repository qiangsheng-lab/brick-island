extends SceneTree
## Verify real travel distances, forward staging, strategic crossings and
## the visibility shortcut against the unindexed ray on the identical data.
const Orders=preload("res://core/turns/operations/orders.gd")
const Game=Orders.Game
const Arena=Orders.Arena
const Field=Arena.Field
const Grid=Arena.Grid
const Plan=Game.Plan
var checks:=0
var errors:=0
var rng:=RandomNumberGenerator.new()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if errors<10:push_error(what)
		errors+=1

func _field(tab:String,i:int):
	var old:=Arena.new(tab,i,Field.source(tab,i,64,{}))
	var a:=Arena.new(tab,i,Field.source(tab,i,128,{}))
	var name:=a.name
	check(a.err.is_empty() and a.expedition and a.n==128 and a.board.tiles.size()==4*old.board.tiles.size(),"Full theatre "+name)
	check(a.grid.wide.get_point_count()==0 and a.grid.narrow.get_point_count()>0,"Only build the tactical graph")
	check(a.scale==old.scale and a.ceiling>old.ceiling and a.ceiling<=20,"Longer schedule without doubling weapon range")
	check(a.distance(a.posts[1],a.posts[2])>=64 and a.distance(a.posts[1],a.posts[2])>2.*old.distance(old.posts[1],old.posts[2]),"Separate flanks "+name)
	var sim:=Game.new(a)
	var old_game:=Game.new(old)
	for id in 5:
		check(Plan.budget(sim,sim.start_plan(),id)==Plan.budget(old_game,old_game.start_plan(),id),"Keep road budget "+name)
	for side in 2:
		var camp:int=a.board.marks[side]
		var origin:int=old.board.marks[side]
		var here:=a.anchor(0,side)
		var there:=old.anchor(0,side)
		var length:=a.route(camp,here).size()-1
		var prior:=old.route(origin,there).size()-1
		check(length>=54 and length>prior,"Longer march to the centre "+name)
		if tab=="armor":
			var other:int=a.board.marks[1-side]
			check(length==a.route(other,a.anchor(0,1-side)).size()-1,"Equal approaches to the seam "+name)
			check(127-2*Field.Armor.launch(128,false)==91,"Separate the two arriving columns by 91 cells")
		for post in a.posts:
			var road:=a.route(camp,post)
			check(road.size()>48 and not a.route(post,camp).is_empty(),"Round trip "+name)
	var slow:=Grid.new()
	slow.init(a.board)
	for cell in a.board.marks:
		check(slow.legal(cell,true),"Wide starting ground "+name)
	for j in 2:
		var base:=a.grid.xy(a.board.marks[j])
		for direction in [-1,1]:
			var y:int=64+direction*32
			var stop:=y*128+64
			# Travel on the outer bridge/road without first passing through
			# the central objective. Either team can reach either wing.
			var detour:=slow.path(a.grid.index(base),stop,false,[a.posts[0]])
			check(not detour.is_empty() and not a.posts[0] in detour,"Wing bypass "+name)
	for sample in 1300:
		var p:=rng.randi_range(0,128*128-1)
		var shift:=Vector2i(rng.randi_range(-23,23),rng.randi_range(-23,23))
		var q:=a.grid.index((a.grid.xy(p)+shift).clampi(0,127))
		var ray:=slow.clear_shot(a.pos(p)+Vector3.UP*.82,a.pos(q)+Vector3.UP*.82)
		check(a.direct(p,q)==ray,"Occlusion agrees with the full ray at "+name+" "+str([p,q]))

func _observation():
	var board:=Field.World.create_map(32,true)
	board.tiles.fill(3)
	var grid:=Grid.new()
	grid.init(board)
	grid.index_sight()
	var left:=Vector3(4,.82,8)
	var right:=Vector3(13,.82,8)
	check(grid.clear_shot(left,right),"Initial line of sight")
	grid.block(8*32+7,true)
	check(not grid.clear_shot(left,right),"Newly placed structures take priority")
	grid.block(8*32+7,false)
	check(grid.clear_shot(left,right),"Removing a structure restores sight")
	board.tiles[8*32+7]=8
	grid.init(board)
	check(not grid.clear_shot(left,right),"A new forest invalidates both indexes")

func _journey():
	# Choose a road and a return lane with the actual planning controls.
	var a:=Arena.new("campaign",1,Field.source("campaign",1,128,{}))
	var sim:=Game.new(a)
	var orders:=Orders.new(sim,sim.start_plan())
	orders.select(3)
	var state:=sim.state.duplicate(true)
	var opponent:=sim.red.duplicate(true)
	orders.tap(a.posts[0])
	var direct:=orders.travel_rounds()
	orders.issue("via")
	orders.tap(a.posts[2])
	check(orders.travel_rounds()>direct,"Southern granary costs time on a central run")
	check(sim.state==state and sim.red==opponent and sim.weather()==0,"Estimates never simulate hidden orders")
	var custom:=Arena.new("battle",0,Field.World.create_map(128))
	check(not custom.expedition and custom.scale==4,"Preserve 128-cell workshop recordings")

func _initialize():
	rng.seed=23018
	_observation()
	_journey()
	for tab in ["campaign","armor"]:
		for chapter in Field.names(tab).size():_field(tab,chapter)
	print("Expedition paths: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

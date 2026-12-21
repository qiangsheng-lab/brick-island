extends "res://tests/world_test.gd"
## Verify actual navigation, round trips and the surfaces reached during play.
const Courses=preload("res://core/maps/world_courses.gd")
const Placement=preload("res://core/maps/world_placement.gd")

func _route_clear(board:Dictionary,path:Array)->bool:
	# The starter has a wide axle. Test both tread lanes around turns too.
	for id in path:
		for dz in range(-1,2):
			for dx in range(-1,2):
				if not Sim.passable(board.tiles[id+dz*board.n+dx]):return false
	return true

func _course(index:int):
	var board:=Courses.create(index)
	var label:String=board.name+"  "
	check(board.n==32 and board.tiles.size()==1024 and board.mode==4,label+"board size and free play")
	check(board==Courses.create(index) and board.name==Courses.NAMES[index],label+"reproducible preset")
	check(board.units.size()==1 and board.units[0].slice(0,2)==[0,0],label+"one drive-ready vehicle")
	var origin:int=board.units[0][2]
	check(Placement.dry(board.tiles[origin]) and not Placement.has_mark(board,origin),label+"spawn clear of landmarks")
	for id in board.marks:
		check(Placement.dry(board.tiles[id]) and board.marks.count(id)==1,label+"landmark on vacant ground")
	for k in [0,Sim.SHALLOW,Sim.ICE,6]:
		check(board.tiles.all(func(tile):return tile%20!=k or tile==k),label+"water features remain at sea level")
	var start:=_fixture(32,4)
	start.map=board
	start.rules.events=[]
	start.rules.goal=1
	start.rules.time=1
	var sim:=Sim.new()
	var outbound:Array=[]
	for direction in [1,2,0]:
		start.rules.route=direction
		sim.start(start)
		check(sim.stalled==0 and not sim.shortest(board.marks[1],board.marks[2]).is_empty(),label+"both camps reach the crystal")
		check(sim.units[0].back[0]==board.marks[0] and sim.units[0].back[-1]==board.marks[2],label+"round trip")
		if outbound.is_empty():outbound=sim.units[0].path
		check(sim.units[0].path==outbound,label+"battle routing cannot skip the test terrain")
	var u:Dictionary=sim.units[0]
	check(_route_clear(board,u.path) and _route_clear(board,u.back),label+"both treads have clearance")
	var turns:=0
	var runs:=[]
	var previous:=sim.xy(origin)
	var step:=Vector2i.ZERO
	var peak:=0.0
	for id in u.path:
		var tile:int=board.tiles[id]%20
		if runs.is_empty() or runs.back()!=tile:runs.append(tile)
		var pos:=sim.xy(id)
		if step!=Vector2i.ZERO and pos-previous!=step:turns+=1
		step=pos-previous
		previous=pos
		peak=maxf(peak,sim.pos(id).y)
	match index:
		0:check(turns==6 and runs==[3],label+"six paved bends with no forest shortcut")
		1:check(runs==[3,Sim.ICE,4,3] and is_equal_approx(peak,3.6),label+"icy approach and five levels of snow")
		2:check(runs==[Sim.GRAVEL,2,Sim.SHALLOW,5,1,3],label+"gravel, sand, ford and mud in order")
		3:check(runs==[3,6,3,6,3,6,3] and turns==2,label+"three bridges in two orientations")

	var replay:=Sim.new()
	replay.start(JSON.parse_string(JSON.stringify(start)))
	var loaded:=false
	var up:=0.0
	var down:=0.0
	for j in 1200:
		var before:Vector3=u.pos
		sim.step()
		replay.step()
		if not loaded:
			var distance:=before.distance_to(u.pos)
			if u.pos.y>before.y:up=maxf(up,distance)
			if u.pos.y<before.y:down=maxf(down,distance)
			if u.load:
				loaded=true
				check(u.pos.distance_to(sim.pos(board.marks[2]))<.001,label+"loads at the crystal")
		if u.delivered and u.wait==0 and u.index>0:break
	if index==1:check(up>0 and up<down,label+"climbing is slower than descending")
	check(loaded and u.delivered==1 and sim.score[0]==1,label+"cargo returned to blue castle")
	check(sim.result.is_empty() and u.index>0 and not u.load,label+"free play continues after delivery")
	check(sim.events==replay.events and sim.score==replay.score and u.pos==replay.units[0].pos,label+"JSON replay agrees")

func _run():
	check(Courses.NAMES.size()==4 and Courses.TIPS.size()==4,"All four presets have instructions")
	for i in Courses.NAMES.size():_course(i)
	print("World courses: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)

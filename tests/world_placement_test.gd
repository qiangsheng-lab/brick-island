extends "res://tests/world_test.gd"
## Cover both the static terrain matrix and the real page's brush, history,
## building stamps and deployment. No user profiles are opened.
const Rules=preload("res://core/maps/world_placement.gd")
const AT=8*32+14
class Recorder extends TestHost:
	var messages:=[]
	var saves:=0
	var achievements:=0
	func toast(msg):messages.append(msg)
	func save():saves+=1
	func earn(_badge):achievements+=1

var host:=Recorder.new()
var page:=World.new()

func _matrix():
	var b:=Sim.create_map(32,true)
	for terrain in [0,Sim.SHALLOW,6]:
		b.tiles[AT]=terrain
		for brush in [3,7,8,9,10,11,12,13,14,18,19,20,21]:
			check(not Rules.paint_error(b,AT,brush).is_empty(),"Brush %d cannot overwrite water/deck %d"%[brush,terrain])
		check(not Rules.deployment_error(b,AT,0,2).is_empty(),"Tower requires land")
		for kind in [0,1,3]:
			check(Rules.deployment_error(b,AT,0,kind).is_empty()==(terrain!=0),"Mobile crossing or deep water")
		for tool in [1,2,4,5,15]:
			check(Rules.paint_error(b,AT,tool).is_empty(),"Explicit land reclamation stays available")
		check(Rules.paint_error(b,AT,6).is_empty(),"A bridge can span water")
	for height in [0,2,5]:
		for k in [1,2,3,4,5]:
			b.tiles[AT]=height*20+k
			check(Rules.paint_error(b,AT,8).is_empty()==(k in [1,4,5]),"Pine soil at elevation %d"%height)
			check(Rules.paint_error(b,AT,7).is_empty()==(k in [1,5]),"Flower soil at elevation %d"%height)
			check(not Rules.paint_error(b,AT,6).is_empty(),"No free-standing wooden bridges on dry land")
			check(Rules.paint_error(b,AT,18).is_empty(),"Bare ground can hold a base")
			check(Rules.paint_error(b,AT,12).is_empty() and Rules.paint_error(b,AT,13).is_empty(),"Roadside lamps and arches on dry tiles")
	for obj in range(7,16):
		b.tiles[AT]=obj
		check(not Rules.paint_error(b,AT,18).is_empty(),"Landmarks avoid scenery %d"%obj)
		check(not Rules.deployment_error(b,AT,0,0).is_empty(),"Deployment avoids scenery %d"%obj)
		check(Rules.paint_error(b,AT,1).is_empty(),"Grass clears scenery %d"%obj)
		check(Sim.passable(obj)==(obj in [7,13]),"Only flowers and arches allow passage through scenery")

func _maps():
	var maps:=[Sim.create_course()]
	for n in [32,64,128]:
		for blank in [true,false]:maps.append(Sim.create_map(n,blank))
	for b in maps:
		var taken:={}
		for mark in b.marks:
			check(Rules.dry(b.tiles[mark]) and not taken.has(mark),"Clear landmark on "+b.name)
			taken[mark]=true
		for u in b.units:
			check(Rules.dry(b.tiles[u[2]]) and not taken.has(u[2]),"Clear unit base on "+b.name)
			taken[u[2]]=true
		var ctx:=_fixture(b.n,b.mode)
		ctx.map=b
		var sim:=Sim.new()
		sim.start(ctx)
		check(sim.stalled==0,"Every preset has routes to the target and home")
	var snap:=_fixture(32,4)
	snap.map=Sim.create_map(32,true)
	snap.map.tiles[AT]=8
	snap.map.tiles[AT+1]=12
	var sim:=Sim.new()
	sim.start(snap)
	var detour:=sim.shortest(AT-1,AT+2)
	check(not detour.is_empty() and AT not in detour and AT+1 not in detour,"Traffic goes around tree trunks and lamps")
	sim.start(snap,true)
	check(sim.shortest(AT-1,AT+2)==[AT-1,AT,AT+1,AT+2],"Archived replays keep their original routes")

func _stroke(tool:int,begin:int,end:=-1,radius:=0):
	page.selected=tool
	page.last_index=-1
	page.changed=false
	page._warned=false
	page.brush=radius
	page._paint(begin)
	if end>=0:page._paint(end)

func _brushes():
	var old:=page.board.duplicate(true)
	var saves:int=host.saves
	var badges:int=host.achievements
	_stroke(8,AT)
	check(page.board==old and page.undo_stack.is_empty(),"A pine tap does not turn the river into a land tile")
	check(host.saves==saves and host.achievements==badges and not page.changed,"Rejected tap earns no badge, sets no dirty flag and never saves")
	_stroke(8,AT-4,AT+4,1)
	check(page.undo_stack.size()==1 and host.achievements==badges+1,"A drag records just one action")
	for z in [-32,0,32]:
		for x in range(-5,6):
			var id:int=AT+x+z
			var expected:int=old.tiles[id] if x in [-1,0,1] else 8
			check(page.board.tiles[id]==expected,"Mixed stroke only edits suitable ground at %d"%id)
	check(host.messages.size()==2,"One explanation per blocked gesture")
	page._restore(true)
	check(page.board==old,"Undo restores both banks")
	_stroke(8,AT)
	_stroke(1,AT-4)
	check(page.redo_stack.size()==1 and page.undo_stack.is_empty(),"No-op and rejected taps preserve redo")
	page._restore(false)
	check(page.board.tiles[AT-4]==8 and page.board.tiles[AT]==0,"Redo keeps river intact")
	_stroke(1,AT-4)
	_stroke(6,AT-1,AT+1)
	check(page.board.tiles[AT]==6 and page.board.tiles[AT+1]==6,"Bridge spans wet cells")
	_stroke(21,AT-4)
	check(page.board.sites.is_empty(),"An unselected blueprint cannot block a cell")
	page._use_building(-1)
	_stroke(21,AT)
	check(page.board.sites.is_empty() and page.board.blueprints.is_empty(),"Failed stamping has no leftover references")
	_stroke(21,AT-4)
	check(page.board.sites.size()==1 and page.board.blueprints.size()==1,"Dry ground accepts a saved model")
	_stroke(8,AT-4)
	check(page.board.tiles[AT-4]==Sim.BUILDING and page.board.sites.size()==1,"Planting cannot silently delete a workshop model")
	_stroke(1,AT-4)
	check(page.board.sites.is_empty() and page.board.blueprints.is_empty(),"Explicit clearing removes the orphaned model")

func _occupancy():
	page.board=Sim.create_map(32,true)
	page.tab="battle"
	page._rebuild(false)
	var b:Dictionary=page.board
	var snapshot:=b.duplicate(true)
	page.kind=2
	page._place(int(b.marks[2]))
	check(b==snapshot,"No tower on the crystal")
	var red:int=b.units[3][2]
	page._place(red)
	check(b==snapshot,"No opponent stacking")
	page.family=true
	page._place(red)
	check(b==snapshot,"Hidden team remains reserved")
	page.family=false
	_stroke(18,red)
	check(b==snapshot,"Cannot move a castle onto a unit")
	_stroke(World.SHALLOW_BRUSH,b.marks[1])
	check(b==snapshot,"A brush cannot flood a base")
	_stroke(World.SHALLOW_BRUSH,AT)
	page._place(AT)
	check(b.units==snapshot.units,"A tower cannot stand in a ford")
	page.kind=1
	page._place(AT)
	check(b.units.back()==[0,1,AT],"Walkers can use shallow water")
	_stroke(0,AT)
	check(b.tiles[AT]==Sim.SHALLOW,"Do not drown a unit with the water brush")
	_stroke(1,AT)
	check(is_zero_approx(page.stage.pawns.back().root.position.y),"Unit height follows reclaimed land")
	_stroke(8,AT)
	check(b.tiles[AT]==1,"Cannot plant under a unit")
	page.kind=2
	page._place(AT)
	check(b.units.back()==[0,2,AT] and b.units.size()==snapshot.units.size()+1,"Can replace an active friendly unit")
	_stroke(World.SHALLOW_BRUSH,AT)
	check(b.tiles[AT]==1,"Tower foundation cannot be flooded")
	_stroke(18,AT+1)
	check(b.marks[0]==AT+1,"A castle can move to bare land")
	page.kind=-1
	b.tiles[AT]=8
	page._place(AT)
	check(b.units.size()==snapshot.units.size(),"Legacy misplaced units can still be removed")
	page._set_mode(2)
	page._place(b.units[0][2])
	check(b.units==snapshot.units,"Tower mode cannot stack on a hidden vehicle")
	for j in 9:page._place(2*32+j)
	page._place(2*32+12)
	check(b.units.size()==15,"Tower mode counts all twelve units on the team")

func _tap(index:int):
	var p:Vector3=page.stage.cell(index)
	p.y=page.stage.surface_y(int(page.board.tiles[index]))
	var pixel:Vector2=page.canvas.global_position+page.stage.cam.unproject_position(p)
	for pressed in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.position=pixel
		e.pressed=pressed
		root.push_input(e,true)
		await process_frame

func _run():
	_matrix()
	_maps()
	root.size=Vector2i(1440,900)
	host.data.world=Sim.create_map(32,true)
	for z in range(6,11):
		host.data.world.tiles[z*32+13]=Sim.SHALLOW
		host.data.world.tiles[z*32+14]=0
		host.data.world.tiles[z*32+15]=6
	root.add_child(page)
	page.size=Vector2(1440,812)
	page.setup(host,"map")
	_brushes()
	page._select_brush(8)
	page._radius(0)
	for i in 3:await process_frame
	var start:=page.undo_stack.size()
	# The rail on the near bridge visually covers this water sample from
	# the default angle. The rail wins; the river is exposed in top view.
	await _tap(AT-32)
	check(page.stage._blocked and page.stage._selected==AT,"A visible rail intercepts the tap before the river behind it")
	page.stage.pitch=1.558
	page.stage.update_camera()
	await process_frame
	for id in [AT-32,AT-33,AT-31]:
		var before:int=page.board.tiles[id]
		await _tap(id)
		check(before==int(page.board.tiles[id]),"A tablet tap cannot plant a pine in water or on a bridge")
		check(page.stage._blocked and page.stage._selected==id,"Touch feedback marks exactly the rejected cell")
	check(start==page.undo_stack.size(),"Rejected touch gestures leave history unchanged")
	_stroke(15,4*32+9,4*32+12,2)
	page._paint(4*32+13)
	check(page.board.tiles[4*32+11]==21,"Overlapping samples raise each tile once per gesture")
	_occupancy()
	page.queue_free()
	await process_frame
	print("World placement: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

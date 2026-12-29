extends SceneTree
const Arena=preload("res://core/strategy/strategy_map.gd")
const Roads=preload("res://core/strategy/routes.gd")
const Traffic=preload("res://core/strategy/traffic.gd")
const Maps=preload("res://core/maps/world_presets.gd")
const Fields=preload("res://core/maps/world_battlefields.gd")
const World=Arena.World
var checks:=0
var errors:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func _layout(board:Dictionary):
	var before:=board.duplicate(true)
	var out:=Arena.make(board)
	var name:="%s, %d "%[board.name,board.n]
	check(out.error.is_empty(),name+out.error)
	check(board==before,name+"original kept")
	if not out.error.is_empty():return
	var b:Dictionary=out.map
	var grid:=Roads.new()
	grid.init(b)
	var taken:=[]
	for i in b.mines+b.posts:
		check(i not in taken and i not in b.marks and Arena.Placement.dry(b.tiles[i]),name+"clear anchors")
		taken.append(i)
		for team in 2:check(not grid.path(b.marks[team],i).is_empty(),name+"reach resources")
	if board.has("armor"):
		var spawn:=int(b.n)*(int(b.n)/2)+(5 if b.n==32 else Arena.Armor.launch(b.n,false))
		for id in b.flags:
			check(not grid.path(spawn,id,true).is_empty(),name+"tank to "+str(id))
		check(not grid.path(b.flags.front(),b.flags.back(),true).is_empty(),name+"tank flank")
	grid.reserve_bases()
	for side in 2:
		check(not grid.legal(b.marks[side]),name+"HQ footprint")
		check(not grid.path(b.gates[side],b.marks[2]).is_empty(),name+"Supply gate")
		check(b.spawns[side].size()==4,name+"Four starting positions")
		for cell in b.spawns[side]:
			check(grid.xy(cell).distance_to(grid.xy(b.marks[side]))>=3,name+"Outside HQ")
			check(not grid.path(cell,b.gates[side]).is_empty(),name+"Reach their gate")
		for cell in b.posts+b.mines+b.flags:
			check(not grid.path(b.gates[side],cell).is_empty(),name+"Objective outside bases")

func _obstacles():
	var b:=World.create_map(32,true)
	var grid:=Roads.new()
	var center:=32*16+16
	for z in 32:b.tiles[z*32+16]=0
	check(not Arena.make(b).error.is_empty(),"Isolated island")
	b.tiles[center]=6
	grid.init(b)
	check(not grid.path(center-6,center+6).is_empty() and grid.path(center-6,center+6,true).is_empty(),"One tile footbridge")
	var heavy:=[{"from":center-6,"broad":true,"id":1}]
	check(grid.formation(heavy,center+6,"line").is_empty(),"No misleading preview across a footbridge")
	grid.block(center,true)
	check(grid.path(center-6,center+6).is_empty(),"Built structure invalidates the path cache")
	grid.block(center,false)
	check(not grid.path(center-6,center+6).is_empty(),"Open after demolition")
	b.tiles[center]=61
	grid.init(b)
	check(grid.path(center-6,center+6).is_empty(),"No cliff climbing")
	check(not grid.clear_shot(Vector3(13,0,16),Vector3(21,0,16)),"Hill blocks shot")
	b.tiles[center]=8
	grid.init(b)
	check(not grid.clear_shot(Vector3(13,0,16),Vector3(21,0,16)),"Tree blocks shot")
	b.tiles[center]=1
	check(grid.clear_shot(Vector3(13,0,16),Vector3(21,0,16)),"Clear shot")
	b.strategy_pins=[227,237,309,819,485,506]
	var arena:=Arena.make(b)
	check(arena.error.is_empty() and arena.map.marks.slice(0,2)==[485,506] and arena.map.mines==[227,237],"Manual pins")
	b.strategy_pins[3]=227
	check(not Arena.make(b).error.is_empty(),"Reject repeated pin")

func _traffic():
	var w:=World.new()
	w.board=World.create_map(32,true)
	w.n=32
	var grid:=Roads.new()
	grid.init(w.board)
	var t:=Traffic.new()
	t.setup(grid)
	var group:=[]
	for j in 6:
		var start:=32*(9+j)+3
		var u:={"origin":start,"id":j,"active":true,"pos":w.pos(start),"yaw":0.0,"hp":80,"speed":2.4,"kind":1,
			"grip":1.0,"repair":0,"move_factor":1.0,"slow":0.0}
		Traffic.prepare(u)
		w.units.append(u)
		group.append({"from":start,"broad":false,"id":j})
	for form in ["line","spread","column"]:
		var places:=grid.formation(group,538,form)
		check(places.size()==6,"Room for "+form)
		for u in w.units:check(t.go(u,places[u.id]),"Order "+form)
		for tick in 250:
			t.refresh(w.units)
			for u in w.units:
				var old:Vector3=u.pos
				t.move(w,u)
				check(old.distance_to(u.pos)<=.241,"No teleporting")
			var occupied:={}
			for u in w.units:
				var id:=grid.cell_at(u.pos)
				check(not occupied.has(id),"No overlap")
				occupied[id]=true
		for u in w.units:
			check(places[u.id]==grid.cell_at(u.pos),"%s reached slot %d from %s"%[form,places[u.id],u.pos])
			group[u.id].from=Traffic.anchor(u)
	for surface in [World.ICE,World.GRAVEL,World.SHALLOW,5]:
		check(Traffic.speed_scale(w.units[0],surface,false,0)<1,"Slow ground")
	check(Traffic.speed_scale(w.units[0],1,true,3)<1,"Rain and slope")
	# Issue a new order mid-edge, then send two units facing each other
	# down the same street. They need to yield without losing their goal.
	w.units.resize(2)
	for u in w.units:
		var cell:int=520+u.id*16
		t.reseat(u,cell,w.pos(cell))
		t.go(u,528)
	for tick in 175:
		t.refresh(w.units)
		for u in w.units:
			var old:Vector3=u.pos
			if tick==3:t.go(u,536-u.id*16)
			t.move(w,u)
			check(old.distance_to(u.pos)<=.241,"Mid-edge order stays continuous")
		check(w.units[0].pos.distance_to(w.units[1].pos)>.6,"Yield on approach")
	for u in w.units:check(grid.cell_at(u.pos)==536-u.id*16,"Complete opposing paths")

func _initialize():
	for n in [32,64,128]:
		_layout(World.create_map(n))
		_layout(World.create_map(n,true))
		for i in 6:_layout(Maps.create(i,n))
		for i in 6:_layout(Fields.create(i,n))
		for i in 3:_layout(Arena.Armor.create(i,n))
	_obstacles()
	_traffic()
	print("Strategy routes: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

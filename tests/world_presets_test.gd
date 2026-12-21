extends SceneTree
## Exercise shipped maps through the same grid, movement and placement
## predicates as the editor. No dependency on the player's local profile.
const Maps = preload("res://core/maps/world_presets.gd")
const Sim = preload("res://core/simulation/world_sim.gd")
const Placement = preload("res://core/maps/world_placement.gd")
var checks:=0
var failures:=0
var label:String

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		push_error("%s  %s"%[label,message])
		failures+=1

func _layout(board:Dictionary):
	var n:int=board.n
	var mirrored:=true
	var valid:=true
	var items:=0
	for i in board.tiles.size():
		var tile:int=board.tiles[i]
		var terrain:=tile%20
		if tile<0 or tile>=120 or terrain==Sim.BUILDING or terrain>Sim.ICE:valid=false
		if terrain in [0,6,Sim.SHALLOW,Sim.ICE] and tile!=terrain:valid=false
		if terrain>=7 and terrain<=14:items+=1
		if i%n!=0 and tile!=board.tiles[i+n-2*(i%n)]:mirrored=false
	check(valid and board.tiles.size()==n*n,"Invalid surface or elevation")
	check(mirrored,"Unequal terrain across the crystal")
	check(items>0 and items<500,"Keep scenery within the tablet budget")
	var claimed:Array=board.marks.duplicate()
	for mark in board.marks:
		var base:int=board.tiles[mark]
		var clear:=claimed.count(mark)==1
		for dz in range(-1,2):
			for dx in range(-1,2):
				var nearby:int=board.tiles[mark+dx+dz*n]
				if not Placement.dry(nearby) or Sim.y(base)!=Sim.y(nearby):clear=false
		check(clear,"Landmark needs a clear, flat pad")
	for u in board.units:
		var origin:int=u[2]
		check(not claimed.has(origin) and Placement.dry(board.tiles[origin]),"Units need separate dry spawns")
		claimed.append(origin)
		if u[1]==0:
			var clear:=true
			for dz in range(-1,2):
				for dx in range(-1,2):
					var tile:int=board.tiles[origin+dx+dz*n]
					if not Placement.dry(tile) or Sim.y(tile)!=Sim.y(board.tiles[origin]):clear=false
			check(clear,"Starter tracks must fit on the launch pad")

func _drive(board:Dictionary):
	var rules:={"time":480,"goal":10,"pace":1.0,"route":0,"wave":15,"left":1.0,"right":1.0}
	var sim:=Sim.new()
	sim.start({"map":board,"stats":{"speed":1.0,"grip":1.0},"rules":rules})
	check(sim.stalled==0 and sim.units.size()==6,"Every team must be able to depart")
	check(not sim.shortest(board.marks[1],board.marks[0]).is_empty(),"Tower defence route")
	for u in sim.units:
		if u.kind==2:continue
		check(not u.path.is_empty() and not u.back.is_empty(),"Journey and return")
		for side in [1,2]:
			var waypoint:int=board.marks[2]+(-1 if side==1 else 1)*sim.n*(sim.n>>3)
			check(waypoint in sim.route(u.origin,board.marks[2],side),"Programmed upper and lower routes")
	var first:=[0,0,0,0]
	while sim.result.is_empty() and sim.ticks<4800:
		sim.step()
		for j in 4:
			if not first[j] and sim.units[j].delivered:first[j]=sim.ticks
	check(not first.has(0),"Both vehicles and both walkers must deliver")
	check(abs(first[0]-first[1])<=1 and abs(first[2]-first[3])<=1,"Level starts for equal teams")
	check(sim.ticks<4800 and sim.score.min()>=10,"Equal teams should finish together")

func _initialize():
	check(Maps.NAMES.size()==Maps.TIPS.size() and Maps.NAMES.size()>=6,"Menu entries")
	for i in Maps.NAMES.size():
		for n in [32,64,128]:
			var board:=Maps.create(i,n)
			label="%s ×%d"%[Maps.NAMES[i],n]
			check(board.name==Maps.NAMES[i] and board.mode==0 and board.weather==Maps.WEATHER[i],"Preset metadata")
			check(board==Maps.create(i,n),"Deterministic regeneration")
			_layout(board)
			_drive(board)
	print("World presets: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)

extends SceneTree
## Small, controlled situations complement the end-to-end map sweeps.
const Journal=preload("res://core/turns/operations/journal.gd")
const Orders=preload("res://core/turns/operations/orders.gd")
const Game=Journal.Game
const Plan=Game.Plan
const Staff=Game.Staff
const Arena=Game.Arena
const Recon=Game.Recon
const M=Arena.M
const Field=Arena.Field
const Stance=Plan.Stance
const Art=Plan.Art
var checks:=0
var errors:=0

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func at(x:int,y:int)->int:
	return x+32*y

func _plain()->Dictionary:
	var b:=Field.World.create_map(32,true)
	b.tiles.fill(3)
	return b

func _stage(changes:Dictionary={},mode:=M.CAPTURE,board:Dictionary={},captain:=0,kit:=0)->Game:
	var a:=Arena.new("battle",mode,_plain() if board.is_empty() else board)
	var g:=Game.new(a,captain,kit)
	var s:=g.state
	s.cells=[at(1,2),at(2,4),at(2,8),at(1,26),at(1,30),at(30,4),at(30,8),at(30,16),at(30,23),at(30,28)]
	for id in changes:s.cells[id]=changes[id]
	s.trail=[{},{}]
	Recon.update(a,s,1)
	g.red=Plan.blank(s,1)
	return g

func _run(g:Game,p:Dictionary={})->Dictionary:
	check(g.advance(Plan.blank(g.state,0) if p.is_empty() else p),"A legal turn resolves")
	return g.history.back()

func _terrain():
	var b:=_plain()
	for y in 32:b.tiles[at(12,y)]=0
	check(not Arena.new("battle",0,b).err.is_empty(),"Isolated bases cannot deploy")
	b.tiles[at(12,14)]=6
	var a:=Arena.new("battle",0,b)
	check(a.err.is_empty() and at(12,14) in a.route(b.marks[0],b.marks[2]),"Must drive over the repaired bridge")
	b.tiles[at(12,14)]=0
	check(a.board.tiles[at(12,14)]==6,"Match owns a private map")
	check(a.cost(at(12,14),3)==10,"Rain does not raise bridge costs")
	b=_plain()
	b.tiles[at(8,8)]=5
	b.tiles[at(9,8)]=16
	b.tiles[at(8,9)]=23
	b.tiles[at(8,10)]=43
	b.tiles[at(9,10)]=8
	a=Arena.new("battle",0,b)
	check(a.expense(at(7,9),at(8,9),0)==16 and a.expense(at(8,9),at(7,9),0)==10,"Only uphill travel costs extra")
	check(a.expense(at(8,8),at(9,8),3)>a.expense(at(8,8),at(9,8),0),"Wet fords slow down traffic")
	check(a.sight(2,at(8,10),0)>a.sight(2,at(8,9),0) and a.reach(2,at(8,10),0)>a.reach(2,at(8,9),0),"Hilltop advantage")
	check(a.cover(at(8,10)) and not a.direct(at(8,10),at(10,10)),"Adjacent tree gives cover and blocks shooting")
	check(not a.reachable(at(9,10)) and a.sight(1,at(7,9),5)<a.sight(1,at(7,9),0),"Trees and mist")
	var prev:=a.grid.revision
	a.configure(3)
	check(a.grid.revision>prev and is_equal_approx(a.grid.narrow.get_point_weight_scale(at(8,8)),2.6),"Rain updates path costs too")

func _draft():
	var g:=_stage()
	var red:=g.red.duplicate(true)
	var before:=g.state.duplicate(true)
	var o:=Orders.new(g,Plan.blank(g.state,0))
	o.select(1)
	check(o.tap(at(20,4)) and o.walks[1].stop==at(10,4),"Eight road cells for scout")
	check(o.travel_rounds()==3,"18 road steps take three rounds at eight steps each")
	check(not o.issue("via") and o.tap(at(2,6)) and at(2,6) in o.walks[1].path,"Exact waypoint")
	check(o.issue("undo") and o.draft.orders[1].via==-1,"Undo route")
	check(o.issue("state",Stance.GUARD) and o.walks[1].stop==at(6,4),"Guard moves half speed")
	check(o.travel_rounds()==5,"Four steps a round in guard posture")
	check(o.issue("art",Art.SPECIAL) and o.walks[1].stop==at(8,4),"Extra movement before guard penalty")
	check(o.travel_rounds()==4,"One special gives six steps this round, then four per round")
	check(o.issue("state",Stance.WATCH) and o.walks[1].path.size()==1,"Watch stays in place")
	check(o.travel_rounds()==0,"Stationary orders have no travel time")
	check(not o.issue("target",7) and not o.tap(-1),"Hidden target and off-map taps refused")
	o.select(3)
	check(not o.issue("state",Stance.ESCORT),"Truck cannot follow itself")
	for shape in 4:
		o.issue("form",shape)
		check(not Plan.normal(g,o.draft,0).is_empty(),"Legal squad suggestion")
	check(g.state==before and g.red==red,"Planning never pays, scouts or changes opposing orders")
	var p:=Plan.blank(g.state,0)
	p.orders[3].stance=Stance.ESCORT
	check(not g.advance(p) and g.history.is_empty(),"No recursive follow plan on direct submission")
	g.state.stock[0]=1
	check(not g.advance(o.draft) and g.state.stock[0]==1,"Cannot overspend by submitting directly")
	var a:=g.area
	g=_stage({1:at(5,7)},M.CAPTURE,{},0,1)
	p=Plan.blank(g.state,0)
	p.orders[1].to=at(23,7)
	check(Plan.route(g,p,1).budget==100,"Unlocked wheels")
	g.state.load[1]=1
	g.state.life[1]=4
	check(Plan.route(g,p,1).budget==80 and a.scale==1,"Damage and cargo both slow movement")

func _vision():
	var b:=_plain()
	b.tiles[at(12,11)]=8
	var g:=_stage({1:at(10,11),5:at(13,11)},M.CAPTURE,b)
	check(5 not in g.state.seen[0],"Concealed by trees at close range")
	var probe:=Orders.new(g,Plan.blank(g.state,0))
	probe.tap(at(13,10))
	check(probe.exposure().is_empty(),"A hidden enemy leaves no hint on the threat layer")
	var p:=Plan.blank(g.state,0)
	p.art=Art.SCAN
	p.point=at(14,11)
	var t:=_run(g,p)
	check(5 in g.state.seen[0] and g.state.stock[0]==2,"Balloon persists for next planning phase")
	check(t.shots.is_empty(),"Aerial sight does not shoot through trees")
	probe=Orders.new(g,Plan.blank(g.state,0))
	probe.tap(at(13,10))
	check(probe.exposure()==[5],"Now the last observed enemy can cover the intended stop")
	probe.issue("art",Art.SMOKE)
	probe.tap(at(13,11))
	check(probe.exposure().is_empty(),"Preview can test a smoke screen without reading opposing orders")
	g.red=Plan.blank(g.state,1)
	_run(g)
	check(5 not in g.state.seen[0] and Recon.memory(g.state,0)==[[at(13,11),2]],"Expired radar leaves a dated marker")
	g.state.cells[5]=at(25,11)
	Recon.update(g.area,g.state,4)
	check(Recon.memory(g.state,0)==[[at(13,11),2]],"Stale marker never follows a hidden vehicle")
	Recon.update(g.area,g.state,5)
	check(Recon.memory(g.state,0).is_empty(),"Forget after two decisions")
	g=_stage({},M.CRYSTAL)
	g.level=1
	var orders:=Staff.plan_red(g)
	g.state.cells[3]=at(2,24)
	g.state.load[3]=2
	Recon.update(g.area,g.state,1)
	check(3 not in g.state.seen[1] and orders==Staff.plan_red(g),"Opponent cannot track unseen cargo")
	g.state.cells[3]=at(25,23)
	Recon.update(g.area,g.state,1)
	check(Staff.plan_red(g).orders[1].to==g.state.cells[3],"Opponent reacts to a visible carrier")

func _beacons():
	var a:=Arena.new("armor",0,Field.source("armor",0,32,{}))
	var g:=Game.new(a,0,0,1)
	var s:=g.state
	s.seen[1]=[]
	var hidden:=Staff.plan_red(g)
	s.cells[0]=a.posts[0]
	s.cells[1]=a.posts[1]
	s.cells[2]=a.posts[1]-1
	check(Staff.plan_red(g)==hidden,"Vehicles under fog never move the opposing reserves")
	s.owners[0]=0
	check(Staff._beacons(a,s)==[0,1,0,2,0],"A public flag calls in support without moving wing sentries")
	s.owners[0]=-1
	s.seen[1]=[0,1,2]
	check(Staff._beacons(a,s)==[0,1,1,2,0],"Keep support on the busier wing")
	s.life[8]=0
	check(Staff._beacons(a,s)==[0,1,1,2,2],"Do not withdraw the last vehicle from the south")
	s.life[8]=Game.Squad.HEALTH[3]
	s.owners[0]=1
	s.seen[1]=[0,1]
	s.owners[2]=0
	check(Staff._beacons(a,s)==[0,1,1,2,2],"With the centre secured, reinforce both threatened wings")

	# Exercise the exact presets offered on the preparation page. A good
	# opening can win, but it should not solve every challenge on its own.
	var wins:=[0,0,0,0]
	var cases:=0
	for n in [32,64,128]:
		for index in Field.names("armor").size():
			a=Arena.new("armor",index,Field.source("armor",index,n,{}))
			cases+=1
			for pattern in Staff.SHAPES.size():
				g=Game.new(a,0,0,1,pattern)
				for turn in a.ceiling:
					if g.finished():break
					if not g.advance(g.start_plan()):break
				check(g.finished(),"Carried orders finish the beacon challenge")
				if g.result().won:wins[pattern]+=1
	for pattern in wins.size():
		check(wins[pattern]<cases,"Unchanged orders win every challenge for "+Staff.SHAPES[pattern])
	print("Beacon challenges won with unchanged orders across ",cases," fields: ",wins)

func _traffic():
	var g:=_stage({0:at(12,12),5:at(13,12)})
	var p:=Plan.blank(g.state,0)
	p.orders[0].to=at(16,12)
	g.red.orders[0].to=at(10,12)
	var t:=_run(g,p)
	check(t.after.cells==t.before.cells and t.halts[0]!="" and t.halts[5]!="","No head-on swaps")
	g=_stage({0:at(12,12),1:at(13,12)})
	p=Plan.blank(g.state,0)
	p.orders[0].to=at(15,12)
	t=_run(g,p)
	check(0 in t.detours and at(13,12) not in t.paths[0] and g.state.cells[0]==at(15,12),"Use a real detour around a teammate")
	g=_stage({0:at(10,12),6:at(16,12)})
	p=Plan.blank(g.state,0)
	p.orders[0].stance=Stance.WATCH
	g.red.orders[1].to=at(8,12)
	t=_run(g,p)
	check(t.watch.get(0)==6 and g.state.cells[6]==at(13,12),"Stop at first entry into sight and range")
	check(t.shots.filter(func(x):return x.from==0).size()==1,"A reaction is the only volley")
	g=_stage({0:at(10,12),6:at(16,12)})
	g.red.orders[1].to=at(12,12)
	p.art=Art.SMOKE
	p.point=at(12,12)
	t=_run(g,p)
	check(t.locks.is_empty() and t.shots.is_empty() and g.state.cells[6]==at(12,12),"Smoke blocks both fire and interception")

func _convoys():
	var g:=_stage({3:at(12,16),0:at(14,16),8:at(21,16),9:at(19,16)},M.CRYSTAL)
	var s:=g.state
	s.load[3]=2
	s.load[8]=2
	var p:=Plan.blank(s,0)
	p.orders[3]=Plan.at(at(17,16))
	var o:=Orders.new(g,p)
	check(Plan.blockers(s,0,o.walks)==[0],"Stationary teammate in the loaded truck's path")
	o.select(0)
	o.tap(at(13,16))
	check(Plan.blockers(s,0,o.walks)==[0],"The two routes meet head on")
	o.tap(at(14,17))
	check(Plan.blockers(s,0,o.walks).is_empty(),"Turning out clears the warning")
	o.issue("undo")
	s.load[3]=0
	check(Plan.blockers(s,0,o.walks).is_empty(),"No cargo warning for an empty truck")

	var red:=Plan.blank(s,1)
	red.orders[3]=Plan.at(at(15,16))
	red.orders[4]=Plan.at(at(22,16))
	var original:=red.duplicate(true)
	s.seen[1]=[]
	Staff._clear_road(g,red)
	var siding:int=red.orders[4].to
	check(red.orders[3]==original.orders[3] and g.area.distance(siding,s.cells[9])==1. and siding/32!=16,"Free the road by moving the teammate, keeping the truck's route")
	s.cells[1]=siding
	var fog:=original.duplicate(true)
	Staff._clear_road(g,fog)
	check(red==fog,"Hidden opposing vehicle cannot affect the siding choice")
	s.seen[1]=[1]
	var visible:=original.duplicate(true)
	Staff._clear_road(g,visible)
	check(visible.orders[4].to!=siding,"A known obstruction disqualifies the first siding")

func _combat():
	var g:=_stage({0:at(12,11),1:at(15,9),5:at(15,11)})
	var t:=_run(g)
	var h:Dictionary=t.hits.filter(func(x):return x.id==5).front()
	check(h.cross==2 and h.loss==8,"Two directions give one flanking bonus")
	g=_stage({0:at(12,11),1:at(13,11),5:at(15,11)})
	t=_run(g)
	h=t.hits.filter(func(x):return x.id==5).front()
	check(h.cross==0 and h.loss==6,"A convoy firing in line gets no flanking bonus")
	g=_stage({0:at(10,11),3:at(11,11),7:at(16,11)},M.CAPTURE,{},1,3)
	var p:=Plan.blank(g.state,0)
	p.orders[0].stance=Stance.GUARD
	p.art=Art.SPECIAL
	p.driver=3
	t=_run(g,p)
	check(t.hits.size()==1 and t.hits[0].shield==11 and t.hits[0].loss==0,"Shield, extra plate and adviser protect a neighbour")
	g=_stage({1:at(11,11),6:at(13,11)})
	g.state.life[1]=1
	g.state.life[6]=1
	g.state.load[1]=1
	t=_run(g)
	check(t.lost.get(1)==1 and not g.state.life[1] and not g.state.life[6] and g.state.disabled==1,"Both vehicles fire, a lost load does not count")
	t=_run(g,g.start_plan())
	check(g.state.life[1]==Game.Squad.HEALTH[1] and t.paths[1].count(at(11,11))==t.paths[1].size(),"Disabled for one complete turn")
	check(g.start_plan().orders[1].to==g.state.cells[1],"Returning scout waits for orders at the new position")
	g=_stage({1:at(11,11),4:at(12,11)},M.CAPTURE,{},2,5)
	g.state.life[1]=1
	p=Plan.blank(g.state,0)
	p.orders[1].stance=Stance.REST
	t=_run(g,p)
	check(t.fixes.size()==2 and t.fixes[0].gain==7 and t.fixes[1].gain==3 and g.state.life[1]==11,"Rest plus mechanic capped at full health")

func _depots():
	for side in 2:
		var g:=_stage({},M.CRYSTAL)
		var base:int=g.area.board.marks[side]
		var sign_:=1 if side==0 else -1
		var truck:=3+side*5
		var bay:Dictionary=g.area.bays[side]
		check(base+2*sign_ in bay and base+2*sign_-32 not in bay,"Delivery zone follows exact distance")
		# Close the inner lane. A bypass to the centre must not pull the
		# carrier back out of a valid unloading spot.
		g.state.cells[truck]=base+6*sign_
		g.state.cells[truck+1]=base+sign_
		g.state.load[truck]=2
		var p:=Plan.blank(g.state,0)
		g.red=Plan.blank(g.state,1)
		var team:Dictionary=g.red if side else p
		team.orders[3]=Plan.at(base)
		var t:=_run(g,p)
		check(t.after.cells[truck] in bay and t.delivery.get(truck)==2,"Unload despite a queued partner on either side")
		var via:int=base+3*sign_
		var path:=[base+2*sign_,via,base+2*sign_,base+sign_,base]
		check(Plan.unload_path(path,bay,-1).size()==1 and Plan.unload_path(path,bay,via)==path,"Honor an explicit detour before going home")
	var terrain:=_plain()
	var depot:int=terrain.marks[0]
	terrain.tiles[depot+1]=8
	var a:=Arena.new("battle",M.CRYSTAL,terrain)
	check(not a.bays[0].has(depot+1) and not a.bays[0].has(depot+2),"No unloading across an obstacle")

func _missions():
	var g:=_stage({0:at(16,16),5:at(17,16)})
	var t:=_run(g)
	check(t.held[0]==-2 and g.state.score==[0,0],"A contested flag does not score")
	g=_stage({0:at(16,16),1:at(16,15),5:at(17,16)})
	t=_run(g)
	check(t.secured==[0] and g.state.score==[1,0],"Occupying the centre with a partner secures it")
	g=_stage({0:at(16,15),3:at(16,16)},M.CRYSTAL)
	t=_run(g)
	check(t.pickups=={3:2} and g.state.score[0]==0,"Only one vehicle loads per depot, no victory until delivery")
	check(g.start_plan().orders[3].to==g.area.board.marks[0],"Return route after loading")
	for j in 3:
		g.red=Plan.blank(g.state,1)
		var p:=g.start_plan()
		p.orders[0].stance=Stance.ESCORT
		t=_run(g,p)
		if t.delivery:break
	check(t.delivery.get(3)==2 and g.state.score[0]==2 and g.state.protected_trip,"Escort and delivery on the map")
	g=_stage({1:at(5,16),3:at(5,15)},M.TRANSPORT)
	g.state.load[1]=1
	g.state.load[3]=2
	t=_run(g)
	check(g.result().won and g.state.lesson==1 and g.state.score==[3,0],"Complete three spans by delivery")
	g=_stage({},M.DEFENSE)
	var upcoming:=Game.Goals.forecast(g)
	t=_run(g)
	check(upcoming.size()==t.cloud_motion.size() and t.cloud_motion[0].trail==upcoming[0].trail,"Unintercepted cloud follows its forecast")
	g=_stage({2:at(16,16)},M.DEFENSE)
	g.state.clouds=[{"at":at(15,16),"gate":0},{"at":at(16,16),"gate":0}]
	t=_run(g)
	check(t.interceptors==[2] and not t.shots.any(func(x):return x.from==2),"One cannon cannot clear a whole wave or fire twice")

func _campaign_openings():
	# Presets introduce a plan. In challenge mode there must be an actual
	# choice to make and no unedited light-gear tour should earn all stars.
	for n in [32,64,128]:
		for chapter in Field.names("campaign").size():
			var a:=Arena.new("campaign",chapter,Field.source("campaign",chapter,n,{}))
			var wins:=0
			var name:="%s %d"%[a.name,n]
			for pattern in Staff.SHAPES.size():
				var g:=Game.new(a,0,0,1,pattern)
				for turn in a.ceiling:
					if g.finished() or not g.advance(g.start_plan()):break
				check(g.finished(),"Finish "+name)
				if g.result().won:wins+=1
				check(g.result().stars<3,"A three-star challenge takes more than an opening at "+name)
			check(wins<Staff.SHAPES.size(),"At least one deployment needs intervention at "+name)
			if chapter!=5:continue
			var split:=a.ceiling-4
			check(Game.Goals.waves(a,split,1)==[2,2,0] and Game.Goals.waves(a,split+1,1)==[1,1,1,1,2],"Fei River changes direction before the last wave")
			for turn in range(1,a.ceiling+1):
				check(Game.Goals.waves(a,turn,1).size()==Game.Goals.waves(a,turn,0).size(),"Concentration does not add clouds")

func _initialize():
	_terrain()
	_draft()
	_vision()
	_beacons()
	_traffic()
	_convoys()
	_campaign_openings()
	_combat()
	_depots()
	_missions()
	print("Field operations: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

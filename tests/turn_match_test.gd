extends SceneTree
const Orders=preload("res://core/turns/orders.gd")
const Records=preload("res://core/turns/records.gd")
const Match=Orders.Match
const Squad=Orders.Squad
const Field=Match.Field
var checks:=0
var errors:=0

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func desc(tab:String,i:int,n:=64)->Dictionary:
	return Field.read(tab,i,Field.source(tab,i,n,Field.World.create_map(n)))

func _map():
	var b:=Field.World.create_map(32,true)
	var f:=Field.read("battle",0,b)
	check(f.land==[0,0,0],"Empty grassland")
	for pair in [[21,1],[6,2],[2,4],[18,5]]:
		b.tiles[f.cells[1]]=pair[0]
		var next:=Field.read("battle",0,b)
		check(next.land[1]==pair[1],"Ground read at the actual crossing")
	for y in 32:b.tiles[16+y*32]=0
	check(Field.read("battle",0,b).has("error"),"A river cannot be crossed without a bridge")
	b.tiles[16+16*32]=6
	check(not Field.read("battle",0,b).has("error"),"A real bridge reconnects the three approaches")
	var wide:=Field.World.create_map(128)
	var before:=wide.duplicate(true)
	var other:=Field.read("battle",3,wide)
	check(other.n==128 and other.mode==3 and wide==before,"Read-only custom arena")
	# Only the central causeway reaches both bases. Passable dry land
	# across the water on either side must not count as a separate front.
	var split:=Field.World.create_map(128,true)
	for x in 128:
		split.tiles[63*128+x]=0
		split.tiles[65*128+x]=0
	check(Field.read("battle",1,split).has("error"),"An isolated side island is not a usable front")
	for y in [63,65]:split.tiles[y*128+64]=6
	check(not Field.read("battle",1,split).has("error"),"Bridges make both outlying fronts playable")
	check(Field.weather(desc("campaign",1),2)==3 and Field.weather(desc("campaign",5),4)==0,"Rain and clearing fog")

func _plans():
	var game:=Match.new(desc("campaign",0))
	var d:=Orders.new(game,game.start_plan())
	var locked:=game.red.duplicate(true)
	var orig:=d.view.duplicate(true)
	check(d.view.sides[0].form==0 and d.view.sides[0].lines[1].formation==2,"Centre formation")
	d.selected=1
	check(not d.place(1) and not d.notice.is_empty() and d.undo.is_empty(),"No fourth pawn in a row")
	check(d.use(3,0) and d.view.sides[0].lines[0].skill==5 and d.view.stock[0]==1,"Skill cost preview")
	var held:=d.draft.duplicate(true)
	var predicted:=d.forecast(3)
	check(d.draft==held and d.undo.size()==1 and game.red==locked,"Inspecting four formations does not issue a command")
	check(d.form(3) and d.view==predicted and d.reverse(),"A formation preview is the real result")
	check(d.order(Squad.Order.REST) and d.draft.art==0 and d.view.sides[0].form<0,"Empty road cancels the skill and breaks formation")
	check(d.reverse() and d.draft.art==3 and d.reverse() and d.view==orig,"Undo restores exact prediction")
	check(d.form(1) and d.view.sides[0].form==1,"Wings")
	check(d.place(1) and not d.advice().is_empty(),"Manual assignment and hint")
	check(game.red==locked and game.stock[0]==3 and game.history.is_empty(),"Draft does not charge or reveal new red move")
	game.stock[0]=1
	check(not d.use(2,2) and not d.notice.is_empty(),"Cannot overdraw")
	var invalid:=d.draft.duplicate(true)
	invalid.art=3
	check(not game.advance(invalid) and game.number()==1,"Confirm independently checks cost")
	invalid.lanes.fill(2)
	check(not game.advance(invalid) and not game.advance(null),"Illegal or missing plan")
	for i in Squad.PATTERNS.size():
		var both:=Squad.formation(i)
		game.red=both.duplicate(true)
		var t:=game.preview(both)
		check(t.winners==[-1,-1,-1] and t.delta==[0,0],"Symmetry and ties")
	var mirror:=Squad.formation(0)
	game.red=mirror.duplicate(true)
	mirror.orders[0]=1
	var defended:=game.preview(mirror)
	check(defended.sides[0].lines[1].blocked==5 and defended.hp[0][0]==16,"Guard absorbs a real hit")
	game.hp[0][0]=1
	mirror.orders[0]=0
	check(game.advance(mirror) and game.hp[0][0]==0 and game.breakdowns==1,"Disabled for one round")
	var repair:=game.preview(mirror)
	check(repair.sides[0].lines[1].target!=0 and repair.hp[0][0]==16 and repair.sides[0].form<0,"Workshop turn")
	game.hp[0][0]=5
	mirror.orders[0]=2
	repair=game.preview(mirror)
	check(repair.hp[0][0]==10 and repair.stock[0]==4,"Rest recovers both hull and shared points")
	var armor:=Match.new(desc("armor",1),1,6)
	check(armor.stock[0]==5 and armor.preview(Squad.formation(1)).stock[0]==5,"Battery and point cap")
	for id in 3:
		var m:=Match.new(desc("campaign",0),id)
		var plan:=Squad.formation(0)
		plan.art=3
		m.hp[0][0]=8
		var v:=m.preview(plan)
		check(v.sides[0].skill==Squad.SPECIALS[id][0] and v.sides[0].spent==3,"Adviser special")
		if id==1:check(v.sides[0].lines[1].hit==0,"Group shield")
		if id==2:check(v.hp[0][0]>8,"Workshop repairs the lane")
	for land in 6:
		var who:int=Squad.FAVORITE[land]
		var q:=Squad.power(who,9,0,land,0,0,0,false)
		check(q.terrain==2,"Terrain advantage "+Field.TERRAIN[land])
		check(not Squad.effect(Squad.TRICKS[land]).is_empty(),"Readable local tactic")

func _missions():
	for n in [32,64,128]:
		var example:=Match.new(desc("campaign",1,n))
		var wing:=Squad.formation(1)
		wing.art=Squad.Art.SPECIAL
		var contest:=example.preview(wing)
		wing.orders[0]=Squad.Order.GUARD
		var cover:=example.preview(wing)
		check(contest.sides[0].lines[1].total==8 and contest.sides[1].lines[1].total==7 and contest.cargo[1]==0,"Guide example starts with an 8 to 7 lead")
		check(cover.winners[1]==-1 and cover.cargo[1]==-1 and cover.sides[0].lines[1].blocked==4 and cover.hp[0][0]-contest.hp[0][0]==4,"Cover protects four points at the cost of the middle delivery")
	var game:=Match.new(desc("campaign",1))
	var plan:=Squad.formation(0)
	game.red=Squad.formation(1)
	check(game.advance(plan) and game.cargo[1]==0 and game.score[0]==0,"Loading is not delivery")
	game.red=plan.duplicate(true)
	check(game.advance(plan) and game.cargo[1]==0 and game.score[0]==0,"A tie holds cargo in place")
	game.red=Squad.formation(1)
	check(game.advance(plan) and game.cargo[1]<0 and game.score[0]==1 and game.lesson_turn==3,"Actual delivery and historical challenge")
	var hold:=Match.new(desc("campaign",2))
	hold.red=plan.duplicate(true)
	check(hold.advance(plan) and hold.score==[4,0],"Holding a tied crossing stops clouds")
	var duel:=Match.new(desc("armor",0))
	duel.red=Squad.formation(1)
	check(duel.advance(plan) and duel.score==[0,1],"Signals require winning two roads")
	var bridge:=Match.new(desc("battle",3))
	bridge.score[0]=2
	bridge.cargo=[0,0,0]
	bridge.red=Squad.formation(0)
	bridge.red.orders.fill(Squad.Order.REST)
	check(bridge.advance(plan) and bridge.score==[3,0] and bridge.finished(),"Simultaneous deliveries stop at a complete bridge")
	check(bridge.lesson_turn==1 and bridge.result().stars==3,"Delivering from separate routes counts for the lesson")
	var clouds:=Match.new(desc("battle",2))
	var resting:=Squad.formation(0)
	resting.orders.fill(Squad.Order.REST)
	check(clouds.advance(resting) and not clouds.finished() and clouds.score[1]==4,"Four clouds are still playable")
	check(clouds.advance(resting) and clouds.finished() and not clouds.result().won,"Fifth cloud ends defense immediately")
	var practice:=Match.new(desc("battle",4))
	for i in 6:
		plan.art=3
		check(practice.advance(plan) and practice.stock[0]==5 and practice.history.back().sides[0].after==5,"Free play has a fresh budget")
	check(practice.finished() and practice.result().stars==0,"No rewards for practice")

func _equipment():
	var f:=desc("campaign",1)
	var plan:=Squad.formation(0)
	var game:=Match.new(f,0,1)
	var v:=game.preview(plan)
	check(v.sides[0].units[1].kit==1,"Wheels aid a side road")
	game.kit=2
	game.cargo[1]=0
	v=game.preview(plan)
	check(v.sides[0].units[3].kit==2 and v.sides[1].units[3].kit==0,"Rack helps only with blue cargo")
	game.kit=3
	plan.orders[0]=1
	v=game.preview(plan)
	check(v.sides[0].lines[1].shield==7,"Guard plate adds two shield points")
	game.kit=4
	v=game.preview(plan)
	check(v.sides[0].units[2].kit==1,"Scope helps the central cannon")
	game.kit=5
	game.hp[0][0]=3
	plan.orders[0]=2
	check(game.preview(plan).hp[0][0]==11,"Toolbox improves rest without exceeding full durability")
	check(Squad.power(1,11,0,0,3,0,0,false).weather==-1 and Squad.power(2,11,0,0,5,0,0,false).weather==-1,"Rain and fog have measurable penalties")
	check(Squad.power(0,16,0,2,4,0,0,false).weather==1 and Squad.power(4,10,0,3,2,0,0,false).weather==1,"Snow and night can help")

func _campaigns():
	# One gear-free path through each short campaign. Each step records
	# formation, skill, road and, optionally, the vehicle covering the front.
	var routes:=[
		[[0,3,0],[1,0,0],[3,1,0],[0,2,1,1],[1,1,2,1]],
		[[1,3,1],[1,1,2],[0,1,1],[1,1,1],[2,1,1]],
		[[3,2,1],[3,0,0],[1,0,0],[2,3,1],[3,0,0]],
		[[0,1,1],[2,3,0],[1,0,0],[3,2,1],[0,1,1,0]],
		[[3,3,0],[1,0,0],[3,1,1],[0,2,1],[1,1,0]],
		[[2,0,0],[2,3,2],[0,0,0],[3,1,1],[2,0,0]]]
	var book:={}
	for i in routes.size():
		var game:=Match.new(desc("campaign",i,32))
		for step in routes[i]:
			var plan:=Squad.formation(step[0])
			plan.art=step[1]
			plan.target=step[2]
			if step.size()>3:plan.orders[step[3]]=Squad.Order.GUARD
			check(game.advance(plan),"Playable campaign decision")
		check(game.finished() and game.lesson_turn and game.result().stars==3,"Three stars attainable in "+game.field.name)
		check(Records.settle(book,game) and Records.unlocked(book,i+1),"Each campaign grants its own component")
		var original:=game.history.duplicate(true)
		for t in game.history:
			var branch:=Records.before_turn(game,t.no)
			check(branch.preview(t.plans[0])==t,"Identical replay starting point, including cargo, stock and AI")
			check(branch.advance(Squad.formation(0)) and game.history==original,"Another plan leaves the original history untouched")
		check(Records.before_turn(game,0)==null and Records.before_turn(game,6)==null,"Out-of-range turns are not replayable")

func _save():
	var game:=Match.new(desc("campaign",1))
	check(game.advance(game.start_plan()),"One real turn")
	var pick:=Squad.formation(2)
	pick.art=1
	var raw:Dictionary=JSON.parse_string(JSON.stringify(Records.pack(game,pick)))
	var restored:=Records.restore(raw,"campaign",false)
	check(not restored.is_empty() and restored.game.history==game.history and restored.draft==pick,"JSON preserves orders and pending decisions")
	check(Records.restore(raw,"campaign",true).is_empty() and Records.restore(raw,"armor",false).is_empty(),"Reject slot or purpose mismatch")
	for key in ["version","map","terrain","height","lanes","orders","cost","captain","level","kit","draft","excess","fractional","type"]:
		var bad:=raw.duplicate(true)
		match key:
			"version":bad.version=99
			"map":bad.field.map=[]
			"terrain":bad.field.land[1]=null
			"height":bad.field.cells[2]=bad.field.cells[1]
			"lanes":bad.moves[0].lanes=[1,1,1,1,1]
			"orders":bad.moves[0].orders=[]
			"cost":bad.moves[0].art=19
			"captain":bad.captain=8
			"level":bad.level=-1
			"kit":bad.kit={}
			"draft":bad.draft.target=-2
			"excess":bad.moves.resize(7)
			"fractional":bad.moves[0].target=.5
			"type":bad.moves[0]=42
		check(Records.restore(bad,"campaign",false).is_empty(),"Discard only malformed "+key)
	var old:={"armor":{"enabled":1},"campaign":{"options":{"kit":6,"chapter":39}}}
	check(not Records.enabled("old","armor") and not Records.enabled(null,"campaign"),"Optional book can be absent or corrupt")
	check(Records.shared_choices("campaign",{"level":2,"chapter":3,"field_size":32,"slot":0})=={"chapter":3,"field_size":32},"Only compatible navigation data crosses modes")
	for number in [32,64,128]:
		var saved:Dictionary=JSON.parse_string(JSON.stringify({"field_size":number}))
		check(Field.World.field_size(saved)==number,"JSON restores the selected size "+str(number))
		check(Records.options({"armor":{"options":saved}},"armor",{},0).field_size==number,"Drill uses restored field size")
	for invalid in [true,"128",128.1,32.1,-1,0,96,512,NAN,INF,null,{},[]]:
		check(Field.World.field_size({"field_size":invalid})==64,"Reject unsupported size "+str(invalid))
	check(not Records.enabled(old,"armor"),"Only a boolean can choose the new mode")
	var prefs:=Records.options(old,"campaign",{},0)
	check(prefs.kit==0 and prefs.chapter==0,"Invalid stage and unearned equipment ignored")
	check(not Records.settle(old,game) and not old.has("stars"),"No partial awards")

func _sweep():
	for tab in Records.KEYS:
		for i in Field.names(tab).size():
			for n in [32,64,128]:
				var field:=desc(tab,i,n)
				check(not field.has("error") and field.cells.size()==3,"Three connected lanes")
				for level in 2:
					for captain in 3:
						var game:=Match.new(field,captain,(i+level)%7,level)
						while not game.finished():
							var p:=Squad.formation((game.number()+i+captain)%4)
							p.orders[(game.number()+i)%5]=game.number()%3
							p.target=(i+game.number())%3
							p.art=(game.number()+captain)%4
							if not game.legal(p):p.art=0
							var forecast:=game.preview(p)
							var enemy:Dictionary=game.red
							check(Squad.can_cast(enemy,enemy.art,enemy.target,game.hp[1],game.stock[1],field.land[enemy.target]).is_empty(),"Legal opposing move")
							if not game.advance(p):
								check(false,"Valid move accepted")
								break
							check(forecast==game.history.back() and game.score==forecast.score and game.hp==forecast.hp,"Resolution matches preview")
							for side in 2:
								check(game.stock[side]>=0 and game.stock[side]<=5,"Shared points bounded")
								for id in 5:
									check(game.hp[side][id]>=0 and game.hp[side][id]<=Squad.HEALTH[id],"Hull bounded")
						check(not game.advance(game.start_plan()),"Game cannot advance after settlement")
						var replay:=Records.restore(JSON.parse_string(JSON.stringify(Records.pack(game))),tab,true)
						check(not replay.is_empty() and replay.game.history==game.history and replay.game.result()==game.result(),"Replay from decisions alone")
						var book:={}
						var reward:=Records.settle(book,game)
						check(book[tab].has("last") and not Records.settle(book,game),"Idempotent settlement")
						if reward:check(tab=="campaign" and Records.unlocked(book,i+1),"Campaign part stays unlocked")

func _initialize():
	_map()
	_plans()
	_missions()
	_equipment()
	_campaigns()
	_save()
	_sweep()
	print("Turn matches: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

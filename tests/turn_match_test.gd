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
	var practice:=Match.new(desc("battle",4))
	for i in 6:
		plan.art=3
		check(practice.advance(plan) and practice.stock[0]==5,"Free play has a fresh budget")
	check(practice.finished() and practice.result().stars==0,"No rewards for practice")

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
	check(not Records.enabled(old,"armor"),"Only a boolean can choose the new mode")
	var prefs:=Records.options(old,"campaign",{},0)
	check(prefs.kit==0 and prefs.chapter==0,"Invalid stage and unearned equipment ignored")
	check(not Records.settle(old,game) and not old.has("stars"),"No partial awards")

func _sweep():
	for tab in Records.KEYS:
		for i in Field.names(tab).size():
			for n in [32,64]:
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
	_save()
	_sweep()
	print("Turn matches: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

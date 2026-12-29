extends SceneTree
## Verify the complete input ledger, including a custom terrain snapshot and
## visibility derived afresh on load. No outcome or hidden move is trusted.
const Journal=preload("res://core/turns/operations/journal.gd")
const Game=Journal.Game
const Field=Journal.Field
const Arena=Game.Arena
const Plan=Game.Plan
const Records=Journal.Records
const M=Arena.M
var checks:=0
var errors:=0

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func _json(value:Dictionary)->Dictionary:
	return JSON.parse_string(JSON.stringify(value))

func _example():
	# A repeatable, light-gear Guandu lesson, also exercised via UI taps.
	var a:=Arena.new("campaign",1,Field.source("campaign",1,32,{}))
	var game:=Game.new(a,0,0,0,2)
	for turn in 8:
		var plan:=game.start_plan()
		if turn==4:plan.orders[0].stance=Plan.Stance.ESCORT
		check(game.advance(plan),"Escort demonstration, turn %d"%(turn+1))
	check(game.finished() and game.state.score==[4,3] and game.result().stars==3,"Escorted freight wins without losing a vehicle")
	var expected:=game.history.duplicate(true)
	var draft:=Journal.pack(game)
	check(not draft.has("map") and not draft.has("score") and draft.log.size()==8,"Built-ins save only choices")
	var alt:=Journal.before(game,4)
	var change:Dictionary=game.history[4].plans[0].duplicate(true)
	change.orders[0].stance=Plan.Stance.REST
	check(alt.advance(change) and alt.history[4].plans[1]==expected[4].plans[1],"Same red orders in the alternative")
	check(alt.state!=expected[4].after and expected==game.history and game.area!=alt.area,"Alternative never mutates actual history or route cache")
	var alone:Dictionary=game.history[4].plans[0].duplicate(true)
	alone.orders[0].stance=Plan.Stance.MOVE
	var cases:=Journal.project(game,4,alone)
	check(cases.size()==2 and cases[0].history==expected and cases[1].state.score==[4,3],"Both loaded vehicles stay in the unloading area")
	check(cases[1].result().stars==2 and cases[1].history[7].delivery.get(3)==2,"A solo delivery wins without the escort star")
	cases=Journal.project(game,4,change)
	check(cases[1].state.score==[4,2] and cases[1].history.size()==7 and cases[1].result().stars==2,"Rest clears the route earlier but forgoes the escort star")
	check(cases[0].history[5].after.score==cases[1].history[5].after.score and cases[0].history[6].after.score!=cases[1].history[6].after.score and game.history==expected,"The consequences emerge later, original replay untouched")
	check(Journal.project(alt,2,change).is_empty(),"Cannot simulate secret future rounds in a live match")
	check(Journal.before(game,-1)==null and Journal.before(game,8)==null,"Reject impossible replay indices")
	var book:={"campaign":{"resume":{"old":1},"last":{"old":2},"map_resume":{}}}
	check(Journal.settle(book,game) and not Journal.settle(book,game),"New adviser module awarded once")
	check(book.campaign.resume.old==1 and book.campaign.last.old==2 and not book.campaign.has("map_resume"),"Preserve independent drill history")
	check(Records.map_best(book,"campaign",1)==3 and not Records.best(book,"campaign",1) and Records.unlocked(book,2),"Share equipment without rewriting different results")
	var read:=Journal.restore(_json(book.campaign.map_last),"campaign",true)
	check(not read.is_empty() and read.game.history==expected,"All events, including the intervening rainy turns, reconstruct")
	check(Journal.restore(draft,"campaign",false).is_empty() and Journal.restore(draft,"armor",true).is_empty(),"Wrong slot or game")
	check(Journal.options(book,"campaign",{"kit":5,"chapter":12,"pattern":4,"level":-1},0).kit==0,"Unknown choices cannot equip a locked part")
	for item in [{"rev":3},{"rev":false},{"tab":45},{"captain":.5},{"kit":8},{"index":6},{"n":128},{"n":96},{"n":256},{"pattern":-2},{"level":"bad"},{"log":[false]}]:
		var d:=draft.duplicate(true)
		d.merge(item,true)
		check(Journal.restore(d,"campaign",true).is_empty(),"Reject invalid field "+str(item.keys()))
	for item in [{"to":-1},{"to":3.5},{"via":false},{"aim":7},{"aim":"bad"},{"via":{}},{"stance":null}]:
		var d:=draft.duplicate(true)
		d.log[0].orders[0].merge(item,true)
		check(Journal.restore(d,"campaign",true).is_empty(),"Reject malformed or unseen order")
	var overflow:=draft.duplicate(true)
	overflow.log.resize(21)
	check(Journal.restore(overflow,"campaign",true).is_empty(),"Bounded replay length")
	overflow=draft.duplicate(true)
	overflow.log.append(game.start_plan())
	check(Journal.restore(overflow,"campaign",true).is_empty(),"No choices accepted after result")

func _beacon_lesson():
	# At Pine Shoals one shield draws support away from the northern beacon.
	# At Ice Port it is the scout's timely southern detour that matters.
	for island in [0,2]:
		var n:=32 if island==0 else 64
		var a:=Arena.new("armor",island,Field.source("armor",island,n,{}))
		var game:=Game.new(a,0,0,1,1 if island==0 else 0)
		for turn in a.ceiling:
			if game.finished() or not game.advance(game.start_plan()):break
		var draft:Dictionary=game.history[0].plans[0].duplicate(true)
		draft.orders[0 if island==0 else 1].to=a.anchor(0 if island==0 else 2,0)
		var cases:=Journal.project(game,0,draft)
		check(cases.size()==2,"Compare a new opening with the original match")
		if cases.size()!=2:continue
		var trial:Game=cases[1]
		check(cases[0].history==game.history and trial.history[0].plans[1]==game.history[0].plans[1],"Changing the opening cannot reveal or change an existing red commitment")
		check(trial.result().stars==2 and trial.state.disabled>0,"Control both wings, but still have room to protect the vehicles")
		if island==0:
			check(game.state.score==[0,0] and trial.state.score==[1,0] and trial.state.lesson==4,"One extra body in the middle opens both flanks in round four")
			for record in [game.history[2],trial.history[2]]:
				check(7 in record.after.seen[0],"Both lessons show the opposing cannon on turn three")
			check(game.history[2].after.cells[7]!=trial.history[2].after.cells[7],"Visible response to the shield's change of route")
		else:
			check(game.state.score==[1,4] and trial.state.score==[4,0] and trial.state.lesson==6,"The scout reaches the southern beacon and secures the pair on turn six")

func _campaign_lessons():
	# Change one order after the team has already started moving. Later
	# turns carry forward both versions without spending additional points.
	for chapter in [4,5]:
		var water:bool=chapter==4
		var n:=64 if water else 32
		var a:=Arena.new("campaign",chapter,Field.source("campaign",chapter,n,{}))
		var game:=Game.new(a,0,0,1,0)
		for turn in a.ceiling:
			if game.finished() or not game.advance(game.start_plan()):break
		var index:=2 if water else 4
		var change:Dictionary=game.history[index].plans[0].duplicate(true)
		change.orders[0 if water else 4]=Plan.at(a.anchor(1,0))
		var snapshot:=Journal.pack(game)
		var runs:=Journal.project(game,index,change)
		check(runs.size()==2 and runs[0].history==game.history and Journal.pack(game)==snapshot,"Rewind the original campaign without modifying it")
		if runs.size()!=2:continue
		var other:Game=runs[1]
		check(not game.result().won and other.result().won,"An informed redeployment can turn the tide at "+a.name)
		if water:
			var turn:Dictionary=game.history[index]
			check(turn.before.load[8]==2 and turn.paths[9].back()!=turn.paths[9].front() and not turn.halts[8],"Repair vehicle makes room in the pass")
			check(game.state.score==[0,3] and other.state.score==[3,2] and other.result().stars==3,"North spring with support")
		else:
			check(game.state.score==[13,3] and other.state.score==[14,2] and other.result().stars==2,"Move the repair vehicle north one turn before the wave")
			check(game.history[index].after.score==other.history[index].after.score,"The decision pays off later, not immediately")

func _custom():
	var b:=Field.World.create_map(128)
	b.weather=3
	b.name="自己的小岛"
	b.units=[[0,1,b.marks[0]]]
	b.blueprints={"private":true}
	var a:=Arena.new("battle",3,Journal.terrain(b))
	var game:=Game.new(a)
	check(game.advance(game.start_plan()),"Large user map starts")
	var p:=game.start_plan()
	p.art=Plan.Art.SMOKE
	p.point=a.posts[1]
	var d:=_json(Journal.pack(game,p))
	check(d.map.units.is_empty() and not d.map.has("blueprints"),"Only terrain, never the family's models")
	b.tiles.fill(0)
	b.marks[1]=1
	b.weather=0
	var saved:=Journal.restore(d,"battle",false)
	check(not saved.is_empty() and saved.game.area.board.tiles==a.board.tiles and saved.game.area.board.marks==a.board.marks,"Later edits do not alter saved positions")
	check(saved.game.area.board.name=="自己的小岛" and saved.game.weather()==3 and saved.draft==p,"Save weather and a pending tactic")
	check(saved.game.history==game.history and saved.game.red==game.red,"Same contacts and upcoming opponent")
	d.map.tiles[55]=19
	check(Journal.restore(d,"battle",false).is_empty(),"Reserved terrain ID")
	d.map.tiles[55]=1
	d.map.marks[1]=d.map.marks[0]
	check(Journal.restore(d,"battle",false).is_empty(),"Duplicate landmarks")
	d.map.marks[1]=16400
	check(Journal.restore(d,"battle",false).is_empty(),"Out-of-map landmark")
	d.map.tiles.pop_back()
	check(Journal.restore(d,"battle",false).is_empty(),"Incomplete terrain")
	check(not Arena.new("battle",0,Journal.terrain({})).err.is_empty(),"Bad editor data gives a repair hint")

func _sweep():
	for tab in ["campaign","armor","battle"]:
		for n in [32,64,128]:
			for i in Field.names(tab).size():
				var b:=Field.source(tab,i,n,Field.World.create_map(n))
				var original:=b.duplicate(true)
				var a:=Arena.new(tab,i,b)
				check(a.err.is_empty() and a.starts.size()==10 and a.posts.size()==3,"Deployment at %s %d %d"%[tab,n,i])
				for level in 2:
					var g:=Game.new(a,(i+level)%3,0,level,(i+level)%4)
					for turn in a.ceiling:
						if g.finished():break
						var plan:=g.start_plan()
						var before:=g.state.duplicate(true)
						if not g.advance(plan):
							check(false,"Cannot continue "+str([tab,n,i,level,turn]))
							break
						var t:Dictionary=g.history.back()
						check(t.before==before and t.plans[0]==plan,"Immutable turn and draft")
						check(g.state.seen[0]==Game.Recon.contacts(a,g.state,0,g.weather()),"Sight is recomputed after weather, repair and occupations")
						for step in t.paths[0].size():
							var occupied:={}
							for id in 10:
								if not before.life[id]:continue
								var cell:int=t.paths[id][step]
								check(not occupied.has(cell) and a.reachable(cell),"Distinct road cells at all substeps")
								if step:
									var from:int=t.paths[id][step-1]
									check(from==cell or a.grid.narrow.are_points_connected(from,cell),"No teleports or diagonal moves")
								occupied[cell]=true
						for id in 10:
							check(g.state.life[id]>=0 and g.state.life[id]<=Game.Squad.HEALTH[id%5],"Capped repairs and hits")
						for side in 2:check(g.state.stock[side] in range(6),"Tactic ledger")
					check(g.finished() and not g.advance(g.start_plan()),"Terminal turn on every map")
					var save:=Journal.pack(g)
					var read:=Journal.restore(_json(save),tab,true)
					check(not read.is_empty() and read.game.history==g.history,"Every event survives serialization")
					if a.mode==M.FREE:check(not g.result().won and g.result().stars==0,"Practice awards no prizes")
					if a.mode==M.DEFENSE:
						var idle:=Game.new(a,0,0,level)
						for k in a.ceiling:
							if idle.finished():break
							check(idle.advance(Plan.blank(idle.state,0)),"Stand still")
						check(not idle.result().won,"Protecting the perimeter requires leaving the camp")
				check(b==original,"No scenario or editor mutation")

func _initialize():
	_example()
	_beacon_lesson()
	_campaign_lessons()
	_custom()
	_sweep()
	print("Field records: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

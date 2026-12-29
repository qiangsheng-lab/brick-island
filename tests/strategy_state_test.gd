extends SceneTree
## Snapshot integrity, paused routing and permanent retirement on a live stage.
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const A=preload("res://core/strategy/strategy_map.gd")
const S=preload("res://core/strategy/strategy_sim.gd")
const Records=preload("res://core/strategy/records.gd")
const Preview=preload("res://features/strategy/route_preview.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const People=preload("res://features/characters/people.gd")
var errors:=0
var checks:=0

func check(condition:bool,name:String):
	checks+=1
	if not condition:
		errors+=1
		push_error(name)

func _records():
	var work:={"title":"全地形","parts":S.R.Presets.starter()}
	for map in [S.Front.Missions.Fields.create(3,64),A.Armor.create(2,32),A.World.create_map(128,true),S.Front.Missions.Fields.create(2,128),A.Armor.create(1,128)]:
		var section:="campaign" if map.has("battlefield") else ("armor" if map.has("armor") else "battle")
		var game:=S.new()
		game.start(S.snapshot(A.make(map).map,2,S.R.personal(work)))
		check(game.issue("guard",[4]).is_empty(),"Record a real command")
		for t in 50:game.step()
		game.end_practice()
		var data:Dictionary=JSON.parse_string(JSON.stringify(game.snap))
		var previous:=data.duplicate(true)
		check(Records.valid(data,section),"Restore "+section)
		check(not Records.valid(data,"armor" if section!="armor" else "battle"),"Do not cross replay slots")
		var r:=S.new()
		r.start(data,true)
		for t in 52:r.step()
		check(data==previous and r.ticks==50 and r.events==game.events,"No persistent mutations during replay")
		for bad in ["mine","worker","weapon","cost","parts","command","time","version","building","population"]:
			var record:=data.duplicate(true)
			match bad:
				"mine":record.map.mines[1]=record.map.tiles.size()
				"worker":record.rosters[0].worker.actor.suit=7
				"weapon":record.rosters[1].heavy.guns=["unknown"]
				"cost":record.rosters[1].light.cost=-1
				"parts":record.rosters[0].custom.parts[0].kind="bad"
				"command":record.commands[0].ids[0]=-2
				"time":record.end_tick="now"
				"version":record.strategy_version=99
				"building":record.map.sites={"-1":"missing"}
				"population":record.map.spawns[1].clear()
			check(not Records.valid(record,section),"Reject "+bad)
		check(Records.valid(data,section),"Original slot intact")
	check(not Records.valid({},"battle") and Records.best({},{"mode":1,"n":64},0)==0,"Pre-strategy family")
	check(Records.best({"stars":{"64/3/1":3}},{"mode":1,"battlefield":3,"n":64},1)==3,"Medal lookup")
	check(Records.best({"stars":{"64/3/1":3}},{"mode":1,"battlefield":3,"n":32},1)==0,"No shared size record")

func _routes():
	var b:=S.create_map(32,true)
	b.mode=S.Modes.Id.CAPTURE
	b.marks[2]=522
	for j in 32:b.tiles[j*32+16]=6 if j==7 else 0
	var s:=S.new()
	s.start(S.snapshot(A.make(b).map,1))
	var preview:=Preview.new()
	var traffic:=s.traffic.owners.duplicate()
	var original:Dictionary=s.units[4].duplicate(true)
	check(not s.issue("move",[4],s.board.marks[1]).is_empty(),"Cannot park inside an HQ")
	for i in 4:check(s.issue("move",[4],439+i,"",true)=="","Four queued legs from guard")
	check(s.issue("move",[4],542,"",true)!="","Cap queued legs")
	preview.refresh(s)
	var legs:Array=preview.lines[4]
	check(legs.size()==4 and legs[0].path.has(7*32+16),"Real bridge crossing in preview")
	check(legs[1].path[0]==439 and legs[3].end==442,"Preview starts at prior destination")
	var corners:=Preview.bends(b,legs[0].path)
	check(corners.size()<legs[0].path.size() and corners.size()>=4,"Simplify without cutting corners")
	check(s.issue("move",[4],510)=="","Replace planned route")
	preview.refresh(s)
	check(preview.lines[4].size()==1 and preview.lines[4][0].end==510,"Latest order wins")
	s.logbook.undo()
	preview.refresh(s)
	check(preview.lines[4].size()==4 and s.traffic.owners==traffic and s.units[4]==original,"Preview and undo do not move actors")
	s.step()
	check(s.units[4].jobs.size()==4 and s.units[4].path==legs[0].path,"Executed route matches preview")
	preview.refresh(s)
	check(preview.lines.is_empty(),"No stale order traces")
	var u:Dictionary=s.units[4]
	s.integrity.impact(s,s.units[9],u,30)
	check(s.issue("service",[4])=="" and s.issue("service",[4])!="","One field repair per actor")

func vehicle(parts:Array)->Node3D:
	return Assembly.make(parts)

func person(actor:Dictionary)->Node3D:
	return People.make(actor)

func _retire():
	var stage:=Stage.new()
	root.add_child(stage)
	stage.init(self)
	var s:=S.new()
	s.start(S.snapshot(A.make(A.Armor.create(0,32)).map,1))
	stage.load_world(s.board)
	stage.apply_sim(s)
	var u:Dictionary=s.units[4]
	var root_node:Node3D=stage.pawns[4].root
	var original:=root_node.get_child_count()
	s.integrity.impact(s,s.units[9],u,1000)
	s.step()
	stage.apply_sim(s)
	check(not u.active and not root_node.visible and not stage.damage_fx._loose.is_empty(),"Last knock-out still sheds parts")
	s.step()
	stage.apply_sim(s)
	stage.between(s,.5)
	check(original>0 and root_node.get_child_count()==0,"Release eliminated vehicle meshes")
	check(s.units.size()==stage.pawns.size() and not stage.pawns[4].has("drive"),"Keep stable indexes for playback and audio")
	# An ordinary veteran and a discharged storm have neither charge nor
	# baseline HP. Only the storm should display the gold crown.
	var veteran:=s.spawn(1,"cloud",s.board.gates[1])
	veteran.max_hp+=10
	var storm:=s.spawn(1,"cloud",s.board.gates[1],true)
	storm.charged=false
	stage.apply_sim(s)
	var ordinary:int=stage.pawns[veteran.id].model.get_child_count()
	check(stage.pawns[storm.id].model.get_child_count()>ordinary,"A tougher ordinary cloud is still distinct from a spent storm")
	stage.queue_free()

func _initialize():_run.call_deferred()

func _run():
	_records()
	_routes()
	_retire()
	await process_frame
	print("Strategy state: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

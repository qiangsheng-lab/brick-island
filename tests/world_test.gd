extends SceneTree
## godot --headless -s res://tests/world_test.gd
## Tests use in-memory worlds exclusively; they do not touch user saves.
const Sim = preload("res://core/simulation/world_sim.gd")
const World = preload("res://features/map_editor/world.gd")
const Storage = preload("res://core/storage/storage.gd")
const Bricks = preload("res://shared/rendering/bricks.gd")
const Assembly = preload("res://shared/rendering/assembly.gd")
const People = preload("res://features/characters/people.gd")
const Code = preload("res://features/programming/code.gd")
const Lab = preload("res://features/test_drive/lab.gd")
var failures:=0
var checks:=0

class TestHost:
	var vault:=Storage.new()
	func saved_versions(): return vault.profile().versions
	func sound_enabled(): return false
	var data:Dictionary
	func _init():
		data=Storage.fresh()
		vault.store={"profiles":[{"versions":[],"trash":[],"work":data}],"active":0}
	func save(): pass
	func toast(_text): pass
	func go(_tab): pass
	func stats(parts=null): return Lab.analyze(data.parts if parts==null else parts)
	func rules(program=null): return Code.rules(data.program if program==null else program)
	func person(actor): return People.make(actor)
	func vehicle(parts): return Assembly.make(parts)

func _initialize(): call_deferred("_run")

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)

func _fixture(n:int,mode:int) -> Dictionary:
	var map:=Sim.create_map(n)
	map.mode=mode
	var rules:={"time":480,"goal":10,"pace":1.0,"route":0,"wave":15,"left":1.0,"right":1.0,
		"events":[{"when":"time","n":5,"action":"rain"},{"when":"score","n":1,"action":"blue"},{"when":"time","n":20,"action":"sun"}]}
	return {"map":map,"stats":{"speed":1.0,"grip":1.0},"rules":rules}

func _replay_matrix():
	for n in [32,64,128]:
		for mode in Sim.MODES.size():
			var start:=_fixture(n,mode)
			var a:=Sim.new()
			var b:=Sim.new()
			a.start(start)
			b.start(JSON.parse_string(JSON.stringify(start)))
			var title:="%d / %s  "%[n,Sim.MODES[mode]]
			check(a.stalled==0,title+"sample route blocked")
			for frame in (1200 if mode==4 else 4800):
				if not a.result.is_empty(): break
				a.step()
				b.step()
				if frame==49: check(a.weather==3,title+"timer event did not apply")
			check(a.result==b.result and a.ticks==b.ticks and a.events==b.events and a.score==b.score,title+"replay diverged")
			check(a.result.is_empty()==(mode==4),title+"unexpected termination")
			check(a.score[0]+a.score[1]>0,title+"no score")
			check(a._bonuses==1,title+"score event repeated or absent")

func _corner_cases():
	var test:=_fixture(32,0)
	for i in 32: test.map.tiles[i*32+12]=0
	test.stats.speed=0
	var sim:=Sim.new()
	sim.start(test)
	check(sim.stalled==2 and sim.paused_units==1,"broken path and stalled vehicle must be reported separately")
	test.map.tiles[16*32+12]=6
	sim.start(test)
	check(sim.stalled==0 and sim.paused_units==2,"bridge repair must restore routes")
	test=_fixture(32,2)
	test.map.units=[]
	test.rules.events=[]
	sim.start(test)
	for i in 600: sim.step()
	check(sim.score[1]==5 and sim.outcome==Sim.Outcome.BREACHED and sim.result=="云团闯关成功","unprotected tower-defense should leak clouds")
	test.map.units=[[0,2,17*32+7],[0,2,17*32+11],[0,2,17*32+14],[0,2,17*32+17]]
	sim.start(test)
	for i in 2000: sim.step()
	check(sim.outcome==Sim.Outcome.DEFENDED and sim.result=="蓝队守城成功","defended route should clear the last wave")
	test=_fixture(32,0)
	test.rules.route=1
	sim.start(test)
	check(sim.units[0].path.has(12*32+16),"upper path marker missing")
	test.rules.route=2
	sim.start(test)
	check(sim.units[0].path.has(20*32+16),"lower path marker missing")

func _run():
	_replay_matrix()
	_corner_cases()
	root.size=Vector2i(1440,900)
	var host:=TestHost.new()
	# An existing quick island must keep its coordinates and bookmarks.
	host.data.world=Sim.create_map(32)
	var page:=World.new()
	root.add_child(page)
	page.size=Vector2(1440,812)
	page.setup(host,"map")
	for frame in 3: await process_frame
	var id:=15*32+10
	var initial:=int(page.board.tiles[id])
	page._select_brush(0)
	var point:Vector2=page.canvas.position+page.stage.cam.unproject_position(page.stage.cell(id))
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=point
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	check(initial!=0 and int(page.board.tiles[id])==0,"single-finger release must paint the picked tile")
	page._restore(true)
	check(int(page.board.tiles[id])==initial,"undo failed")
	page._restore(false)
	check(int(page.board.tiles[id])==0,"redo failed")
	page._store_slot(1)
	page._new_map(64,true)
	page._load_slot(1)
	check(page.board.n==32 and page.board.tiles[id]==0,"map bookmark changed")
	page._use_building(-1)
	page._paint(id)
	check(page.board.tiles[id]==0 and page.board.sites.is_empty(),"A building must not fill the bookmarked river")
	page._select_brush(1)
	page._paint(id)
	page._paint(id+1)
	page._use_building(-1)
	page._paint(id)
	page._paint(id+1)
	check(page.board.sites.size()==2 and page.board.blueprints.size()==1,"building geometry should be shared")
	check(not Sim.passable(int(page.board.tiles[id])),"building should block movement")
	page._select_brush(1)
	page.changed=false
	page._paint(id)
	check(not page.board.sites.has(str(id)) and page.board.blueprints.size()==1,"terrain brush should erase only selected structure")
	page.changed=false
	page._paint(id+1)
	check(page.board.blueprints.is_empty(),"unused blueprint retained")
	page._restore(true)
	check(page.board.blueprints.size()==1,"undo building erase failed")
	page.tab="battle"
	page._draw_hud()
	host.data.program={"start":[["pace",35],["route",2],["goal",2]]}
	host.data.actor={"role":"驾驶员"}
	host.vault.checkpoint()
	host.data.program={}
	host.data.actor={}
	page._family_toggle()
	check(page.stage.pawns.size()==3,"other side visible before hand-off")
	page._launch()
	check(page.team==1 and page._modal!=null,"handoff screen missing")
	page._close_popup()
	page._use_work(0)
	page._launch()
	check(page.sim.goal==10,"team program changed global goal")
	check(page.sim.units[0].speed>page.sim.units[2].speed and page.sim.units[2].role=="驾驶员","team movement or role not isolated")
	check(page.sim.units[2].path.has(20*32+16),"team route not applied")
	page._toggle_pause()
	page._single_step()
	check(page.sim.ticks==1 and not page.playing,"single step did not pause")
	page._stop()
	host.data.world_replay=JSON.parse_string(JSON.stringify(host.data.world_replay))
	host.data.world_teams[1]={}
	host.vault.profile().versions.clear()
	host.data.parts=[]
	host.data.actor={"role":"机器人"}
	page._begin(true)
	check(page.sim.units[2].role=="驾驶员" and page.sim.units[0].speed>0,"replay depends on mutable work")
	check(page.sim.board.blueprints.size()==1,"saved structure missing from replay")
	page._stop()
	page.queue_free()
	await process_frame
	print("World checks: %d passed, %d failed"%[checks-failures,failures])
	quit(0 if failures==0 else 1)

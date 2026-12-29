extends "res://tests/support/ui_test.gd"
## Count work, not wall time. An identical field can reuse static geometry,
## while an editor stroke, replay of a different board or resize must not.
const Lab=preload("res://features/test_drive/lab.gd")
const Board=preload("res://core/simulation/world_sim.gd")
const Stage=preload("res://shared/rendering/world/world_stage.gd")

class TrackLab extends Lab:
	var builds:=0
	func _build_track():
		builds+=1
		super._build_track()

func _ground():
	var stage:=Stage.new()
	root.add_child(stage)
	stage.init(game)
	var map:=Board.create_map(32,true)
	stage.load_world(map)
	var floor_node:=stage.floor_root.get_child(0)
	var old_marks:=stage.landmarks.get_child(0)
	var other:=map.duplicate(true)
	other.weather=1
	other.marks[2]+=1
	stage.load_world(other)
	check(stage.floor_root.get_child(0)==floor_node,"Equal ground keeps the same batches")
	check(stage.landmarks.get_child(0)!=old_marks and stage._weather==1,"Markers and weather still change")
	other.tiles[0]=8
	stage.load_world(other)
	check(stage.floor_root.get_child(0)!=floor_node,"Mutable board cannot hide a terrain change")
	floor_node=stage.floor_root.get_child(0)
	var undo:=other.duplicate(true)
	other.tiles[0]=1
	stage.chunk(0,0)
	stage.load_world(undo,false)
	check(stage.floor_root.get_child(0)!=floor_node and stage.board.tiles[0]==8,"Undo after local paint")
	floor_node=stage.floor_root.get_child(0)
	stage.load_world(undo,true,false)
	check(stage.floor_root.get_child(0)!=floor_node,"A tactical diorama can request its own materials")
	stage.free()

func _driving():
	var lab:=TrackLab.new()
	root.add_child(lab)
	lab.size=Vector2(1440,812)
	lab.setup(game)
	lab.set_physics_process(false)
	var first:=lab.builds
	for j in 12:lab.slider.value=2*j
	await process_frame
	check(lab.builds==first+1 and lab.grade==22 and game.data.lab.grade==22,"One rebuild for the last slider value")
	lab.slider.value=10
	lab._play("auto")
	await process_frame
	check(lab.builds==first+2 and lab.running and game.data.lab.grade==10,"No stale deferred reset after Start")
	lab.slider.value=18
	lab._set_scene(1)
	await process_frame
	check(lab.builds==first+3 and lab.grade==0 and not lab.running,"Scene selection supersedes the queued slope")
	lab.free()

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	check(ThemeDB.get_default_theme().default_font==game.theme.default_font,"New controls start with the game font")
	await process_frame
	_ground()
	await _driving()
	await _tap("游戏乐园")
	await _tap("钢铁洪流")
	var p=game.page
	p.set_process(false)
	await _tap("远征")
	var floor_node:Node=p.stage.floor_root.get_child(0)
	await _tap("12 对 12")
	check(p.stage.floor_root.get_child(0)==floor_node and p.stage.pawns.size()==24,"Reinforce without rebuilding land")
	await _tap("开始对抗")
	check(p.stage.floor_root.get_child(0)==floor_node and p.stage.board==p.sim.board,"Start with new sim and same ground")
	p._stop()
	check(p.stage.floor_root.get_child(0)==floor_node and p.stage.pawns.size()==24,"Back to deployment with fresh units")
	var id:=floor_node.get_instance_id()
	await _tap("赤沙油田")
	check(p.stage.floor_root.get_child(0).get_instance_id()!=id,"Another field gets its own ground")
	await _tap("上局回放")
	check(p.stage.board.armor_index==0 and p.sim.units.size()==24 and p.replaying,"Replay restores its original field")
	p._stop()
	check(p.stage.board.armor_index==1 and p.stage.n==128,"Stop restores the chosen field")
	game.free()
	await process_frame
	print("Scene reuse: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

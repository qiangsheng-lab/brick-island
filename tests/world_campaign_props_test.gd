extends SceneTree
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Fields=preload("res://core/maps/world_battlefields.gd")
const Props=preload("res://shared/rendering/world/world_campaign_props.gd")
var checks:=0
var errors:=0

func _initialize():call_deferred("_run")

func check(ok:bool,why:String):
	checks+=1
	if not ok:
		push_error(why)
		errors+=1

func _pieces(root_node:Node3D)->int:
	var count:=0
	for batch in root_node.get_children():
		if batch is MultiMeshInstance3D:count+=batch.multimesh.instance_count
	return count

func _run():
	var stage:=Stage.new()
	root.add_child(stage)
	stage.init(self)
	var props:=Props.new()
	stage.history_props=props
	stage.add_child(props)
	var cargo_types:=[]
	for i in Fields.NAMES.size():
		var board:=Fields.create(i)
		var copy:=board.duplicate(true)
		stage.load_world(board)
		check(_pieces(stage.landmarks)>0,"Team gate houses are present")
		check(_pieces(props)>0 and props.get_child_count()<=3,"Scenery uses shared batches")
		if board.mode==2:
			check(stage._depot.get_child_count()==0,"No obstacle hides the clouds")
		else:
			check(_pieces(stage._crystals)>0,"Capture or collection objective visible")
		if board.mode==0:
			var pawn:=stage.pawn(0,3,{})
			var count:=_pieces(pawn.cargo)
			check(count>0 and count not in cargo_types,"Supply missions have distinct cargo")
			cargo_types.append(count)
			stage.remove_pawns()
		# Sum individual batches, including each ship, so that an omitted
		# decoration or an accumulation of stale batches is detectable.
		var total:=_pieces(props)
		var singles:=0
		for obj in board.scenery:
			props.setup({"battlefield":i,"n":board.n,"scenery":[obj]})
			var pieces:=_pieces(props)
			check(pieces>0,"Unknown decoration "+str(obj))
			singles+=pieces
		check(total==singles and stage._batches.is_empty(),"All instances flushed once")
		check(board==copy,"Art does not change paths or alter the start snapshot")
		await process_frame
	props.setup({})
	check(props.get_child_count()==0,"Leaving the campaign clears scenery")
	stage.free()
	print("Campaign scenery: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

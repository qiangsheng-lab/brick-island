extends SceneTree
## Verify the six parallel corridors and the same batched markers used by
## deployed tanks. No user data or running match is required.
const Fields=preload("res://core/maps/armor_fields.gd")
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Marks=preload("res://shared/rendering/armor_landmarks.gd")
const Placement=preload("res://core/maps/world_placement.gd")
var checks:=0
var errors:=0

# Read the actual marker bounds before they reach the multimesh. In headless
# runs the graphics driver does not retain per-instance transforms.
class ArenaStage extends Stage:
	var obstructed:=false
	var measuring:=false
	func redraw_marks():
		measuring=true
		super.redraw_marks()
		measuring=false
	func piece(p:Vector3,s:Vector3,color:String,model:int=0,angle:float=0):
		super.piece(p,s,color,model,angle)
		if not measuring or not armor_marks:return
		var u:=absf(cos(angle))
		var v:=absf(sin(angle))
		var half_x:=(u*s.x+v*s.z)*.5
		var half_z:=(u*s.z+v*s.x)*.5
		if p.x+half_x<Fields.launch(n,true)-1.5 or p.x-half_x>n-Fields.launch(n,true)+.5:return
		for z in Fields.tracks(n):
			if absf(p.z-z)<1.1+half_z:obstructed=true

func _initialize():
	call_deferred("_run")

func check(ok:bool,why:String):
	checks+=1
	if not ok:
		push_error(why)
		errors+=1

func _field(board:Dictionary,index:int):
	var n:=int(board.n)
	var mid:=n/2
	var rear:=Fields.launch(n,true)
	var front:=Fields.launch(n,false)
	var gap:=2 if n==32 else 3
	check(board==Fields.create(index,n),"Regenerating a field must preserve all terrain")
	check(board.name.length()==4 and board.name==Fields.NAMES[index],"Four-character arena name")
	check(n in [32,64,128] and board.tiles.size()==n*n and board.armor and board.armor_index==index,"Arena identity")
	check(board.units.is_empty() and board.mode==4 and board.weather==[0,1,4][index],"No default units left over")
	for z in n:
		for x in mid:
			var tile:int=board.tiles[z*n+x]
			check(tile==board.tiles[z*n+n-1-x],"Teams cross the same ground")
			check(tile>=0 and tile<120 and tile%20<=Sim.ICE,"Valid terrain")
			if tile%20 in [0,Sim.SHALLOW,Sim.ICE]:check(tile<20,"Water and ice stay at sea level")
	for id in board.marks:
		check(Placement.dry(board.tiles[id]) and Sim.y(board.tiles[id])==0,"Dry command and beacon pads")
	for lane in Fields.lanes(n):
		for x in range(mid-2,mid+2):
			check(board.tiles[lane*n+x]==3,"Unobstructed pad for each capture marker")
		for row in [lane-gap,lane+gap]:
			for x in [rear,front,n-1-front,n-1-rear]:
				var id:int=row*n+x
				check(Placement.deployment_error(board,id,0,0).is_empty(),"Vehicle spawn")
				check(Placement.dry(board.tiles[id]),"Spawn vehicles on dry land")
			for x in range(rear-1,n-rear+1):
				for z in range(row-1,row+2):
					var tile:int=board.tiles[z*n+x]
					check(tile in [1,2,3,4,5,Sim.ICE,Sim.SHALLOW,Sim.GRAVEL],"Full width of each route must be unobstructed")
			var crossing:Array=board.tiles.slice(row*n+front,row*n+mid-1)
			if lane!=mid:
				check(crossing.has([Sim.SHALLOW,Sim.GRAVEL,Sim.ICE][index]),"Flanks cross the featured terrain")
			else:check(not crossing.has(Sim.SHALLOW) and not crossing.has(Sim.ICE),"Dry middle route")

func _markers(stage:ArenaStage,board:Dictionary):
	var before:=board.duplicate(true)
	stage.obstructed=false
	stage.load_world(board)
	check(not stage.obstructed,"Buildings leave the full tank width clear")
	var marks:=stage.armor_marks
	check(is_instance_valid(marks) and not stage._depot and not stage._crystals,"No castle or crystals in tank mode")
	check(stage.landmarks.get_child_count()==1 and stage._batches.is_empty(),"Flush only armor scenery")
	var pieces:=0
	for child in marks.get_children():
		if child is MultiMeshInstance3D:pieces+=child.multimesh.instance_count
	check(pieces>160 and pieces<700 and marks.get_child_count()<=10,"Bound static scenery and ring batches")
	var lights:=marks._lights
	check(lights.instance_count==3*Marks.SEGMENTS and marks._labels.size()==3,"Three independent markers")
	for i in 3:
		var mark:Label3D=marks._labels[i]
		check(mark.text==["A","B","C"][i] and mark.position.x==(board.n-1)*.5 and mark.position.z==Fields.lanes(board.n)[i],"Correct label and lane")
		check(mark.modulate==Marks.NEUTRAL.lightened(.26),"Neutral before first tick")
	marks.sync([0,-1,1],[100,45,-100])
	check(marks._labels[0].modulate==Marks.SIGNALS[0].lightened(.26),"North captured by blue")
	check(marks._labels[1].modulate==Marks.NEUTRAL.lightened(.26),"Center still contested")
	check(marks._labels[2].modulate==Marks.SIGNALS[1].lightened(.26),"South captured by red")
	var partial:Vector2i=marks._states[1]
	marks.sync([0,-1,1],[100,-45,-100])
	check(partial!=marks._states[1],"Change ring direction even at the same absolute amount")
	marks.sync([-1,-1,-1],[0,0,0])
	check(marks._lights==lights and marks._labels[0].modulate==Marks.NEUTRAL.lightened(.26),"Replay resets markers in place")
	check(board==before,"No scene edits to saved terrain")

func _run():
	var stage:=ArenaStage.new()
	root.add_child(stage)
	stage.init(self)
	check(Fields.NAMES.size()==3,"Three vehicle arenas")
	for i in 3:
		check(Fields.create(i).n==64,"A large battlefield opens by default")
		for n in [32,64,128]:
			var board:=Fields.create(i,n)
			_field(board,i)
			_markers(stage,board)
			await process_frame
	stage.load_world(Sim.create_map())
	check(not stage.armor_marks and is_instance_valid(stage._crystals),"Normal objectives return outside armor battles")
	stage.free()
	print("Armor fields: ",checks," checks, ",errors," failures")
	quit(0 if errors==0 else 1)

extends SceneTree
## Project actual points on the visible deck and water surfaces. A camera
## angled toward a bank must not turn a tap on the river into a land edit.
const Sim=preload("res://core/simulation/world_sim.gd")

class TestStage extends "res://shared/rendering/world/world_stage.gd":
	# Inspect the geometry before batching, including on the headless driver.
	var rails:Dictionary={}
	func piece(p:Vector3,s:Vector3,color:String,model:int=0,angle:float=0):
		if color=="efb975":rails[Vector2i(roundi(p.x*100),roundi(p.z*100))]=s
		super(p,s,color,model,angle)

var stage:=TestStage.new()
var checks:=0
var failures:=0

func _initialize():call_deferred("_run")

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _pick(point:Vector3,expected:int):
	var actual:=stage.pick(stage.cam.unproject_position(point))
	check(actual==expected,"Point %s picked %d, expected %d at pitch %.2f yaw %.2f"%[point,actual,expected,stage.pitch,stage.yaw])

func _surfaces():
	const ID:=10*32+10
	var center:=Vector3(10,0,10)
	stage.focus=center
	stage.zoom=3
	for eye:Vector3 in [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT]:
		stage.yaw=atan2(eye.x,eye.z)
		var near:=ID+roundi(eye.x+eye.z*32)
		stage.board.tiles.fill(1)
		stage.board.tiles[near]=0
		for pitch in [.88,.38,1.56]:
			stage.pitch=pitch
			stage.update_camera()
			stage.board.tiles[ID]=6
			_pick(center+Vector3.UP*.1025-eye*.48,ID)
			_pick(center+eye*.49+Vector3.UP*.08,ID)
			stage.board.tiles[ID]=Sim.SHALLOW
			_pick(center+Vector3.UP*.015-eye*.49,ID)
			_pick(center+Vector3.UP*.015+eye*.49,ID)
			stage.board.tiles[ID]=0
			_pick(center-Vector3.UP*.18+eye*.48,ID)
			stage.board.tiles[ID]=41
			_pick(center+Vector3.UP*1.44,ID)
			_pick(center+eye*.5+Vector3.UP*.4,ID)
	_pick(Vector3(-5,0,-5),-1)

func _rails():
	const ID:=15*32+15
	var tiles:Array=stage.board.tiles
	tiles.fill(1)
	tiles[ID]=6
	for side:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var neighbor:=ID+side.x+side.y*32
		tiles[neighbor]=0
		stage.rails.clear()
		stage.chunk(0,0)
		var key:=Vector2i(1500,1500)+side*44
		var rail:=Vector3(.16,.14,1) if side.x else Vector3(1,.14,.16)
		check(stage.rails.size()==1 and stage.rails.get(key)==rail,"Rail protects the deep edge toward "+str(side))
		var eye:=Vector3(side.y,0,-side.x)
		stage.yaw=atan2(eye.x,eye.z)
		stage.pitch=.38
		stage.focus=Vector3(15,0,15)
		stage.update_camera()
		var edge:=stage.focus+Vector3(side.x,0,side.y)*.44
		_pick(edge+Vector3.UP*.51-eye*.4,ID)
		_pick(edge+Vector3.UP*.615,ID)
		tiles[neighbor]=Sim.SHALLOW
		stage.rails.clear()
		stage.chunk(0,0)
		check(stage.rails.is_empty(),"Wading path stays open toward "+str(side))
		tiles[neighbor]=1
	tiles[ID]=1
	tiles[32]=6
	tiles[31]=0
	stage.rails.clear()
	stage.chunk(0,0)
	check(stage.rails.is_empty(),"No row wrap when looking for water beside an edge bridge")

func _run():
	root.size=Vector2i(1440,900)
	root.add_child(stage)
	stage.init(null)
	stage.load_world(Sim.create_map(32,true))
	await process_frame
	_surfaces()
	_rails()
	stage.free()
	await process_frame
	print("World picking: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

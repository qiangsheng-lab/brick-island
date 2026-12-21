extends SceneTree
## Regenerate the picker illustrations with a 3D renderer:
## godot --audio-driver Dummy --script tools/scene_thumbs.gd
const Catalog=preload("res://shared/ui/catalog.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Maps=preload("res://core/maps/world_presets.gd")
const Courses=preload("res://core/maps/world_courses.gd")
const Lab=preload("res://features/test_drive/lab.gd")
const Track=preload("res://features/test_drive/lab_track.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const CELL=Vector2i(384,216)
var view:=SubViewport.new()

func _initialize():
	if DisplayServer.get_name()=="headless":
		printerr("Scene previews need a renderer")
		quit(1)
		return
	_render.call_deferred()

func _capture(sheet:Image,i:int,columns:int):
	await process_frame
	await RenderingServer.frame_post_draw
	var pic:=view.get_texture().get_image()
	pic.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
	pic.convert(sheet.get_format())
	sheet.blit_rect(pic,Rect2i(Vector2i.ZERO,CELL),Vector2i(i%columns,floori(float(i)/columns))*CELL)

func _render():
	view.size=CELL*2
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sheet:=Image.create(CELL.x*4,CELL.y*4,false,Image.FORMAT_RGB8)
	var stage:=Stage.new()
	view.add_child(stage)
	stage.init(self)
	var maps:=[Sim.create_map(),Sim.create_map(32,true)]
	for j in Maps.NAMES.size(): maps.append(Maps.create(j))
	maps.append(Sim.create_course())
	for j in Courses.NAMES.size(): maps.append(Courses.create(j))
	for i in maps.size():
		stage.load_world(maps[i])
		stage.yaw=.22
		stage.pitch=.76
		stage.zoom=1.67
		stage.update_camera()
		await _capture(sheet,i,4)
	stage.free()
	if sheet.save_png(Catalog.LAND_ART)!=OK:
		quit(1)
		return
	sheet=Image.create(CELL.x*3,CELL.y*2,false,Image.FORMAT_RGB8)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("c9eafb")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("eef7ff")
	env.environment.ambient_light_energy=.54
	view.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,-38,0)
	sun.light_energy=.47
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=165
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	view.add_child(sun)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	var kits:=Catalog.Bricks.presets()
	for i in Track.SCENES.size():
		var grade:int=Lab.DEFAULT_GRADES[i]
		var track:=Track.create(Lab.DEFAULT_LANES[i],grade,i)
		view.add_child(track)
		var car:=Assembly.make(kits[["极地探险车","闪电越野车","星际探测车","雪豹推土机","云梯消防车","矿山运载车"][i]])
		track.add_child(car)
		var z:float=[10,24,23,50,41,20][i]
		car.position=Vector3(0,Track.height_at(z,grade,i)+.15,z)
		car.rotation.x=-atan(Track.grade_at(z,grade,i))
		var target:=car.position+Vector3.UP*2.5
		camera.position=target+Vector3(-66,58,61)
		camera.look_at(target)
		camera.size=49 if i in [1,2,3,5] else 43
		await _capture(sheet,i,3)
		track.free()
	var err:=sheet.save_png(Catalog.ROAD_ART)
	view.free()
	quit(0 if err==OK else 1)

extends SceneTree
## godot --audio-driver Dummy --script tools/model_thumbs.gd
## One supersampled view per kit. Trim against visible pixels rather than the
## whole assembly box (the glider and the slim lighthouse have very different
## silhouettes), then leave enough transparent gutter for bilinear sampling.
const B := preload("res://shared/rendering/bricks.gd")
const Build := preload("res://shared/rendering/assembly.gd")
const COLS := 4
const CELL := Vector2i(320,240)
const GUTTER := 6

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Model previews need a renderer")
		quit(1)
		return
	_render.call_deferred()

func _render() -> void:
	var kits := B.presets()
	var sheet := Image.create(COLS*CELL.x,ceili(kits.size()/float(COLS))*CELL.y,false,Image.FORMAT_RGBA8)
	var vp := SubViewport.new()
	vp.size = Vector2i(896,896)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("ecf6ff")
	cam.environment.ambient_light_energy = .74
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_energy = .85
	sun.rotation_degrees = Vector3(-55,-14,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 128
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	vp.add_child(sun)
	var idx := 0
	for key in kits:
		var parts:Array = kits[key]
		var model := Build.make(parts)
		vp.add_child(model)
		var dims := Build.bounds(parts).size * Vector3(1,B.UNIT,1)
		var target := Vector3.UP*dims.y*.5
		var eye := Vector3(47,33,45)
		match key:
			"双塔城门","松林小屋": eye = Vector3(30,24,60)
			"海角灯塔": eye = Vector3(28,17,60)
			"飞翼滑翔机": eye = Vector3(37,58,48)
		cam.look_at_from_position(target+eye,target)
		cam.size = maxf(cam.basis.x.abs().dot(dims),cam.basis.y.abs().dot(dims))+1
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var frame := vp.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		var bounds := frame.get_used_rect()
		if not bounds.has_area() or not Rect2i(Vector2i.ONE,vp.size-Vector2i(2,2)).encloses(bounds):
			printerr("Empty or clipped preview for ",key)
			quit(1)
			return
		var pic := frame.get_region(bounds)
		var fit := Vector2(CELL-Vector2i.ONE*(2*GUTTER))/Vector2(bounds.size)
		var size := Vector2i(Vector2(bounds.size)*minf(fit.x,fit.y))
		pic.fix_alpha_edges()
		pic.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var origin := Vector2i(idx%COLS,floori(idx/float(COLS)))*CELL
		sheet.blit_rect(pic,Rect2i(Vector2i.ZERO,size),origin+(CELL-size)/2)
		model.free()
		idx += 1
	sheet.fix_alpha_edges()
	var error := sheet.save_png("res://assets/models.png")
	if error: printerr(error_string(error))
	else: print("Rendered ",idx," model previews.")
	quit(error)

extends SceneTree
## Regenerate with: godot --audio-driver Dummy --script tools/thumbs.gd
## Requires a renderer. Output has transparent padding for bilinear sampling.

const B := preload("res://shared/rendering/bricks.gd")
const ROWS := 2
const PALETTE := ["0cbb9f","ffb324","4665e8","ff7255","ff815b","02b5db","7658dc","fb608d","448de7","f6a921","7ec93b","1da9a6"]
const COLUMNS := B.THUMB_COLS
const CELL := B.THUMB_SIZE

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Thumbnails require an OpenGL display")
		quit(1)
		return
	call_deferred("_render")

func _render() -> void:
	var catalog := B.catalog()
	var keys := catalog.keys()
	var height := ceili(keys.size()/float(COLUMNS))
	var sheet := Image.create(CELL.x*COLUMNS,CELL.y*height,false,Image.FORMAT_RGBA8)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.size = CELL*Vector2i(COLUMNS,ROWS)
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = .84
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.08
	sun.rotation_degrees = Vector3(-64,-12,0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ROWS * 3.0
	cam.look_at_from_position(Vector3(32,28,24),Vector3.ZERO)
	for row in range(0,height,ROWS):
		var tray := Node3D.new()
		vp.add_child(tray)
		for j in ROWS:
			for i in COLUMNS:
				var n := (row+j)*COLUMNS+i
				if n >= keys.size():
					break
				var key: String = keys[n]
				var def: Dictionary = catalog[key]
				var tint: String = PALETTE[n%PALETTE.size()]
				match def.profile:
					"canopy": tint = "12b4df"
					"tree": tint = "1eac61"
					"light","scanner","sensor": tint = "24cdf9"
					"wheel","track": tint = "ffab16"
					"beacon","antenna": tint = "f44530"
					"link": tint = "505a6b"
					"bubble_cannon": tint = "ff587a"
					"frost_cannon": tint = "2596ff"
					"pulse_cannon": tint = "8851ed"
					"shield_emitter": tint = "19ce9e"
				var p := B.make(key,Color(tint))
				if def.role=="weapon" and key!="shield_emitter":
					p.rotation.y=.38 # Show the distinctive front of each launcher.
				var dims := Vector3(def.w,def.h*B.UNIT+.2,def.d)
				var view := p.basis.transposed()*cam.basis
				var width := view.x.abs().dot(dims)
				var tall := view.y.abs().dot(dims)
				var factor := minf(3.7/width,2.72/tall)
				p.scale = Vector3.ONE*factor
				p.position = cam.basis*Vector3(4*(i-COLUMNS*.5+.5),3*(ROWS*.5-j-.5),0)-Vector3.UP*factor*dims.y*.5
				tray.add_child(p)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var out := vp.get_texture().get_image()
		out.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(out,Rect2i(Vector2i.ZERO,vp.size),Vector2i(0,row*CELL.y))
		tray.free()
	sheet.fix_alpha_edges()
	var err := sheet.save_png(B.ATLAS_FILE)
	if err:
		printerr(error_string(err))
	else:
		print("Rendered ",keys.size()," parts into ",B.ATLAS_FILE)
	quit(err)

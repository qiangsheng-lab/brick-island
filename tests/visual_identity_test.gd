extends SceneTree
## Check actual imported art and generated parts, including the small Android
## icon masks. No game session or save is needed.
const Bricks := preload("res://shared/rendering/bricks.gd")
var failed := false

func check(ok:bool, title:String):
	if not ok:
		push_error(title)
		failed = true

func _check_mask(frame:Image,layer:String):
	# The exporter resizes 108 dp layers with Lanczos. Check the 66 dp
	# safe circle after filtering too, especially along the sprout tips.
	for width:int in [108,162,216,324,432]:
		var icon:=frame.duplicate() as Image
		icon.resize(width,width,Image.INTERPOLATE_LANCZOS)
		var center:=Vector2.ONE * (width-1) * .5
		var radius:=0.0
		for y in width:
			for x in width:
				if icon.get_pixel(x,y).a >= .01:
					radius=maxf(radius,center.distance_to(Vector2(x,y)))
		check(radius>0 and radius<=width*33.0/108.0,"%s outside safe circle at %d px"%[layer,width])

func _icons():
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg")==OK,"Android preset")
	var group := "preset.0.options"
	var main:String = ProjectSettings.get_setting("application/config/icon")
	check(cfg.get_value(group,"launcher_icons/main_192x192")==main,"Game and launcher mark agree")
	var art:Image = load(main).get_image()
	check(art.get_size()==Vector2i(512,512) and art.has_mipmaps(),"Full mark with filtered small sizes")
	check(art.get_pixel(0,0).a == 0 and art.get_pixel(256,256).a == 1,"Legacy icon has rounded corners")
	check(ProjectSettings.get_setting("application/boot_splash/show_image"),"Show custom boot artwork")
	check(ProjectSettings.get_setting("application/boot_splash/image")=="res://assets/launch/crossing.png","Show the island after the native icon")
	check(ProjectSettings.get_setting("application/boot_splash/stretch_mode")==4,"Cover the tablet during engine startup")
	check(cfg.get_value(group,"splash_screen/background_color") == ProjectSettings.get_setting("application/boot_splash/bg_color"),"Platform boot colors agree")
	for layer in ["background","foreground","monochrome"]:
		var src:String = cfg.get_value(group,"launcher_icons/adaptive_"+layer+"_432x432","")
		if not ResourceLoader.exists(src):
			check(false,layer+" icon missing")
			continue
		var frame:Image = load(src).get_image()
		check(frame.get_size()==Vector2i(432,432),layer+" size")
		if layer=="background":
			check(frame.detect_alpha()==Image.ALPHA_NONE,"Adaptive background is full bleed")
			continue
		_check_mask(frame,layer)
		if layer=="foreground":
			check(cfg.get_value(group,"splash_screen/icon")==src,"Shared splash foreground")
			var green:=0
			for y in range(96,148):
				for x in range(160,300):
					var pixel:=frame.get_pixel(x,y)
					if pixel.a>.8 and pixel.g>.6 and pixel.g>pixel.r+.06 and pixel.g>pixel.b+.18:
						green+=1
			check(green>500,"Green sprout above the hard hat")

func _parts():
	var unit := Bricks.socket_mesh()
	var geom := unit.surface_get_arrays(0)
	var points:PackedVector3Array = geom[Mesh.ARRAY_VERTEX]
	var tris:PackedInt32Array = geom[Mesh.ARRAY_INDEX]
	check(points.size()<=48 and tris.size()<=58*3,"Connector stays within the previous mesh budget")
	var outer := {}
	var inner := {}
	var recess := false
	for v in points:
		var radius := Vector2(v.x,v.z).length()
		if is_equal_approx(v.y,.5):
			if radius>.35: outer[v]=true
			else: inner[v]=true
		elif radius<.25 and v.y>-.5: recess=true
	check(outer.size()==6 and inner.size()==6 and recess,"Two hexagonal rims around a recessed floor")
	for i in range(0,tris.size(),3):
		var a := points[tris[i]]
		var b := points[tris[i+1]]
		var c := points[tris[i+2]]
		var cross := (b-a).cross(c-a)
		check(cross.length_squared()>1e-8,"No degenerate fitting triangles")
		check(cross.dot(geom[Mesh.ARRAY_NORMAL][tris[i]])<=.0001,"Clockwise outward winding")
	for key in ["brick_2x4","plate_2x4","tile_2x4","slope_2x4","round_1","round_2","round_3","round_4"]:
		var part := Bricks.make(key,Color.WHITE)
		var top:float = Bricks.catalog()[key].h*Bricks.UNIT
		var high := {}
		for v in part.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y>top+.19:high[v]=true
		var count:int = {"tile_2x4":0,"slope_2x4":2,"round_1":1,"round_2":0,"round_3":5,"round_4":12}.get(key,8)
		check(high.size()==12*count,key+" expected connector count")
		part.free()

func _initialize():
	_icons()
	_parts()
	quit(1 if failed else 0)

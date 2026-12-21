extends SceneTree
## Run after import with godot --headless -s res://tests/bricks_test.gd.
const Bricks := preload("res://shared/rendering/bricks.gd")
const Build := preload("res://shared/rendering/assembly.gd")
var failed := false

func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failed = true

func _initialize() -> void:
	var cat := Bricks.catalog()
	check(cat.size() >= 300,"Catalog lost pieces")
	if not ResourceLoader.exists(Bricks.ATLAS_FILE):
		push_error("Missing atlas. Run godot --headless --import first.")
		quit(1)
		return
	var atlas_image: Image = load(Bricks.ATLAS_FILE).get_image()
	for key in cat:
		var spec: Dictionary = cat[key]
		var node := Bricks.make(key,Color.WHITE)
		# Up to 0.212 above the nominal grid belongs to the interlocking
		# studs and sits inside the next course. The footprint stays exact.
		var freeboard := 0.0 if spec.role in ["track","gear","wheel","axle","pin","link"] else .212
		var footprint := AABB(Vector3(-spec.w*.5,0,-spec.d*.5),Vector3(spec.w,spec.h*Bricks.UNIT+freeboard,spec.d))
		check(spec.mass > 0 and not spec.name.is_empty(),key+": missing part data")
		for turns in ([0.,.08,.12,.25,.4] if spec.role in ["track","gear","wheel","axle"] else [0.]):
			Bricks.drive(node,turns)
			for geometry in node.get_children():
				if geometry is MeshInstance3D:
					verify_mesh(geometry.mesh,geometry.transform,footprint,key)
				elif geometry is MultiMeshInstance3D:
					var mm: MultiMesh = geometry.multimesh
					check(mm.instance_count==Bricks.LINKS,"incomplete tread loop")
					# The headless dummy driver returns identity for all GPU instances.
					for i in mm.instance_count:
						verify_mesh(mm.mesh,geometry.transform*Bricks.tread_transform(i,turns),footprint,key)
		node.free()
		var tile := Bricks.thumb(key) as AtlasTexture
		check(tile != null,key+": atlas missing. Run godot --headless --import")
		if tile and atlas_image:
			var used := atlas_image.get_region(Rect2i(tile.region)).get_used_rect()
			check(used.has_area() and used.position.x > 0 and used.position.y > 0 and used.end.x < Bricks.THUMB_SIZE.x and used.end.y < Bricks.THUMB_SIZE.y,key+": clipped or empty thumbnail")
	for key in Bricks.presets():
		var parts: Array = Bricks.presets()[key]
		var placed := []
		for p in parts:
			var issue := Build.problem([p],placed)
			check(issue.is_empty(),key+"/"+p.kind+" "+issue)
			placed.append(p)
		var island := [parts.pop_back()]
		while not parts.is_empty():
			var neighbors := []
			for p in parts:
				for q in island:
					if shares_face(Build.grid(p),Build.grid(q)):
						neighbors.append(p)
						break
			if neighbors.is_empty():
				check(false,key+": has floating pieces")
				break
			for p in neighbors:
				parts.erase(p)
			island=neighbors
	print("Checked ",cat.size()," parts and ",Bricks.presets().size()," assemblies.")
	quit(1 if failed else 0)

func verify_mesh(mesh: Mesh, t: Transform3D, footprint: AABB, key: String) -> void:
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds := footprint.grow(.001)
	for v in points:
		if not bounds.has_point(t*v):
			check(false,"%s vertex %s outside %s"%[key,t*v,footprint])
			break

func shares_face(a: AABB,b: AABB) -> bool:
	var overlap := a.end.min(b.end)-a.position.max(b.position)
	var areas := overlap.x*overlap.y + overlap.y*overlap.z + overlap.z*overlap.x
	return is_zero_approx(overlap[overlap.min_axis_index()]) and areas > 0

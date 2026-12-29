extends Node3D

# A battle viewport can keep its last rendered texture between changes. The
# operations table owns a separate viewport and schedules its own redraws.
signal frame_requested

const Modes = preload("res://core/simulation/game_modes.gd")
const CampaignProps = preload("res://shared/rendering/world/world_campaign_props.gd")
const StrategyProps = preload("res://shared/rendering/world/strategy_props.gd")
const ArmorTank = preload("res://shared/rendering/armor_tank.gd")
const ArmorLandmarks = preload("res://shared/rendering/armor_landmarks.gd")
var armor_marks:ArmorLandmarks
var history_props:CampaignProps
const Sim = preload("res://core/simulation/world_sim.gd")
const Actors = preload("res://shared/rendering/world/world_actors.gd")
const Surface = preload("res://shared/rendering/world/world_surface.gd")
const Props = preload("res://shared/rendering/world/world_props.gd")
const Weapons = preload("res://core/weapons/weapons.gd")
const WeaponFX = preload("res://shared/rendering/weapon_fx.gd")
const Drive = preload("res://shared/rendering/world/world_drive.gd")
const Assembly = preload("res://shared/rendering/assembly.gd")
const SHADES = [
	["27bbe0","37c9e6","2bbfe5","38c3e1"],
	["86cd6c","8bd66d","9dda75","98d66e"],
	["f8d382","f8dc90","f4d18b","f4d995"],
	["c1b6a5","b8af9f","beb39f","c5bbaa"],
	["eaf8ff","dcecf6","d6e6f5","e1f4ff"],
	["b4795d","c68c62","ba8365","a87856"]]
const GRAVEL_SHADES := ["819098","98a3a7","94a1ac","8a949d"]
const ICE_SHADES := ["8ad8fb","93ddff","81cff5","94dafa"]
var cam := Camera3D.new()
var sunlight := DirectionalLight3D.new()
var env := Environment.new()
var floor_root := Node3D.new()
var landmarks := Node3D.new()
var _depot:Node3D
var _crystals:Node3D
var structures := Node3D.new()
var pawn_root := Node3D.new()
var surface:=Surface.new()
var props:=Props.new()
var weapon_fx:=WeaponFX.new()
var damage_fx:=preload("res://shared/rendering/world/world_damage_fx.gd").new()
var _range_ring:Node3D
var _sockets:={}
var selection := Node3D.new()
var guidance := Node3D.new()
var _guide_token := ""
var pawns: Array=[]
var host
var board:Dictionary
var n:int
var zoom := 1.0
var yaw := 0.35
var pitch := 0.88
var focus := Vector3.ZERO
var _models: Array=[]
var _socket_index:int
var _batches := {}
var _chunks := {}
var _floor_tiles:Array=[]
var _particle_system:GPUParticles3D
var _material := StandardMaterial3D.new()
var _selected := -1
var _selection_radius := -1
var _blocked := false
var _weather := -1
var _engineered := 0

func init(controller):
	host = controller
	var world_env := WorldEnvironment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("dcf1f4")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e3f2ff")
	env.ambient_light_energy=0.75
	world_env.environment=env
	add_child(world_env)
	add_child(sunlight)
	sunlight.light_energy=0.9
	sunlight.rotation_degrees=Vector3(-50,-27,0)
	sunlight.shadow_enabled=true
	sunlight.shadow_opacity=0.38
	sunlight.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sunlight.directional_shadow_max_distance=550
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.near=0.2
	cam.far=800
	cam.current=true
	_material.vertex_color_use_as_albedo=true
	_material.vertex_color_is_srgb=true
	_material.roughness=0.68
	_models=[BoxMesh.new()]
	for ends in [[0.5,0.5,10],[0,0.5,7],[0.5,0,6],[0.5,0.5,18]]:
		var cyl := CylinderMesh.new()
		cyl.top_radius=ends[0]
		cyl.bottom_radius=ends[1]
		cyl.height=1
		cyl.radial_segments=int(ends[2])
		cyl.rings=0
		_models.append(cyl)
	for m in _models: m.material=_material
	_socket_index=_models.size()
	var fitting:=Assembly.Bricks.socket_mesh()
	fitting.surface_set_material(0,_material)
	_models.append(fitting)
	add_child(floor_root)
	add_child(landmarks)
	add_child(structures)
	add_child(pawn_root)
	add_child(surface)
	add_child(props)
	add_child(weapon_fx)
	add_child(damage_fx)
	add_child(selection)
	add_child(guidance)

func load_world(data:Dictionary, reset:bool = true, reuse_ground:=true):
	# The ground depends only on size and surface codes, unlike the markers,
	# sites, vehicles and weather. Compare a private copy, never board itself.
	var same_floor:bool=reuse_ground and n==int(data.n) and _floor_tiles==data.tiles
	n=int(data.n)
	_engineered=0
	board=data
	if reset:
		yaw=0.35
		pitch=0.88
		zoom=1.0
		focus=Vector3((n-1)*0.5,0.0,(n-1)*0.5)
	update_camera()
	set_weather(int(board.weather))
	if not same_floor:
		clear(floor_root)
		_chunks.clear()
		for z in range(0,n,16):
			for x in range(0,n,16):
				chunk(x,z)
		if reuse_ground:_floor_tiles=data.tiles.duplicate()
	redraw_marks()
	redraw_structures()
	if history_props:history_props.setup(board)
	select(-1)

func update_camera():
	var sz := get_viewport().get_visible_rect().size
	var aspect := sz.x / maxf(sz.y,1)
	var view := maxf(1.135 * (absf(sin(yaw))+absf(cos(yaw)))/maxf(aspect,0.1),sin(pitch)*1.04+0.36)
	cam.size= n * view / zoom
	cam.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*360
	cam.look_at(focus)
	frame_requested.emit()

func recenter():
	focus=Vector3((n-1)*0.5,0,(n-1)*0.5)
	yaw=0.35
	pitch=0.88
	zoom=1
	update_camera()

func on_plane(p:Vector2, h:float=0.0) -> Vector3:
	var dir := cam.project_ray_normal(p)
	var at := cam.project_ray_origin(p)
	return at+(h-at.y)/dir.y*dir

# Vehicles ride below the waterline in a ford. Picking needs the visible
# surface instead, including the raised planks on a wooden bridge.
static func surface_y(tile:int) -> float:
	match tile%20:
		0: return -.18
		Sim.SHALLOW: return Surface.WATER_Y
		6: return Sim.y(6)+.0225
	return Sim.y(tile)

func pick(p:Vector2) -> int:
	# Only test columns in the short stretch of the ray occupied by terrain.
	# Intersect the side faces too, so an oblique tap cannot pass through a
	# riverbank and select a tile behind it.
	var a:=on_plane(p,6*.72)
	var b:=on_plane(p,-1.0)
	var highest:=-INF
	var picked:=-1
	# Posts reach .05 beyond the edge of the tile.
	var lo:=a.min(b)-Vector3.ONE*.05
	var hi:=a.max(b)+Vector3.ONE*.05
	for z in range(maxi(0,roundi(lo.z)),mini(n,roundi(hi.z)+1)):
		for x in range(maxi(0,roundi(lo.x)),mini(n,roundi(hi.x)+1)):
			var i:=z*n+x
			var tile:=int(board.tiles[i])
			var top:=surface_y(tile)
			var column:=AABB(Vector3(x-.5,-1,z-.5),Vector3(1,1+top,1))
			var hit:Variant=column.intersects_segment(a,b)
			if hit!=null and hit.y>highest:
				highest=hit.y
				picked=i
			if tile%20==6:
				for part in _bridge_rails(x,z):
					var shape:=AABB(part[0]-part[1]*.5,part[1])
					hit=shape.intersects_segment(a,b)
					if hit!=null and hit.y>highest:
						highest=hit.y
						picked=i
	return picked

func cell(i:int) -> Vector3:
	return Vector3(i%n,Sim.y(int(board.tiles[i])),floori(float(i)/n))

func clear(root:Node3D):
	if root.get_child_count()>0:frame_requested.emit()
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()

# The land is batched by tile chunk, not a scene node per brick. Painting a cell
# invalidates at most four chunks even at the largest supported map size.
func piece(p:Vector3, s:Vector3, color:String, model:int=0, angle:float=0):
	if not _batches.has(model): _batches[model]=[[],[]]
	var rotation := Basis(Vector3.UP,angle)
	_batches[model][0].append(Transform3D(rotation.scaled_local(s),p))
	_batches[model][1].append(Color(color).darkened(0.19))

func finish(parent:Node3D):
	for model in _batches:
		var group := MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.mesh=_models[model]
		mesh.use_colors=true
		var batch:Array=_batches[model]
		mesh.instance_count=batch[0].size()
		for j in mesh.instance_count:
			mesh.set_instance_transform(j,batch[0][j])
			mesh.set_instance_color(j,batch[1][j])
		group.multimesh=mesh
		# The socket already has a shaded recess. Keep its shape and received
		# shadows without rendering thousands of tiny rims into the shadow map.
		if model==_socket_index:group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)
	if not _batches.is_empty():frame_requested.emit()
	_batches.clear()

# The bridge owns its railing. Use the same boxes for drawing and picking.
func _bridge_rails(x:int,z:int)->Array:
	var parts:=[]
	for side:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var neighbor:=Vector2i(x,z)+side
		if neighbor.x<0 or neighbor.x>=n or neighbor.y<0 or neighbor.y>=n:continue
		if int(board.tiles[neighbor.y*n+neighbor.x])%20!=0:continue
		var edge:=Vector3(x,Sim.y(6),z)+Vector3(side.x,0,side.y)*.44
		var rail:=Vector3(.16,.14,1) if side.x else Vector3(1,.14,.16)
		parts.append([edge+Vector3.UP*.21,Vector3(.22,.65,.22),"975634"])
		parts.append([edge+Vector3.UP*.36,rail,"efb975"])
	return parts

# Adjacent soil blocks of the same height are hidden beneath their colored
# caps. One strip per run leaves every shore, cliff and paintable cap intact.
# Stop at chunk boundaries so a brush stroke stays local.
func _soil_row(xx:int,z:int):
	var end:=mini(xx+16,n)
	var start:=xx
	var height:=-1.0
	for x in range(xx,end+1):
		var next:=-1.0
		if x<end:
			var tile:=int(board.tiles[z*n+x])
			if tile%20 not in [0,6,Sim.SHALLOW,Sim.ICE]:next=Sim.y(tile)-.2
		if height==next:continue
		if height > -1.0:
			piece(Vector3((start+x-1)*.5,(height-1)*.5,z),Vector3(x-start-.003,height+1,.997),"c1966c")
		height=next
		start=x

func chunk(xx:int,zz:int):
	# An editor stroke updates only local batches. Invalidate the previous
	# complete snapshot so undoing that stroke cannot keep the painted mesh.
	if not _floor_tiles.is_empty():_floor_tiles.clear()
	var token := xx+zz*n
	if _chunks.has(token): clear(_chunks[token])
	else:
		var container := Node3D.new()
		floor_root.add_child(container)
		_chunks[token]=container
	for z in range(zz,mini(zz+16,n)):
		_soil_row(xx,z)
		for x in range(xx,mini(xx+16,n)):
			var i := x+z*n
			var tile := int(board.tiles[i])
			var k := tile%20
			var p := cell(i)
			var seed_value := absi(hash(i*13))
			if k==Sim.SHALLOW:
				# Shimmering ford, distinct from the deeper impassable water.
				var water:=Vector3(x,Surface.WATER_Y,z)
				var blue:String=["43d5cd","49dcd5","50dbd4","59dfd8"][seed_value%4]
				piece(water-Vector3.UP*.508,Vector3(1,1.016,1),blue)
				for j in 2:
					var t:=float((seed_value>>(j*5))%29)/28.0
					var offset:=Vector3((t-.5)*.55,.008,.21 if j==0 else -.23)
					piece(water+offset,Vector3(.13+.27*t,.012,.039),"acf9ef" if j==0 else "84f2e7",0,.09)
				continue
			if k==Sim.ICE:
				# The ice cap lies flush with the shore, above the blue riverbed.
				piece(p-Vector3.UP*.59,Vector3(1,.82,1),"2bafd9")
				piece(p-Vector3.UP*.09,Vector3(.995,.18,.995),ICE_SHADES[seed_value%4])
				var sparkle:=seed_value%13
				if n<=64 and sparkle==0:
					for ray in 3:piece(p+Vector3.UP*.005,Vector3(.61,.01,.057),"edfcff",0,ray*PI/3)
				elif sparkle>5:
					var glint:=p+Vector3(.09 if seed_value%2 else -.09,.004,.018*(sparkle-9))
					piece(glint,Vector3(.38+.022*(sparkle-5),.009,.045),"edfcff",0,.72)
					if n<=64 and sparkle>8:
						piece(glint+Vector3(.14,0,.07),Vector3(.24,.009,.036),"d1faff",0,.72)
				continue
			var shade:String=SHADES[k if k<6 else (0 if k==6 else 1)][seed_value%4]
			if k==Sim.GRAVEL:shade=GRAVEL_SHADES[seed_value%4]
			if k in [0,6]:
				piece(Vector3(x,-0.59,z),Vector3(1,0.82,1),shade)
				if k==6:
					piece(p-Vector3(0,0.11,0),Vector3(0.975,0.22,1),"bb7545")
					piece(p-Vector3(0,0.035,0),Vector3(0.875,0.115,1),"db9956")
					for part in _bridge_rails(x,z):piece(part[0],part[1],part[2])
				elif seed_value%6==0: piece(p+Vector3(-0.1,0.002,0),Vector3(0.43,0.012,0.08),"8ae0ef")
				continue
			piece(p-Vector3(0,0.1,0),Vector3(0.995,0.2,0.995),shade)
			if n<=64 and k in [1,2,3,4,5]:
				piece(p+Vector3.UP*0.035,Vector3(0.51,0.085,0.51),shade,_socket_index)
			match k:
				Sim.GRAVEL:
					var angle:=seed_value%31*.2
					var turn:=Basis(Vector3.UP,angle)
					piece(p+turn*Vector3(-.19,.012,.13),Vector3(.21,.054,.15),"617282",0,angle)
					if n<=64:
						piece(p+turn*Vector3(.22,.024,-.19),Vector3(.17,.082,.19),"cfcebf",0,.69+angle)
						if seed_value%3:piece(p+turn*Vector3(.16,.011,.24),Vector3(.09,.045,.12),"b3c0ca",0,angle)
				7:
					for t in [-1,1]:
						var fp := p+Vector3(t*0.2,0.38,t*0.2)
						piece(fp-Vector3.UP*0.21,Vector3(0.095,0.34,0.095),"4a8841",1)
						piece(fp,Vector3(0.34,0.18,0.34),"ffb51c" if t==1 else "ff7997",1)
				8:
					var scale_y := 0.9 + (seed_value%4)*0.115
					piece(p+Vector3.UP*0.4,Vector3(0.42,0.82,0.42),"905839",1)
					for h in 3:
						var r := 1.5-0.29*h
						piece(p+Vector3.UP*(0.9+0.52*h)*scale_y,Vector3(r,1.12*scale_y,r),["168466","24ad6a","5bca72"][h],2,0.45*h)
				9:
					piece(p+Vector3.UP*0.44,Vector3(1,0.9,1),"8da1bc")
					piece(p+Vector3.UP*1.2,Vector3(1.42,1.5,1.42),"becbdd",2)
					piece(p+Vector3.UP*1.73,Vector3(0.65,0.54,0.65),"ffffff",2)
				10:
					piece(p+Vector3.UP*0.64,Vector3.ONE*1.02+Vector3.UP*0.24,"91a3c2")
					piece(p+Vector3.UP*1.33,Vector3(0.62,0.51,0.62),"b3c4d6")
				11,14:
					piece(p+Vector3.UP*0.7,Vector3(1.2,1.4,1.2),"fff1d0")
					piece(p+Vector3(0,0.45,0.61),Vector3(0.54,0.9,0.04),"674a44")
					piece(p+Vector3.UP*1.72,Vector3(1.95,0.91,1.95),"ff854e" if k==11 else "e7b158",2)
					if k==14: piece(p+Vector3.UP*2.34,Vector3(0.55,1.0,0.55),"ffe3aa",1)
				12:
					piece(p+Vector3.UP*0.76,Vector3(0.14,1.52,0.14),"3b5169",1)
					piece(p+Vector3.UP*1.65,Vector3(0.45,0.48,0.45),"fff28a",1)
					piece(p+Vector3.UP*2,Vector3(0.68,0.3,0.68),"3b5169",2)
				13:
					for t in [-1,1]: piece(p+Vector3(t*0.44,0.8,0),Vector3(0.2,1.6,0.6),"afb3cc")
					piece(p+Vector3.UP*1.7,Vector3(1.25,0.28,0.6),"cfd5e3")
	finish(_chunks[token])

func redraw_structures():
	clear(structures)
	var copies:Dictionary=board.get("sites",{})
	var blueprints:Dictionary=board.get("blueprints",{})
	var bounds:={}
	var detail_budget:=260
	for key in copies:
		var id:String=copies[key]
		if not blueprints.has(id): continue
		var parts:Array=blueprints[id]
		if not bounds.has(id): bounds[id]=Assembly.bounds(parts)
		var box:AABB=bounds[id]
		var scale_factor:=minf(0.97/maxf(maxf(box.size.x,box.size.z),1.0),2.4/maxf(1,box.size.y*Assembly.UNIT))
		var where:=cell(int(key))
		if detail_budget>=parts.size():
			var model:Node3D=host.vehicle(parts)
			model.position=where
			model.scale=Vector3.ONE*scale_factor
			structures.add_child(model)
			detail_budget-=parts.size()
		else:
			# Dense cities and huge builds retain their colored brick silhouettes
			# as instanced boxes, bounding per-frame draw cost on a tablet.
			var offset:=Vector3(box.get_center().x,box.position.y*Assembly.UNIT,box.get_center().z)
			for part in parts:
				var extent:=Vector3(Assembly.dims(part))*Vector3(1,Assembly.UNIT,1)
				var center:=Assembly.position(part)-offset+Vector3.UP*extent.y*0.5
				piece(where+center*scale_factor,extent*scale_factor,part.c)
	finish(structures)

func redraw_marks():
	clear(landmarks)
	armor_marks=null
	if board.has("mines") and board.has("posts"):StrategyProps.landmarks(self)
	if board.get("armor",false):
		_depot=null
		_crystals=null
		armor_marks=ArmorLandmarks.new()
		landmarks.add_child(armor_marks)
		armor_marks.setup(self)
		return
	for t in 2:
		var p := cell(int(board.marks[t]))
		var ink:String=Sim.HUES[t]
		if history_props:
			CampaignProps.castle(self,p,t)
			continue
		piece(p+Vector3.UP*0.61,Vector3(2.8,1.21,2.1),"f2e4cf")
		piece(p+Vector3.UP*1.2,Vector3(2.9,0.25,2.2),ink)
		piece(p+Vector3(0,0.56,1.05),Vector3(0.79,1.14,0.08),"5b4551")
		for dx in [-1,1]:
			for dz in [-1,1]:
				var a := p+Vector3(dx*1.13,0,dz*0.85)
				piece(a+Vector3.UP*0.99,Vector3(0.85,1.99,0.85),"fff4d9",1)
				piece(a+Vector3.UP*1.67,Vector3(0.89,0.17,0.89),ink,1)
				piece(a+Vector3.UP*2.44,Vector3(1.26,1.18,1.26),ink,2)
				piece(a+Vector3(0,1.13,0.42),Vector3(0.23,0.52,0.08),"42557a")
		piece(p+Vector3.UP*2.39,Vector3(0.11,2.2,0.11),"ffe48c",1)
		piece(p+Vector3(0.65,3.28,0),Vector3(1.41,0.82,0.08),ink)
		piece(p+Vector3(0.6,3.28,0.05),Vector3(0.39,0.39,0.06),"ffffff")
	finish(landmarks)
	_depot=Node3D.new()
	_depot.position=cell(int(board.marks[2]))
	landmarks.add_child(_depot)
	if history_props and board.mode==Modes.Id.DEFENSE:return
	piece(Vector3.UP*.12,Vector3(2.55,.24,2.55),"6560a3",4)
	piece(Vector3.UP*.31,Vector3(2.2,.18,2.2),"ffdb49",4)
	piece(Vector3.UP*.47,Vector3(1.99,.15,1.99),"fffaeb",4)
	finish(_depot)
	_crystals=Node3D.new()
	_depot.add_child(_crystals)
	if history_props:
		CampaignProps.objective(self)
		return
	for q in [-1,0,1]:
		var a:=Vector3(q*.64,.57,0)
		var h:=1.73 if q==0 else .91
		piece(a+Vector3.UP*h*.5,Vector3(.84,h,.84),"ad5bfc" if q==0 else "ff77de",1)
		piece(a+Vector3.UP*(h+.21),Vector3(.84,.5,.84),"efacff",2)
	finish(_crystals)

# The nearest visitor keeps the pickup point clear. Use the displayed pose
# so the lift moves smoothly, including during slow motion and replay.
func _depot_pose(sim):
	if armor_marks:return
	if sim.mode==Modes.Id.DEFENSE or (history_props and sim.mode==Modes.Id.CAPTURE):return
	var nearest:=2.55
	for i in pawns.size():
		var u:Dictionary=sim.units[i]
		if u.active and u.kind in [0,1,3]:
			nearest=minf(nearest,_depot.position.distance_to(pawns[i].root.position))
	var raised:=smoothstep(1.05,2.55,nearest)
	_depot.scale.y=lerpf(.2,1.0,raised)
	_crystals.position.y=-2.28*(1.0-raised)

func select(i:int,radius:int=0,blocked:=false):
	if i==_selected and radius==_selection_radius and blocked==_blocked:return
	_selected=i
	_selection_radius=radius
	_blocked=blocked
	clear(selection)
	if i<0:return
	var p:=cell(i)
	p.y=surface_y(int(board.tiles[i]))+.14
	var ink:="ff493e" if blocked else "ffffff"
	if blocked:
		for angle in [-PI/4,PI/4]:
			piece(p+Vector3.UP*.015,Vector3(.82,.1,.16),ink,0,angle)
	for t in [-1,1]:
		piece(p+Vector3.RIGHT*(radius+0.51)*t,Vector3(0.1,0.1,radius*2+1.1),ink)
		piece(p+Vector3.BACK*(radius+0.51)*t,Vector3(radius*2+1.1,0.1,0.1),ink)
	finish(selection)

func set_weather(value:int):
	_weather=value
	env.background_color=Color(["dcf1f4","ffdab2","243855","b2cadb","e6f3ff","d7dfe7"][value])
	sunlight.light_color=Color(["fff6e9","ffb56f","96baff","e6f7ff","ffffff","dce4ff"][value])
	sunlight.light_energy=[0.58,0.7,0.47,0.45,0.54,0.55][value]
	env.ambient_light_color=Color(["e1efff","ffe4fc","94a5fa","b8d0eb","cfe8ff","dce4ff"][value])
	env.ambient_light_energy=0.57
	env.fog_enabled=value==5
	env.fog_density=0.00127
	if is_instance_valid(_particle_system):
		_particle_system.queue_free()
		_particle_system=null
	if value in [3,4]:
		_particle_system=GPUParticles3D.new()
		var rain := value==3
		var g := _particle_system
		g.position=Vector3(n*0.5,7,n*0.5)
		var part := ParticleProcessMaterial.new()
		part.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		part.emission_box_extents=Vector3(n*0.5,2,n*0.5)
		part.gravity=Vector3(2.6 if rain else .5,-22 if rain else -3,0.6)
		part.particle_flag_align_y=rain
		g.process_material=part
		var flake := BoxMesh.new()
		flake.size=Vector3(.022,.34,.022) if rain else Vector3.ONE*.092
		var paint:=StandardMaterial3D.new()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color=Color("cff4ffb3" if rain else "ffffffe0")
		flake.material=paint
		g.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.use_fixed_seed=true
		g.seed=1871
		g.draw_pass_1=flake
		g.amount=600
		g.lifetime=1.0 if rain else 2.67
		g.visibility_aabb=AABB(Vector3(-n,-16,-n),Vector3(2*n,24,2*n))
		add_child(g)
	frame_requested.emit()

func animated_weather()->bool:
	return is_instance_valid(_particle_system) and _particle_system.speed_scale>0

func weather_clock(rate:float):
	if not is_instance_valid(_particle_system) or is_equal_approx(_particle_system.speed_scale,rate):return
	_particle_system.speed_scale=rate
	frame_requested.emit()

func remove_pawns():
	surface.reset()
	props.reset()
	weapon_fx.reset()
	damage_fx.reset()
	_sockets.clear()
	_range_ring=null
	clear(guidance)
	_guide_token=""
	pawns.clear()
	clear(pawn_root)

func deploy(preview:Dictionary, shown:int=-1):
	remove_pawns()
	for u in board.units:
		if shown!=-1 and int(u[0])!=shown: continue
		if int(board.mode)==Modes.Id.DEFENSE and (int(u[0])!=0 or int(u[1])!=2): continue
		if int(board.mode)==Modes.Id.TRANSPORT and int(u[0])!=0: continue
		var v := pawn(int(u[0]),int(u[1]),preview)
		v.root.position=cell(int(u[2]))
		var angle:=PI*.5 if v.has("tank") else 1.23
		v.model.rotation.y=angle if int(u[0])==0 else -angle
		if v.has("drive"):v.model.rotation.y+=v.drive.heading

func pawn(team:int,kind:int,snapshot:Dictionary,strong_cloud:=false,design:="") -> Dictionary:
	var source:=Sim.source_for(snapshot,team,design)
	var pivot := Node3D.new()
	pawn_root.add_child(pivot)
	var ink:String = Sim.HUES[team]
	var model:Node3D
	var d := 2.21 if kind==0 else 1.18
	# Let the water cover the team marker when a unit is wading.
	piece(Vector3.UP*.082,Vector3(d,.10,d),ink,4)
	piece(Vector3.UP*0.068,Vector3(d+0.11,0.089,d+0.11),"ffffff",4)
	finish(pivot)
	if kind==0 and not source.parts.is_empty():
		model=host.vehicle(source.parts)
		var size:=Assembly.bounds(source.parts).size
		model.scale=Vector3.ONE*minf(0.18,2.23/maxf(1,maxf(size.x,maxf(size.z,size.y*Assembly.UNIT))))
	elif kind==1:
		model=host.person(source.actor)
		model.scale=Vector3.ONE*0.55
	else:
		model=Node3D.new()
		if design in ["hq","factory","station"]:
			StrategyProps.building(self,design,ink)
		elif kind==2:
			piece(Vector3.UP*0.76,Vector3(0.98,1.44,0.98),"e7f3ff",1)
			piece(Vector3.UP*1.14,Vector3(1.21,0.46,1.21),ink,1)
			piece(Vector3.UP*1.93,Vector3(1.14,0.93,1.14),"356085",2)
			piece(Vector3.UP*2.38,Vector3(0.45,0.45,0.45),"86ffff",1)
		elif kind==4:
			for i in [-1,0,1]: piece(Vector3(i*0.54,0.68,0),Vector3(0.8,1.04-absf(i*0.38),0.82),"ffeafa",1)
			for i in [-1,1]: piece(Vector3(i*0.2,0.75,0.414),Vector3(0.14,0.19,0.07),"253454")
			if strong_cloud:
				# Gold crowns distinguish the tougher clouds even in a paused wave.
				piece(Vector3.UP*1.22,Vector3(.94,.18,.86),"e28513",1)
				for i in 5:
					var tip:=Vector3(.32*sin(i*TAU/5),1.44,.32*cos(i*TAU/5))
					piece(tip,Vector3(.37,.36,.37),"ffce23",2)
		else:
			piece(Vector3.UP*0.31,Vector3(0.59,0.56,0.63),"35496a")
			piece(Vector3.UP*0.86,Vector3(1,0.57,0.66),ink)
			piece(Vector3.UP*1.47,Vector3(0.89,0.66,0.72),"ffe8b5")
			piece(Vector3(0,1.48,0.36),Vector3(0.68,0.27,0.07),"223051")
			for i in [-1,1]: piece(Vector3(i*0.19,1.48,0.41),Vector3(0.14,0.17,0.03),"7affff")
		finish(model)
	pivot.add_child(model)
	model.position.y=0.147
	var cargo := Node3D.new()
	cargo.visible=false
	pivot.add_child(cargo)
	if history_props and board.mode==Modes.Id.CRYSTAL:
		CampaignProps.cargo(self)
	elif int(board.mode)==Modes.Id.TRANSPORT:
		var center:=Vector3.UP*2.51
		piece(center,Vector3(.82,.59,.63),"be692c")
		for y in [-.21,0,.21]:piece(center+Vector3.UP*y,Vector3(.84,.17,.65),"f69e4a")
		for side in [-1,1]:piece(center+Vector3.RIGHT*.23*side,Vector3(.08,.64,.68),"ffdf65")
	else:
		piece(Vector3.UP*2.35,Vector3(0.6,0.65,0.6),"ab56fe",3)
		piece(Vector3.UP*2.83,Vector3(0.6,0.37,0.6),"f19afa",2)
	finish(cargo)
	var aura := Node3D.new()
	aura.visible=false
	pivot.add_child(aura)
	for j in 12:
		var ang := j*TAU/12
		piece(Vector3(cos(ang),1.18,sin(ang))*1.38,Vector3(0.25,0.2,0.25),"88fff5",1)
	finish(aura)
	var a := {"root":pivot,"cargo":cargo,"aura":aura,"model":model,"action":"idle","team":team}
	if not design.is_empty():a.design=design
	if kind==0 and not source.parts.is_empty():
		a.drive=Drive.new(model,source.parts)
		if (design.is_empty() and board.get("armor",false)) or source.get("tank",false):
			a.tank=ArmorTank.new(model,source.parts,team)
			a.tank.batch_panels(model,source.parts)
	Actors.setup(a,kind,team)
	pawns.append(a)
	return a

# Keep the model-space muzzle position, including flipped and rotated builds.
func _aim_points(a:Dictionary,u:Dictionary,parts:Array):
	var blueprint=u.get("kit_id",u.team)
	if not _sockets.has(blueprint):_sockets[blueprint]=Weapons.Mount.linked(parts)
	var indices:Array=_sockets[blueprint]
	# Hand-built duplicates may be on separate batteries. Only re-check their
	# connections after a loss, and map surviving indices back to model space.
	if not a.get("missing",[]).is_empty():
		var kept:=[]
		var ids:=[]
		for i in parts.size():
			if i in a.missing:continue
			kept.append(parts[i])
			ids.append(i)
		indices=[]
		for i in Weapons.Mount.linked(kept):indices.append(ids[i])
	var chosen:={}
	for index in indices:
		var kind:String=parts[index].kind
		if kind not in u.weapons:continue
		if chosen.has(kind):
			a.duplicates=true
			continue
		chosen[kind]=true
		var tip:=Vector3(0,1.44,0) if kind=="shield_emitter" else Vector3(0,1.36,1.5)
		a.mounts[kind]=a.model.get_child(index).transform*tip

# A defence tower inherits the team launchers and swivels its active piece.
func _mounts(a:Dictionary,u:Dictionary,snapshot:Dictionary):
	if u.weapons.is_empty():return
	if u.kind==0:
		var src:=Sim.source_for(snapshot,u.team,u.get("design",""))
		a.mounts={}
		_aim_points(a,u,src.parts)
	elif u.kind==2:
		a.turrets={}
		piece(Vector3.UP*2.14,Vector3(.68,.56,.68),"274968",1)
		piece(Vector3.UP*2.37,Vector3(.96,.14,.96),"fafcff",4)
		a.socket_base=Node3D.new()
		a.root.add_child(a.socket_base)
		finish(a.socket_base)
		for kind in u.weapons:
			var turret:=Assembly.Bricks.make(kind,Color(Weapons.SPECS[kind].color))
			turret.position.y=2.44
			turret.scale=Vector3.ONE*.47
			turret.visible=a.turrets.is_empty()
			a.root.add_child(turret)
			a.turrets[kind]=turret
	var radius:=0.0
	var tint:=""
	for kind in u.weapons:
		var spec:Dictionary=Weapons.SPECS[kind]
		if spec.range>radius:
			radius=spec.range
			tint=spec.color
	if a.has("tank"):
		radius=ArmorTank.REACH
		tint=Sim.HUES[u.team]
	if radius<=0:return
	a.reach_radius=radius
	a.reach=Node3D.new()
	a.reach.visible=false
	a.root.add_child(a.reach)
	for j in 52:
		var angle:=TAU*j/52
		piece(Vector3(cos(angle)*radius,.18,sin(angle)*radius),Vector3(.19,.09,.19),tint,1)
	finish(a.reach)

func apply_sim(sim,draw_wheels:=true):
	frame_requested.emit()
	if sim.weather!=_weather: set_weather(sim.weather)
	if armor_marks:armor_marks.sync(sim.owners,sim.control)
	if sim.mode==Modes.Id.TRANSPORT and _engineered<sim.score[0]:
		var hub:=cell(int(board.marks[2]))
		while _engineered<sim.score[0]:
			var p:=hub+Vector3(0,0.25,-2.1-1.68*_engineered)
			piece(p,Vector3(1.6,0.3,1.66),"e49053")
			for sign in [-1,1]:
				piece(p+Vector3(0.77*sign,0.3,-0.66),Vector3(0.17,1.1,0.17),"b66848")
				piece(p+Vector3(0.77*sign,0.82,0),Vector3(0.15,0.2,1.68),"ffcb72")
			_engineered+=1
		finish(landmarks)
	damage_fx.begin(sim.ticks)
	while pawns.size()<sim.units.size():
		var u:Dictionary=sim.units[pawns.size()]
		var strong:bool=u.kind==4 and u.get("storm",u.get("max_hp",0)>Sim.Integrity.CLOUD)
		_mounts(pawn(u.team,u.kind,sim.snap,strong,u.get("design","")),u,sim.snap)
	for i in pawns.size():
		var u:Dictionary=sim.units[i]
		var a:Dictionary=pawns[i]
		a.root.visible=u.active and not (u.kind==4 and u.wait>0)
		if not u.active:
			# A simultaneous volley still needs the original muzzle for this
			# tick. Strategy removals are final, so release the meshes on the
			# next tick and retain only an invisible anchor for the stable id.
			if u.has("design") and a.has("model"):
				if not a.has("retired"):
					a.retired=sim.ticks
					if a.has("drive") and a.has("target"):damage_fx.sync(sim,a,u)
				elif sim.ticks>a.retired:
					clear(a.root)
					pawns[i]={"root":a.root,"team":u.team,"design":u.design}
			continue
		var target:Vector3=u.pos
		if u.has("design") and u.kind==2:StrategyProps.progress(a,u)
		if history_props and sim.mode==Modes.Id.CRYSTAL and not u.has("design"):
			target=CampaignProps.loading_bay(sim,u)
		a.from=a.get("target",target)
		a.angle=a.get("yaw",u.yaw)
		a.target=target
		a.yaw=u.yaw
		if a.has("tank"):
			if a.tank.dead and not u.get("respawn",false):
				# Returning to a launch pad must never lay tracks across the map.
				a.from=a.target
				a.angle=a.yaw
			a.tank.step(u,sim.ticks,Sim.STEP)
		if u.kind in [1,3] and u.get("repair",0)>0 and not u.hold:
			# A return to camp is instantaneous. No run across the map, long
			# footprints, or speed spike in the follow panel.
			a.from=a.target
			a.angle=a.yaw
		if history_props and u.get("route_revision",0)>0 and not u.hold and u.repair==0:
			# Ease away from a spread-out flag position when orders change.
			# This affects the pose only, never the simulation or scoring.
			if u.get("standby", false) and u.pos==sim.pos(sim.board.marks[u.team]):
				target=CampaignProps.camp(sim,u)
			elif u.id in sim.dispatch.moves and sim.dispatch.moves[u.id].action=="rally":
				target=u.pos
			a.target=a.from.move_toward(target,maxf(.38,u.speed*Sim.STEP*1.6))
		if history_props and u.hold:
			if not a.has("station"):a.station=CampaignProps.station(sim,u)
			a.target=a.from.move_toward(a.station,.34)
			a.yaw=PI*.5 if u.team==0 else -PI*.5
		a.root.position=a.target
		a.model.rotation.y=a.yaw
		if a.has("drive"):a.model.rotation.y+=a.drive.heading
		if a.has("tank"):a.tank.sample(a,1.0,sim.ticks*Sim.STEP)
		var retarget:bool=a.has("duplicates") and a.get("missing",[])!=u.broken
		damage_fx.sync(sim,a,u)
		if retarget:
			var src:=Sim.source_for(sim.snap,u.team,u.get("design",""))
			_aim_points(a,u,src.parts)
		if a.has("drive"):
			var drive:Drive=a.drive
			drive.advance(a.from.distance_to(a.target),lerp_angle(a.angle,a.yaw,1.0)-a.angle)
			if draw_wheels:drive.sample(1.0)
		a.cargo.visible=u.load
		a.aura.visible=u.glow>0 and not a.has("tank")
		var tile:=clampi(roundi(u.pos.z),0,n-1)*n+clampi(roundi(u.pos.x),0,n-1)
		Actors.step(a,u,int(board.tiles[tile])%20,sim.ticks)
		if draw_wheels:Actors.sample(a,u,sim.ticks*Sim.STEP,1.0)
	surface.step(sim,pawns)
	props.step(sim,pawns)
	weapon_fx.step(sim,pawns,Sim.STEP)
	if draw_wheels:_effects(sim,sim.ticks*Sim.STEP)

func _effects(sim,time:float):
	_depot_pose(sim)
	surface.draw_at(time)
	props.draw_at(time)
	weapon_fx.draw_at(time)
	damage_fx.draw_at(time,cam)

# Rendering interpolates simulation samples. Nothing here feeds back into A*
# or scores, so changing replay speed or frame rate cannot change the outcome.
func between(sim,alpha:float):
	var t:float=maxf(0.0,(sim.ticks-1.0+alpha)*Sim.STEP)
	for i in pawns.size():
		var a:Dictionary=pawns[i]
		if not a.root.visible and not a.has("tank"): continue
		var u:Dictionary=sim.units[i]
		if u.kind==2: continue
		a.root.position=a.from.lerp(a.target,alpha)
		a.model.rotation.y=lerp_angle(a.angle,a.yaw,alpha)
		if a.has("drive"):
			a.model.rotation.y+=a.drive.heading
			a.drive.sample(alpha)
		if a.has("tank"):a.tank.sample(a,alpha,t)
		Actors.sample(a,u,t,alpha)
	_effects(sim,t)
	frame_requested.emit()

func show_guidance(sim,i:int):
	# Strategy draws its own multi-unit routes and variable weapon ranges.
	if i>=0 and sim.units[i].has("design"):return
	var online:bool=i>=0 and not sim.units[i].get("offline",false)
	var reach:Node3D=pawns[i].get("reach") if online else null
	if reach:
		var visible_range:=0.0
		for key in sim.units[i].weapons:
			if key not in sim.units[i].get("disabled_weapons",[]):
				visible_range=maxf(visible_range,ArmorTank.REACH if pawns[i].has("tank") else Weapons.SPECS[key].range)
		if visible_range>0:
			var factor:float=visible_range/pawns[i].reach_radius
			reach.scale=Vector3(factor,1,factor)
		else:reach=null
	if reach!=_range_ring:
		frame_requested.emit()
		if is_instance_valid(_range_ring):_range_ring.hide()
		_range_ring=reach
		if reach:reach.show()
	if i<0:
		if not _guide_token.is_empty():
			clear(guidance)
			_guide_token=""
		return
	var u:Dictionary=sim.units[i]
	var token:="%d/%d/%d/%d/%d"%[i,u.index,int(u.load),int(u.active),int(online)]
	if u.has("route_revision"):token+="/%d/%d"%[u.route_revision,int(u.standby)]
	if _guide_token==token: return
	_guide_token=token
	clear(guidance)
	if not u.active or (u.kind==2 and not online) or u.get("respawn",false) or u.get("standby",false): return
	if u.kind==2:
		for j in 42:
			var a:=j*TAU/42.0
			piece(u.pos+Vector3(cos(a)*sqrt(15.0),0.18,sin(a)*sqrt(15.0)),Vector3(0.24,0.08,0.24),"ffffff",1)
	else:
		for j in range(u.index+1,u.path.size()):
			var p:=cell(u.path[j])
			piece(p+Vector3.UP*0.145,Vector3(0.38,0.08,0.38),"ffffff",1)
			piece(p+Vector3.UP*0.195,Vector3(0.26,0.06,0.26),Sim.HUES[u.team],1)
	finish(guidance)

func follow(i:int):
	if i>=0 and i<pawns.size():
		focus=pawns[i].root.position
		update_camera()

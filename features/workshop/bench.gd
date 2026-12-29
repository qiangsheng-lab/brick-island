extends SubViewportContainer
const A=preload("res://shared/rendering/assembly.gd")
const B=preload("res://core/building/part_catalog.gd")
var cam:Camera3D
var stage:Node3D
var model:Node3D
var temp:Node3D
var selection:Node3D
var pieces:Array
# pieces aliases the editable model. Take independent snapshots so in-place
# paint, undo, a move and a complete replacement can all use the same path.
var _drawn:Array[Dictionary]=[]
var boxes:Array[AABB]=[]
var _hit_boxes:Array[AABB]=[]
var _ghost_parts:Array=[]
var _blocked:=false
var target:=Vector3(0,3,0)
var yaw:=.74
var pitch:=.51
var width:=22.0
var peeled:=false
var cut:=-1
var view:SubViewport
var required_pan:=0.0
var _clear_shell:StandardMaterial3D
var _cool:StandardMaterial3D
var _bad:StandardMaterial3D
const CORE=["motor","battery","controller","track","gear","wheel","servo","axle","pin","beam","link"]
const GRID="""shader_type spatial;
render_mode ambient_light_disabled,specular_disabled;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec2 a=pos.xz;
	vec2 dd=max(fwidth(a),vec2(0.001));
	vec2 thin=abs(fract(a-0.5)-0.5)/dd;
	vec2 wide=abs(fract(a/5.0-0.5)-0.5)*5.0/dd;
	float cell=1.0-clamp(min(thin.x,thin.y)*1.4,0.0,1.0);
	float major=1.0-clamp(min(wide.x,wide.y)*0.9,0.0,1.0);
	float fade=1.0-smoothstep(14.0,36.0,length(a-CAMERA_POSITION_WORLD.xz*0.03));
	float ambient=smoothstep(0.0,26.0,length(a));
	vec3 base=mix(vec3(.956,.986,1.0),vec3(.859,.928,.973),ambient);
	float spot=1.0-smoothstep(1.0,1.85,length(wide));
	vec3 lines=vec3(.42,.65,.83);
	float inner=1.0-step(48.0,max(abs(a.x),abs(a.y)));
	base=mix(base,lines,(.174*cell+.12*major+spot*.33)*(.72*fade+.28)*inner);
	ALBEDO=base;
}
void light(){
	DIFFUSE_LIGHT=ALBEDO*mix(vec3(.59,.71,.83),vec3(1.0),ATTENUATION);
}"""

func initialize(parts:Array):
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	view=SubViewport.new()
	view.own_world_3d=true
	view.handle_input_locally=false
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	stage=Node3D.new()
	view.add_child(stage)
	var sky:=WorldEnvironment.new()
	sky.environment=Environment.new()
	var e:=sky.environment
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("d3e8f5")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("eff5ff")
	e.ambient_light_energy=.75
	stage.add_child(sky)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-54,9,0)
	sun.light_energy=.82
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=150
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur=1.6
	sun.shadow_bias=.022
	sun.shadow_normal_bias=1.0
	stage.add_child(sun)
	var floor_:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(600,600)
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=GRID
	plane.material=mat
	floor_.mesh=plane
	floor_.position.y=-.04
	stage.add_child(floor_)
	_clear_shell=_glass("c8eeff10")
	_cool=_glass("21d5f79e")
	_bad=_glass("fa4e4eac")
	cam=Camera3D.new()
	stage.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.far=290
	rebuild(parts)
	reset()

func _glass(tint:String)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(tint)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func dirty():
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func frame():
	dirty()
	if not cam or size.x<=0 or size.y<=0: return
	var back:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	cam.size=width
	cam.look_at_from_position(target+back*92,target,Vector3.UP)
	cam.position-=cam.basis.x*required_pan*width/size.y
	cam.position+=cam.basis.y*10*width/size.y

func reset():
	pitch=.51
	yaw=.74
	var a:=A.bounds(pieces)
	target=Vector3(a.get_center().x,a.get_center().y*A.UNIT*.66,a.get_center().z)
	width=clampf(maxf(a.size.x+a.size.z,a.size.y*.62)*.914,16,145)
	frame()

func pan(delta:Vector2):
	var shift:=(-cam.basis.x*delta.x+cam.basis.y*delta.y)*width/size.y
	target+=shift
	target=target.clamp(Vector3(-48,0,-48),Vector3(48,67,48))
	frame()

func orbit(delta:Vector2):
	yaw-=delta.x*.008
	pitch=clampf(pitch+delta.y*.007,.205,1.555)
	frame()

func zoom(factor:float):
	width=clampf(width*factor,5,145)
	frame()

func rebuild(parts:Array):
	clear_preview()
	pieces=parts
	if not model:
		model=Node3D.new()
		stage.add_child(model)
	while model.get_child_count()>parts.size():
		model.get_child(-1).free()
	var previous:=_drawn.size()
	_drawn.resize(parts.size())
	boxes.resize(parts.size())
	_hit_boxes.resize(parts.size())
	for i in parts.size():
		var p:Dictionary=parts[i]
		if i<previous and _drawn[i]==p:continue
		var node:Node3D
		if i<previous and p.kind==_drawn[i].kind and p.c==_drawn[i].c:
			node=model.get_child(i)
			# A prior mirror may have been decomposed into a negative scale.
			node.transform=Transform3D.IDENTITY
		else:
			if i<previous:model.get_child(i).free()
			node=A.Bricks.make(p.kind,Color(p.c))
			model.add_child(node)
			if node.get_index()!=i:model.move_child(node,i)
		A.place(node,p)
		_drawn[i]=p.duplicate()
		boxes[i]=A.grid(p)
		var hit:=boxes[i]
		hit.position.y*=A.UNIT
		hit.size.y*=A.UNIT
		_hit_boxes[i]=hit
		_shell(i)
	dirty()

func core(i:int)->bool:
	return B.catalog()[pieces[i].kind].role in CORE

func above_cut(i:int)->bool:
	return peeled and cut>=0 and int(pieces[i].y)>cut

func update_shell():
	dirty()
	for i in pieces.size():_shell(i)

func _shell(i:int):
	var part:=model.get_child(i)
	part.visible=not above_cut(i)
	var glass:=peeled and cut<0 and not core(i)
	for geo in part.get_children():
		if geo is GeometryInstance3D:
			geo.material_override=_clear_shell if glass else null
			geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if glass else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func pick(pos:Vector2,ignore:Array=[])->Dictionary:
	var from:=cam.project_ray_origin(pos)
	var dir:=cam.project_ray_normal(pos)
	var dist:=INF
	var result:={"idx":-1,"point":from-dir*from.y/dir.y}
	for i in pieces.size():
		if i in ignore or above_cut(i) or (peeled and cut<0 and not core(i)): continue
		var point=_hit_boxes[i].intersects_ray(from,dir)
		if point!=null:
			var hit:float=from.distance_squared_to(point)
			if hit<dist:
				dist=hit
				result={"idx":i,"point":point}
	return result

func show_selection(indices:Array):
	dirty()
	if selection: selection.free()
	selection=Node3D.new()
	stage.add_child(selection)
	for i in indices:
		_wire(_hit_boxes[i].grow(.048),"2574ff",selection)

func _wire(a:AABB,color:String,parent:Node3D):
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(color)
	mat.no_depth_test=true
	mat.render_priority=3
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	for corner in 8:
		for mask in [1,2,4]:
			if not (corner & mask):
				mesh.surface_add_vertex(a.get_endpoint(corner))
				mesh.surface_add_vertex(a.get_endpoint(corner|mask))
	mesh.surface_end()
	var inst:=MeshInstance3D.new()
	inst.mesh=mesh
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)

func ghost(parts:Array,error:bool,indices:Array):
	if temp and _ghost_parts==parts and _blocked==error:return
	dirty()
	var fresh:=not temp or temp.get_child_count()!=parts.size()
	if fresh:
		clear_preview()
		temp=A.make(parts,false)
		stage.add_child(temp)
		for i in indices:model.get_child(i).visible=false
	for i in parts.size():
		var g:=temp.get_child(i)
		if not fresh:
			g.transform=Transform3D.IDENTITY
			A.place(g,parts[i])
		if fresh or _blocked!=error:
			for geo in g.get_children():
				if geo is GeometryInstance3D:
					geo.material_override=_bad if error else _cool
	_ghost_parts=parts.duplicate(true)
	_blocked=error

func clear_preview():
	if not temp: return
	dirty()
	temp.free()
	temp=null
	_ghost_parts.clear()
	for i in model.get_child_count(): model.get_child(i).visible=not above_cut(i)

extends SubViewportContainer
## Fixed north. Projection, cell picking and the HUD follow the same lens,
## including a pinch anchored on a raised tile. Vehicles keep their models
## through the whole game, including a skipped animation or replay.
const Table=preload("res://shared/rendering/operations/table.gd")
const Toy=Table.Toy
const Tank=Table.ArmorTank
const Arena=Table.Arena
const Recon=preload("res://core/turns/operations/recon.gd")
var world:=Table.new()
var vp:=SubViewport.new()
var area:Arena
var frame:Dictionary
var outcome:Dictionary
var figures:=[]
var drives:={}
var spots:=[]
var bodies:=[]
var models:=[]
var cargo:=[]
var close:=1.
var focus:=Vector2.ZERO
var pixel:=1.
var tilt:=.66
var motion:=-1.
var active:=[]
var _step_seen:={}
var _armored:=false
var _angles:=[]
var _ends:=[]
var _sun:=-1

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	stretch=true
	vp.own_world_3d=true
	vp.handle_input_locally=false
	vp.gui_disable_input=true
	vp.msaa_3d=Viewport.MSAA_2X
	add_child(vp)
	vp.add_child(world)
	world.init(null)
	resized.connect(refit)
	set_process(false)

func _fleet():
	if bodies.size()>0:return
	_armored=area.tab=="armor"
	var crate:=Toy.B.new()
	crate._slab(Vector3.ZERO,Vector3(.88,.60,.75),Toy.GOLD,.08)
	crate._box(Vector3.ZERO,Vector3(.92,.65,.17),Toy.IVORY)
	crate._box(Vector3.ZERO,Vector3(.16,.64,.76),Toy.IVORY)
	var box:=crate._finish()
	for id in 10:
		var side:=id/5
		var driver
		var body:=Node3D.new()
		var model:Node3D
		if _armored and id%5 in [0,2]:
			var parts:=Tank.parts(side)
			model=Table.Assembly.make(parts)
			driver=Tank.new(model,parts,side)
			model.scale=Vector3.ONE*(.17 if id%5==2 else .15)
			drives[id]=Table.Drive.new(model,parts)
		else:
			driver=Toy.new(side,id%5)
			model=driver.body
			model.rotation=Vector3.ZERO
		body.add_child(model)
		world.add_child(body)
		bodies.append(body)
		models.append(model)
		figures.append(driver)
		spots.append(Vector3.ZERO)
		_angles.append(1.27 if side==0 else -1.27)
		cargo.append(Toy.mesh(body,box,Vector3(0,2.41,-.74)))

func present(map:Arena,s:Dictionary,weather:int,turn:Dictionary={},part:=-1.):
	var fresh:=map!=area
	if fresh:
		var reset:=not area or area.tab!=map.tab or area.n!=map.n or area.index!=map.index
		# Refit may sample a populated frame. Discard cells of a previous
		# larger arena before binding the new grid.
		frame={}
		outcome={}
		area=map
		world.load_arena(map)
		_fleet()
		if reset:home()
		refit()
	if weather!=_sun or fresh:
		_sun=weather
		world.set_weather(weather)
	frame=s
	outcome=turn
	_step_seen.clear()
	_ends.clear()
	if not turn.is_empty():
		for id in 10:
			var path:Array=turn.paths[id]
			_ends.append(area.pos(path.back()))
	sample(part)

func home():
	if not area:return
	close=1.
	focus=Vector2.ONE*(area.n-1)*.5
	refit()

func zoom_limit()->float:
	# The closest view should cover the same number of tiles on either
	# large board, so a 128-cell crossing is still easy to select.
	return 7. if area and area.n==Arena.World.EXPEDITION_FIELD else 3.5

func pan_to(point:Vector2,minimum_zoom:=1.):
	if not area:return
	focus=point
	close=clampf(close,minimum_zoom,zoom_limit())
	refit()

func focus_cell(cell:int):
	if not area or cell<0 or cell>=area.n*area.n:return
	pan_to(Vector2(area.grid.xy(cell)),minf(3.5,1.9+.48*area.scale))

func pan(delta:Vector2):
	focus-=delta/Vector2(pixel,pixel*tilt)
	refit()

func zoom_at(point:Vector2,amount:float,delta:=Vector2.ZERO):
	if not area:return
	var before:=locate(point)
	close=clampf(close*amount,1.,zoom_limit())
	refit()
	focus+=before-locate(point+delta)
	refit()

func locate(screen:Vector2)->Vector2:
	return (screen-size*.5)/Vector2(pixel,pixel*tilt)+focus

func refit():
	if not area or size.y<5 or size.x<5:return
	var n:=area.n
	tilt=clampf(.886*size.y/size.x,.44,.82)
	var pitch:=asin(tilt)
	pixel=minf(size.x/n,size.y/(n*tilt))*.928*close
	var extent:=Vector2(size.x,size.y/tilt)/(2*pixel)
	# A small border leaves room for the edge tiles. It must not grow
	# into several rows of empty sea at expedition zoom.
	var limit:=(Vector2.ONE*(n*.5+minf(n*.04,2.))-extent).max(Vector2.ZERO)
	var mid:=Vector2.ONE*(n-1)*.5
	focus=focus.clamp(mid-limit,mid+limit)
	var center:=Vector3(focus.x,0,focus.y)
	world.cam.size=size.y/pixel
	world.cam.far=n*3.2
	world.cam.position=center+Vector3(0,tilt,cos(pitch))*n*1.62
	world.cam.look_at(center)
	if not frame.is_empty():sample(motion)
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func project(pt:Vector3)->Vector2:
	var delta:=Vector2(pt.x,pt.z)-focus
	return size*.5+Vector2(delta.x,delta.y*tilt-pt.y*sqrt(1.-tilt*tilt))*pixel

func project_cell(cell:int)->Vector2:
	return project(area.pos(cell))

func pick(at:Vector2)->int:
	if not area:return -1
	# Ray through each potentially intersected column, nearest cap first.
	# Reproducible with the headless renderer as well as on Android.
	var ground:=locate(at)
	var x:=roundi(ground.x)
	if x<0 or x>=area.n:return -1
	var slope:=sqrt(1.-tilt*tilt)/tilt
	var near:=mini(area.n-1,ceili(ground.y+5*slope))
	var far:=maxi(0,floori(ground.y-.6*slope))
	for z in range(near,far-1,-1):
		var id:=z*area.n+x
		var h:=Table.surface_y(int(area.board.tiles[id]))
		if ground.y+h*slope>=z-.5 and ground.y-slope<z+.5:return id
	return -1

func _contacts(k:float)->Array:
	if motion<0:return frame.seen[0]
	if motion>.80:
		world.survey.show(area,outcome.after,area.weather(outcome.no+1))
		return outcome.after.seen[0]
	var step:=roundi(k*(outcome.paths[0].size()-1))
	if not _step_seen.has(step):
		var s:Dictionary=outcome.before.duplicate()
		s.cells=outcome.paths.map(func(path):return path[step])
		s.radar=outcome.after.radar
		_step_seen[step]=Recon.contacts(area,s,0,outcome.weather)
		world.survey.show(area,s,outcome.weather)
	return _step_seen[step]

func _place(id:int,k:float)->Vector3:
	if motion<0:return area.pos(frame.cells[id])
	if motion>.80 and not outcome.before.life[id]:return area.pos(outcome.after.cells[id])
	var path:Array=outcome.paths[id]
	var pos:=k*(path.size()-1)
	var prev:=floori(pos)
	var next:=mini(prev+1,path.size()-1)
	var a:=area.pos(path[prev])
	var b:=area.pos(path[next])
	if a!=b:
		var yaw:=atan2(b.x-a.x,b.z-a.z)
		_angles[id]=lerp_angle(_angles[id],yaw,.58)
	return a.lerp(b,pos-prev)

func _surface(pos:Vector3)->Vector3:
	if _armored:
		for post in area.posts:
			var offset:=pos-area.pos(post)+Vector3.RIGHT*.5
			var d:=Vector2(offset.x,offset.z).length()
			if d<1.8:
				pos.y+=.25*(1.-smoothstep(.84,1.8,d))
				break
	return pos+Vector3.UP*.08

# Each frame can span several steps at double speed. Measure the road
# around corners, skip waiting steps and never roll through a respawn.
func _travel(path:Array,from:float,to:float)->float:
	var start:=from*(path.size()-1)
	var end:=to*(path.size()-1)
	var distance:=0.
	for i in range(floori(start),ceili(end)):
		if path[i]==path[i+1]:continue
		var fraction:=minf(end,i+1)-maxf(start,i)
		distance+=fraction*area.pos(path[i]).distance_to(area.pos(path[i+1]))
	return distance

func sample(part:float):
	var before:=smoothstep(.03,.55,motion)
	var visible_before:=active
	motion=part
	if frame.is_empty():return
	var k:=smoothstep(.03,.55,motion)
	var contacts:=_contacts(k)
	var status:Dictionary=frame if motion<0 or motion<=.80 else outcome.after
	active=[]
	for id in 10:
		var body:Node3D=bodies[id]
		body.visible=status.life[id]>0 and (id<5 or id in contacts)
		if not body.visible:continue
		active.append(id)
		var previous:float=_angles[id]
		var at:=_surface(_place(id,k))
		var drive:=0.
		if k>before and id in visible_before and outcome.before.life[id]:
			drive=_travel(outcome.paths[id],before,k)
		spots[id]=at
		body.position=at
		if motion<0 and outcome.is_empty():_angles[id]=1.3 if id<5 else -1.3
		if drive>.0001:
			var travel:=drive/maxf(.31,body.scale.x)
			if figures[id] is Toy:figures[id].roll(travel)
			elif id in drives:
				drives[id].advance(travel,angle_difference(previous,_angles[id]))
				drives[id].sample(1.)
		cargo[id].visible=status.load[id]>0
	# Models shrink in a congested column. Collision and hit areas stay
	# tied to their actual tile independently of this display size.
	var zoom_factor:=clampf(59./pixel,.96,1.94*area.scale)
	for id in active:
		var body:Node3D=bodies[id]
		var spacing:=INF
		for other in active:
			if other!=id:spacing=minf(spacing,spots[id].distance_to(spots[other]))
		var factor:=clampf(minf(zoom_factor/2.84,spacing/2.94),.31,.71*area.scale)
		body.scale=Vector3.ONE*factor
		var shake:=0.
		if motion>.62 and motion<.86 and outcome.after.life[id]<outcome.before.life[id]:
			shake=sin(93.*motion)*.11
		var angle:float=_angles[id]
		if not outcome.is_empty() and (motion<0 or motion>.52):
			for shot in outcome.shots:
				if shot.from==id:
					var diff:Vector3=_ends[shot.to]-_ends[id]
					angle=lerp_angle(angle,atan2(diff.x,diff.z),1. if motion<0 else smoothstep(.52,.61,motion))
		body.rotation=Vector3(0,angle,shake)
		if figures[id] is Tank:
			figures[id].gun.position.z=-1.1*sin(PI*clampf((motion-.58)/.18,0.,1.))
	for j in world.markers.size():
		var distance:=INF
		for id in active:distance=minf(distance,spots[id].distance_to(area.pos(area.posts[j])))
		world.markers[j].scale=Vector3.ONE*clampf(distance*.52,.17,1.07*sqrt(area.scale))
	if world.armor_marks:world.armor_marks.sync([status.owners[1],status.owners[0],status.owners[2]],[0,0,0])
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE

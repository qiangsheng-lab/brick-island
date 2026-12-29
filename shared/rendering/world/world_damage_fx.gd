extends Node3D
## Visual damage belongs exclusively to this simulation. The saved assembly,
## shared meshes and transforms driving the weapon mounts are never edited.
const Sim=preload("res://core/simulation/world_sim.gd")
const Bricks=preload("res://shared/rendering/bricks.gd")
const Batch=preload("res://shared/rendering/weapon_fx.gd").Batch
const CAP:=18
const GRAVITY:=10.5
const LIFE:=1.78
var _loose:Array[Dictionary]=[]
var _working:Array[Dictionary]=[]
var _bursts:Array[Dictionary]=[]
var _marks:Batch
var _tick:=-1

func _init():
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	var box:=BoxMesh.new()
	box.material=paint
	_marks=Batch.new(box,256)
	add_child(_marks)

func reset():
	_tick=-1
	for d in _loose:d.node.free()
	_loose.clear()
	_working.clear()
	_bursts.clear()
	_marks.finish()

func begin(tick:int):
	if tick<_tick:reset()
	_tick=tick
	_working.clear()
	var now:=(_tick-1)*Sim.STEP
	while not _loose.is_empty() and now-_loose[0].born>=LIFE:
		_loose.pop_front().node.free()
	while not _bursts.is_empty() and now-_bursts[0].born>=.6:
		_bursts.pop_front()

func sync(sim,a:Dictionary,u:Dictionary):
	if u.get("max_hp",0)<=0:return
	var working:bool=u.repair>0
	var prior:bool=a.get("recovering",false)
	a.recovering=working
	if working and not u.get("respawn",false):_working.append(a)
	if a.get("damage_step",-1)==_tick:return
	a.damage_step=_tick
	if u.kind==0 and a.has("drive") and a.get("missing",[])!=u.broken:
		# Restore individual meshes before cloning a panel for the ejection.
		if a.has("tank"):a.tank.set_intact(u.broken.is_empty())
		var source:=Sim.source_for(sim.snap,u.team,u.get("design",""))
		for i in a.get("missing",[]):
			if i not in u.broken:a.model.get_child(i).show()
		for i in u.broken:
			if i<0 or i>=source.parts.size():continue
			var part:Node3D=a.model.get_child(i)
			if not part.visible:continue
			_eject(sim,a,part,source.parts[i],i)
			part.hide()
		a.missing=u.broken.duplicate()
		a.drive.refresh_contacts()
	if u.kind==2 and working!=prior:
		# Fold the tower away and recover exactly the previously active turret.
		a.model.scale.y=.58 if working else 1.0
		if a.has("turrets"):
			a.socket_base.visible=not working
			for key in a.turrets:
				var barrel:Node3D=a.turrets[key]
				if working and barrel.visible:a.parked=key
				barrel.visible=not working and a.get("parked","")==key
	var healed:bool=(prior and not working) or u.get("regen_tick",-100)==_tick
	if healed or (u.damage_tick==_tick and u.last_damage>0):
		if _bursts.size()>=CAP:_bursts.pop_front()
		_bursts.append({"pos":a.target+Vector3.UP*(1.7 if u.kind==2 else 1.0),
			"healed":healed,"born":(_tick-1)*Sim.STEP})

func _eject(sim,a:Dictionary,part:Node3D,spec:Dictionary,index:int):
	if _loose.size()>=CAP:_loose.pop_front().node.free()
	var clone:Node3D=part.duplicate() if a.has("tank") and part==a.tank.pivot else Bricks.make(spec.kind,Color(spec.c))
	add_child(clone)
	var mount:Transform3D=a.root.transform*a.model.transform*part.transform
	var away:Vector3=mount.origin-a.root.position
	away.y=0
	if away.length_squared()<.01:away=Vector3.RIGHT.rotated(Vector3.UP,index*2.4)
	away=away.normalized()
	# Find a reachable landing tile, shortening the throw at cliffs and
	# borders. The rebound below contributes to horizontal travel.
	var floor_y:float=a.root.position.y+.025
	var distance:=0.0
	for j in range(1,7):
		var point:=mount.origin+away*(j*.21)
		var x:=roundi(point.x)
		var z:=roundi(point.z)
		if x<0 or z<0 or x>=sim.n or z>=sim.n:break
		var tile:=int(sim.board.tiles[z*sim.n+x])
		if not Sim.passable(tile) or Sim.y(tile)>mount.origin.y:break
		floor_y=.03 if tile==Sim.SHALLOW else Sim.y(tile)+.025
		distance=j*.21
	var rise:=2.4+.25*(index%3)
	var impact:=sqrt(rise*rise+2.0*GRAVITY*maxf(0,mount.origin.y-floor_y))
	var land:=(rise+impact)/GRAVITY
	var rebound:=.32*impact
	var speed:=distance/(land+.38*2*rebound/GRAVITY)
	_loose.append({"node":clone,"mount":mount,"born":(_tick-1)*Sim.STEP,
		"velocity":away*speed,"axis":Vector3.UP.cross(away),"rise":rise,"ground":floor_y,
		"bounce":rebound,"land":land,"spin":-4.3 if index%2 else 4.3})
	clone.transform=mount

func _fall(d:Dictionary,t:float):
	var age:float=t-d.born
	d.node.visible=age>=0 and age<LIFE
	if not d.node.visible:return
	# A ballistic arc, one damped rebound and a short skid. Keep the same
	# trajectory even if multiple ticks were processed before a render.
	var dt:float=age-d.land
	var bounce:=clampf(dt,0,2*d.bounce/GRAVITY)
	var travel:float=minf(age,d.land)+.38*bounce
	var loc:Vector3=d.mount.origin+d.velocity*travel
	if dt<=0:loc.y+=age*(d.rise-.5*GRAVITY*age)
	else:loc.y=d.ground+bounce*(d.bounce-.5*GRAVITY*bounce)
	var rot:Basis=d.mount.basis.rotated(Vector3.UP,d.spin*travel)
	var tilt:=.65*sin(PI*age/d.land) if dt<=0 else 0.0
	rot=rot.rotated(d.axis,tilt)
	var scale_:=maxf(.001,1.0-smoothstep(LIFE-.4,LIFE,age))
	d.node.transform=Transform3D(rot.scaled(Vector3.ONE*scale_),loc)

func draw_at(t:float,cam:Camera3D):
	for d in _loose:_fall(d,t)
	var view:=cam.basis
	for a in _working:
		var center:Vector3=a.root.position+Vector3.UP*1.14
		# A mint plus with a dark border stays readable against sand or snow.
		var p:Vector3=center+view.x*.96+view.y*(.45+.12*sin(6*t))+view.z*.46
		for i in 2:
			var color:=Color("144d61") if i==0 else Color("5effb5")
			var size_:=Vector3(.29,.73,.09) if i==0 else Vector3(.17,.61,.07)
			_marks.put(p,size_,color,view)
			_marks.put(p,Vector3(size_.y,size_.x,size_.z),color,view)
			p+=view.z*.053
	for e in _bursts:
		var u:float=(t-e.born)/.6
		if u<0 or u>=1:continue
		for i in 6:
			var rot:=view*Basis(Vector3.BACK,TAU*i/6+.24)
			var color:=Color("34f4b1") if e.healed else Color("ffae36")
			var p:Vector3=e.pos+rot.y*(.68+u*.81)+view.z*.68
			_marks.put(p,Vector3(.12,.44,.10)*(1-u),color if i%2 else Color("fffbd2"),rot)
	_marks.finish()

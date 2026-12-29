extends RefCounted
## Per-origin coverage is cached. A view change only projects the map,
## never reruns sight tests. The texture is computed from terrain and
## observed positions only. Stale markers never contribute a firing arc.
const Recon=preload("res://core/turns/operations/recon.gd")
const March=preload("res://core/turns/operations/march.gd")
const Paint=preload("res://shared/rendering/operations/observation.gdshader")
var material:=ShaderMaterial.new()
var _cache:={}
var _map
var _mask:ImageTexture
var _sources:=[]
var _target:=[]
var _base:Image
var _white:=Color(1,0,0)

func _init():
	material.shader=Paint

func _cells(a,src:Array)->PackedInt32Array:
	var key:=Vector3i(src[0],roundi(src[1]*100.),int(src[2]))
	if _cache.has(key):return _cache[key]
	if _cache.size()>=80:_cache.clear()
	var lit:=PackedInt32Array()
	var origin:Vector2i=a.grid.xy(src[0])
	var radius:=ceili(src[1])
	for z in range(maxi(0,origin.y-radius),mini(a.n,origin.y+radius+1)):
		for x in range(maxi(0,origin.x-radius),mini(a.n,origin.x+radius+1)):
			var at:int=x+z*a.n
			if origin.distance_squared_to(Vector2i(x,z))>src[1]*src[1]:continue
			if src[2] or a.direct(src[0],at):lit.append(at)
	_cache[key]=lit
	return lit

func show(a,s:Dictionary,weather:int,id:=-1,from:=-1,kit:=0,fog:Array=[],opposition:=false):
	var sensors:=Recon.sources(a,s,0,weather)
	var ranges:=[]
	if opposition:
		for foe in s.seen[0]:ranges.append([s.cells[foe],a.reach(foe,s.cells[foe],0),false])
	var selected:=[id,from,kit,fog,ranges]
	if _map!=a:
		_map=a
		_mask=null
		_sources.clear()
		_cache.clear()
		material.set_shader_parameter("extent",float(a.n))
	if _sources==sensors and _target==selected:return
	if _sources!=sensors:
		_base=Image.create(a.n,a.n,false,Image.FORMAT_RGBA8)
		for src in sensors:
			for p in _cells(a,src):_base.set_pixel(p%a.n,p/a.n,_white)
		_sources=sensors
	_target=selected
	var img:Image=_base.duplicate()
	if from>=0 and id>=0:
		for p in _cells(a,[from,a.reach(id,from,kit),false]):
			if fog.is_empty() or not March.smoke_blocks(a,fog,from,p):
				var color:=img.get_pixel(p%a.n,p/a.n)
				color.g=1.
				img.set_pixel(p%a.n,p/a.n,color)
	for src in ranges:
		for p in _cells(a,src):
			if not fog.is_empty() and March.smoke_blocks(a,fog,src[0],p):continue
			var color:=img.get_pixel(p%a.n,p/a.n)
			color.b=minf(1.,color.b+.62)
			img.set_pixel(p%a.n,p/a.n,color)
	if not _mask:
		_mask=ImageTexture.create_from_image(img)
		material.set_shader_parameter("chart",_mask)
	else:_mask.update(img)

extends "res://shared/rendering/world/world_stage.gd"
## Keep actual heights, structures, bridges and map landmarks. Small scenery
## is grouped into the same instanced batches as the editor's rendering.
const Arena=preload("res://core/turns/operations/arena.gd")
const Toy=preload("res://shared/rendering/turns/miniatures.gd")
const GRASS=["8cce76","8ece75","8fcf76","91d179"]
const SOIL=["efb961","e2ac52","fec96d","f2c46a"]
const PAVE=["f4d693","f3d38d","f2d391","f0cd89"]
var arena:Arena
var markers:=[]
var survey:=preload("res://shared/rendering/operations/observation.gd").new()
var _plate:MeshInstance3D
var _floor:=false

func load_arena(map:Arena):
	if arena==map:return
	arena=map
	if map.tab=="campaign" and not history_props:
		history_props=CampaignProps.new()
		add_child(history_props)
	for index in 5:_models[index].material=survey.material
	# Socket geometry is shared by the workshop. Keep its material private.
	_models[_socket_index]=_models[_socket_index].duplicate()
	_models[_socket_index].surface_set_material(0,survey.material)
	# Survey material and miniature decorations also depend on the mission.
	load_world(map.board,true,false)
	if _plate:_plate.queue_free()
	var b:=Toy.B.new()
	var middle:=(n-1)*.5
	var p:=Vector3(middle,-1.25,middle)
	var unit:=n/64.
	b._slab(p,Vector3(n+.35,.68,n+.35),Color("20596b"),.78)
	b._slab(p-Vector3.UP*.4,Vector3(n+.03,.45,n+.03),Color("123f51"),.66)
	b._box(p-Vector3.UP*.85,Vector3(n*5,.18,n*5),Color("139aab"))
	for i in 230:
		var delta:=Vector3(sin(i*13.7),0,cos(i*37.13))*(n*.89)
		if maxf(absf(delta.x),absf(delta.z))<middle+1.:continue
		b._slab(p+delta-Vector3.UP*.75,Vector3((i%9*.23+.7)*unit,.024,.16*unit),Color("43bdc6" if i%3 else "87dce1"),.06)
	_plate=Toy.mesh(self,b._finish())
	sunlight.rotation_degrees=Vector3(-50,33,0)
	sunlight.directional_shadow_max_distance=n*2.40
	sunlight.shadow_bias=.045
	sunlight.shadow_normal_bias=.65

func set_weather(value:int):
	# Rain and drifting wisps are drawn over the board in logical pixels.
	# No continually updating particle viewport while a child is thinking.
	_weather=value
	env.background_color=Color("2dabb9")
	env.ambient_light_energy=.52
	env.ambient_light_color=Color(["e1f2ff","ffe7eb","93b4ff","d0e3f6","dff2ff","e2efff"][value])
	sunlight.light_color=Color(["fff4df","ffcd8e","9bc8ff","edf7ff","fffffb","e2f8ff"][value])
	sunlight.light_energy=[.62,.68,.55,.54,.57,.51][value]
	sunlight.shadow_opacity=.44

func chunk(x0:int,z0:int):
	_floor=true
	super.chunk(x0,z0)
	_floor=false
	for z in range(z0,mini(z0+16,n)):
		for x in range(x0,mini(x0+16,n)):
			var i:=x+n*z
			var k:=int(board.tiles[i])%20
			var p:=cell(i)
			var noise:=(x*17+z*107+z*x*31)%19
			if k==3 and x>0 and z>0 and x<n-1 and z<n-1:
				var horizontal:=int(board.tiles[i-1])%20==3 and int(board.tiles[i+1])%20==3
				var vertical:=int(board.tiles[i-n])%20==3 and int(board.tiles[i+n])%20==3
				if horizontal!=vertical:
					for sign_ in [-1,1]:
						var shift:=Vector3(0,.007,.31) if horizontal else Vector3(.31,.007,0)
						piece(p+shift*sign_+Vector3.UP*.01,Vector3(1,.014,.075) if horizontal else Vector3(.075,.014,1),"e3bd77")
			elif k==Sim.BUILDING and arena.tab=="battle":
				piece(p+Vector3.UP*.46,Vector3(.92,.92,.92),"b9bb9b")
				piece(p+Vector3.UP*.96,Vector3(1.01,.24,1.01),"bf6242")
			elif k==1 and noise<2 and n<=64:
				for d in [-1,1]:
					piece(p+Vector3(.18*d,.083,0),Vector3(.091,.18,.051),"479552",0,.4)
			elif k==2 and board.get("battlefield",-1)==1 and n<=64:
				for off in [-.24,.24]:
					piece(p+Vector3(off,.045,0),Vector3(.24,.12,.88),SOIL[noise%4])
			elif k==0:
				for off:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
					var other:=arena.grid.index(Vector2i(x,z)+off)
					if other<0 or int(board.tiles[other])%20 in [0,6,Sim.SHALLOW]:continue
					var edge:=Vector3(off.x,.04,off.y)
					piece(p+edge*.43,Vector3(.95,.018,.10) if off.y else Vector3(.10,.018,.95),"8ce2de")
	finish(_chunks[x0+z0*n])

func piece(p:Vector3,dim:Vector3,tint:String,model:=0,angle:=0.):
	if _floor:
		var noise:=(roundi(p.x)*17+roundi(p.z)*13)%4
		if model==_socket_index:
			if (int(p.x)*13+int(p.z)*7)%9!=0:return
			dim*=.72
		if tint in SHADES[1]:tint=GRASS[noise]
		elif tint in SHADES[2]:tint=SOIL[noise]
		elif tint in SHADES[3]:tint=PAVE[noise]
		elif tint in SHADES[0]:tint=["22b6d1","23b5d3","23b9d5","28bcd4"][noise]
	super.piece(p,dim,tint,model,angle)

func redraw_marks():
	markers=[]
	if arena.tab=="armor":
		super.redraw_marks()
		# The table already has numbered touch labels. Keep the raised
		# apron and lamps, without the billboard covering the two centre tiles.
		for child in armor_marks.get_children():
			if child is Label3D:child.visible=false
		return
	clear(landmarks)
	for side in 2:
		var at:=cell(board.marks[side])
		CampaignProps.castle(self,at,side)
	finish(landmarks)
	for j in 3:
		var beacon:=Node3D.new()
		landmarks.add_child(beacon)
		beacon.position=cell(arena.posts[j])
		markers.append(beacon)
		piece(Vector3.UP*.06,Vector3(1.66,.16,1.66),"745849",4)
		piece(Vector3.UP*.18,Vector3(1.57,.14,1.57),"fce29b",4)
		if arena.transport():
			if arena.tab=="campaign" and arena.index==4:
				CampaignProps._flask(self,Vector3.UP*.41,1.42)
			elif arena.tab=="campaign":
				for dx in [-1,1]:CampaignProps._sack(self,Vector3(dx*.36,.40,0),.96)
				CampaignProps._sack(self,Vector3(0,1.04,0),.92)
			else:
				piece(Vector3.UP*.74,Vector3(1.07,.98,1.04),"dd8336")
				piece(Vector3.UP*.76,Vector3(.23,1.07,1.09),"ffe799")
		elif j==1:
			piece(Vector3.UP*.96,Vector3(.88,1.44,.88),"975b3b")
			piece(Vector3.UP*1.71,Vector3(1.43,.27,1.43),"ffd77d")
			piece(Vector3.UP*2.28,Vector3(1.87,.89,1.87),"365b76",2)
		elif j==2:
			piece(Vector3.UP*.86,Vector3(1.28,1.19,1.23),"fff8da")
			piece(Vector3.UP*1.49,Vector3(1.43,.21,1.43),"169371")
			for dim in [Vector3(.92,.08,.27),Vector3(.27,.08,.92)]:piece(Vector3.UP*1.62,dim,"ffffff")
		else:
			piece(Vector3.UP*1.56,Vector3(.12,2.84,.12),"694432",1)
			piece(Vector3(.68,2.29,0),Vector3(1.35,.86,.09),"ff990f")
			piece(Vector3(.68,2.29,.07),Vector3(.40,.4,.06),"fff5ce")
			piece(Vector3.UP*3.,Vector3(.25,.30,.25),"fdb027",1)
		finish(beacon)

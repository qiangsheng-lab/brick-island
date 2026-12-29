extends RefCounted
## Compact toy silhouettes for a fixed, three-quarter view. One body surface,
## separate rotating axles. All team and role markings are modelled in 3D.
const B=preload("res://shared/rendering/bricks.gd")
const BLUE=Color("1677f4")
const RED=Color("f34e42")
const DARK=Color("213758")
const GOLD=Color("ffc12a")
const IVORY=Color("fff9df")
const WINDOWS=Color("152e4e")
const GLINT=Color("75f9ff")
static var _bodies:={}
static var _wheels:={}
var body:MeshInstance3D
var wheels:Array[MeshInstance3D]=[]
var radius:=.38
var side:int

static func mesh(parent:Node3D,shape:Mesh,at:=Vector3.ZERO)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=shape
	n.position=at
	parent.add_child(n)
	return n

static func _wheel(r:float,width:float,track:bool)->ArrayMesh:
	var b:=B.new()
	for s:int in [-1,1]:
		var center:=Vector3.RIGHT*width*s
		if not track:
			b._drum(center,r,.42,B.RUBBER,Vector3.RIGHT,14)
			for i in 10:
				var m:=Basis(Vector3.RIGHT,TAU*i/10)
				b._box(center+m.y*(r-.015),Vector3(.39,.085,.15),DARK,m)
		var p:=center+Vector3.RIGHT*.20*s
		b._drum(p,r*.82,.10,B.IRON,Vector3.RIGHT,12)
		b._drum(p,r*.63,.134,IVORY,Vector3.RIGHT,10)
		b._drum(p,r*.47,.15,DARK,Vector3.RIGHT,8)
		b._drum(p,r*.22,.165,GOLD,Vector3.RIGHT,6)
		b._box(p+Vector3.UP*r*.48,Vector3(.176,r*.25,r*.18),GOLD)
	return b._finish()

func _init(team:int,id:int):
	side=team
	var tracks:=id in [0,2]
	var half:=.79 if tracks else .75
	radius=.32 if tracks else (.44 if id==1 else .38)
	var code:=id+team*10
	var paint:=BLUE if team==0 else RED
	if not _bodies.has(code):_bodies[code]=_make(id,tracks,paint)
	body=MeshInstance3D.new()
	body.mesh=_bodies[code]
	if not _wheels.has(id):_wheels[id]=_wheel(radius,half,tracks)
	for z in ([-.86,0,.86] if tracks else [-.88,.88]):
		wheels.append(mesh(body,_wheels[id],Vector3(0,radius+.045,z)))
	body.rotation.y=(1.16 if team==0 else -1.16)

func roll(distance:float):
	for pair in wheels:pair.rotation.x+=distance/radius

static func _make(id:int,track:bool,c:Color)->ArrayMesh:
	var b:=B.new()
	var shade:=c.darkened(.30)
	# Chassis and coloured rim.
	b._slab(Vector3(0,.54,0),Vector3(1.55,.54,2.63),DARK,.22)
	b._slab(Vector3(0,.83,0),Vector3(1.69,.24,2.68),c,.2)
	b._slab(Vector3(0,.97,-.06),Vector3(1.61,.10,2.43),IVORY,.11)
	for s:int in [-1,1]:
		if track:
			b._slab(Vector3(s*.78,.398,0),Vector3(.48,.706,2.56),B.RUBBER,.22)
			b._slab(Vector3(s*.80,.83,0),Vector3(.52,.16,2.67),shade,.1)
			for j in 11:
				b._box(Vector3(.8*s,.1,-1.16+j*.232),Vector3(.54,.11,.10),B.IRON)
		else:
			b._slab(Vector3(.78*s,.81,-.04),Vector3(.18,.16,2.32),c,.075)
		b._box(Vector3(s*.52,.83,1.323),Vector3(.33,.17,.11),GOLD)
		b._box(Vector3(s*.52,.85,1.39),Vector3(.27,.10,.04),IVORY)
		b._box(Vector3(s*.49,.8,-1.34),Vector3(.28,.14,.07),Color("ff9551"))
	b._box(Vector3(0,.595,1.32),Vector3(1.17,.16,.16),B.ALLOY)
	if id==2:
		b._drum(Vector3(0,1.08,-.32),.76,.2,DARK,Vector3.UP,12)
		b._slab(Vector3(0,1.4,-.33),Vector3(1.5,.58,1.56),c,.38)
		b._drum(Vector3(0,1.46,.63),.30,.65,DARK,Vector3.BACK,10)
		b._drum(Vector3(0,1.46,1.30),.20,1.05,IVORY,Vector3.BACK,10)
		b._drum(Vector3(0,1.46,1.82),.29,.42,c,Vector3.BACK,10)
		b._drum(Vector3(0,1.46,2.04),.25,.06,WINDOWS,Vector3.BACK,10,.25,.14)
		b._drum(Vector3(0,1.46,2.03),.14,.04,GLINT,Vector3.BACK,10)
		b._drum(Vector3(0,1.755,-.45),.43,.16,shade,Vector3.UP,10)
		b._socket(Vector3(0,1.82,-.45),GOLD,.27,.1)
		for s:int in [-1,1]:
			b._box(Vector3(s*.75,1.41,-.38),Vector3(.06,.13,.78),IVORY)
		return b._finish()
	var z:=.52 if id in [3,4] else -.2
	b._slab(Vector3(0,1.22,z),Vector3(1.38,.46,1.19),c,.18)
	b._slab(Vector3(0,1.61,z),Vector3(1.31,.45,1.09),WINDOWS,.18)
	b._slab(Vector3(0,1.88,z),Vector3(1.43,.15,1.27),c,.2)
	for s:int in [-1,1]:
		b._box(Vector3(.31*s,1.6,z+.55),Vector3(.14,.21,.05),GLINT)
		b._box(Vector3(.66*s,1.72,z+.03),Vector3(.026,.10,.55),GLINT)
		b._socket(Vector3(.35*s,1.95,z-.09),c,.206,.12)
	match id:
		0:
			# Broad folding shield with a brass crossbar.
			b._slab(Vector3(0,1.05,1.27),Vector3(2.13,1.46,.34),DARK,.16)
			b._slab(Vector3(0,1.12,1.46),Vector3(2,1.13,.12),c,.06)
			b._box(Vector3(0,1.12,1.53),Vector3(.21,1.12,.08),IVORY)
			b._box(Vector3(0,1.12,1.53),Vector3(2,.18,.08),IVORY)
			b._drum(Vector3(0,1.12,1.62),.36,.21,GOLD,Vector3.BACK,6,.25)
			for s:int in [-1,1]:b._box(Vector3(s*.97,1.09,1.48),Vector3(.12,1.31,.18),GOLD)
		1:
			b._slab(Vector3(0,1.09,.82),Vector3(1.22,.23,.70),c,.12)
			b._box(Vector3(0,1.21,.82),Vector3(.33,.04,.65),GOLD)
			b._box(Vector3(0,1.31,-1.12),Vector3(.27,.65,.14),DARK)
			b._slab(Vector3(0,1.61,-1.16),Vector3(1.98,.15,.46),GOLD,.13)
			b._drum(Vector3(-.39,1.73,-1.03),.04,1.24,DARK)
			b._box(Vector3(-.39,2.18,-1.31),Vector3(.07,.35,.57),c)
		3:
			b._slab(Vector3(0,1.32,-.67),Vector3(1.68,.57,1.34),shade,.14)
			for s:int in [-1,1]:
				b._slab(Vector3(s*.36,1.79,-.68),Vector3(.68,.61,1.07),GOLD,.14)
				b._box(Vector3(s*.36,2.1,-.68),Vector3(.70,.06,.17),IVORY)
				b._box(Vector3(s*.71,1.84,-.68),Vector3(.06,.49,.17),IVORY)
		4:
			b._slab(Vector3(0,1.57,-.69),Vector3(1.68,1.12,1.25),IVORY,.14)
			for s:int in [-1,1]:
				for dim in [Vector3(.07,.62,.2),Vector3(.07,.2,.62)]:
					b._box(Vector3(.84*s,1.59,-.67),dim,Color("049866"))
			b._slab(Vector3(0,2.21,-.64),Vector3(1.06,.18,.4),Color("00bf90"),.08)
	return b._finish()

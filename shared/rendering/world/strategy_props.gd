extends RefCounted
## Compact silhouettes with the same batched pieces as the board. A resource
## stack, a relay mast and a vehicle garage are distinct even without labels.
const R=preload("res://core/strategy/roster.gd")
const STEEL="375676"
const LIGHT="e1f1ff"
const GREEN="10bb91"
const GOLD="ffb929"

static func landmarks(stage):
	for cell in stage.board.mines:
		var p:Vector3=stage.cell(cell)
		stage.piece(p+Vector3.UP*.13,Vector3(2,.26,1.74),STEEL)
		for j in 5:
			var block:=p+Vector3(.84*(j%2)-.42,.48+.45*(j/2),.56 if j==3 else -.16)
			stage.piece(block,Vector3(.81,.42,.89),GOLD if j%2 else "ff8535")
			for x in [-.2,.2]:
				stage.piece(block+Vector3(x,.24,0),Vector3(.27,.09,.27),"ffe4a3",1)
	for cell in stage.board.posts:
		var p:Vector3=stage.cell(cell)
		stage.piece(p+Vector3.UP*.12,Vector3(2.1,.23,2.1),STEEL,4)
		stage.piece(p+Vector3.UP*.33,Vector3(1.8,.18,1.8),LIGHT,4)
		stage.piece(p+Vector3.UP*.67,Vector3(.9,.63,.9),GREEN)
		stage.piece(p+Vector3.UP*1.45,Vector3(.16,1.4,.16),STEEL,1)
		for j in 3:stage.piece(p+Vector3.UP*(1.68+j*.29),Vector3(.98-.25*j,.12,.98-.25*j),GOLD,4)
		stage.piece(p+Vector3.UP*2.49,Vector3(.24,.28,.24),LIGHT,1)
	stage.finish(stage.landmarks)

static func building(stage,design:String,ink:String):
	if design=="hq":return # The base is already part of the campaign scene.
	stage.piece(Vector3.UP*.1,Vector3(1.92,.2,1.82),STEEL)
	stage.piece(Vector3.UP*.62,Vector3(1.64,1.02,1.51),LIGHT)
	stage.piece(Vector3.UP*1.15,Vector3(1.85,.26,1.75),ink)
	if design=="station":
		for d in [Vector3(.28,.12,1.29),Vector3(1.29,.12,.28)]:stage.piece(Vector3.UP*1.34,d,"68ffd1")
		for side in [-1,1]:
			stage.piece(Vector3(0,.65,.77*side),Vector3(1.25,.84,.07),GREEN)
			stage.piece(Vector3(0,.65,.81*side),Vector3(.18,.62,.07),LIGHT)
			stage.piece(Vector3(0,.65,.81*side),Vector3(.63,.18,.07),LIGHT)
	else:
		for j in 4:
			stage.piece(Vector3(0,.28+j*.22,.79),Vector3(1.22,.19,.09),STEEL)
		for x in [-.56,.56]:
			stage.piece(Vector3(x,1.59,-.47),Vector3(.34,.75,.34),STEEL,1)
			stage.piece(Vector3(x,1.97,-.47),Vector3(.36,.21,.36),GOLD,1)
			stage.piece(Vector3(x,1.06,.86),Vector3(.28,.12,.09),"fffb90")
		stage.piece(Vector3(0,1.35,.32),Vector3(1.5,.14,.48),LIGHT)

static func progress(a:Dictionary,u:Dictionary):
	if u.design=="hq":return
	var amount:float=1.0-float(u.left)/R.TIME[u.design]
	a.root.scale.y=.18+.82*amount

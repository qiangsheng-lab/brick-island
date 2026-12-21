extends SceneTree
## Installation works on the player's unmodified assembly. Every adapter
## is a real, editable catalog item and the weapon is always last.
const Bricks=preload("res://shared/rendering/bricks.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const Mount=preload("res://core/weapons/weapon_mount.gd")
const GUNS=["bubble_cannon","frost_cannon","pulse_cannon"]
const SHIELD="shield_emitter"
const COLOR="66e6f9"
var checks:=0
var failures:=0

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func _electrical():
	var parts:=[]
	Bricks._add(parts,"battery",-4,-4,0,COLOR)
	Bricks._add(parts,"plate_1x16",-8,-1,5,COLOR,1)
	Bricks._add(parts,GUNS[0],6,-1,6,COLOR)
	Bricks._add(parts,GUNS[1],8,2,6,COLOR)
	Bricks._add(parts,GUNS[2],8,-1,6,COLOR,1)
	Bricks._add(parts,SHIELD,-8,-3,4,COLOR)
	check(Mount.linked(parts)==[2,4,5],"A face conducts power on all three axes, but an edge does not")
	check(Mount.linked(Assembly.turn(parts))==[2,4,5],"Rotating the assembly keeps electrical paths")
	check(Mount.linked(Assembly.turn(parts,true))==[2,4,5],"Mirror keeps electrical paths")
	check(Mount.linked(JSON.parse_string(JSON.stringify(parts)))==[2,4,5],"Reload with JSON coordinates")
	parts.remove_at(1)
	check(Mount.linked(parts).is_empty(),"Removing the only conductor unpowers every weapon")
	var disconnected:=Mount.suggest(parts,GUNS[0],COLOR)
	check(disconnected.error.is_empty(),"An isolated decoration does not prevent a powered install")
	parts.remove_at(0)
	check(Mount.linked(parts).is_empty(),"No power without a cell")
	_rejected(parts,GUNS[0],"Battery-less assembly")
	_rejected([],GUNS[0],"Empty assembly")

func _rejected(parts:Array,kind:String,tag:String):
	var saved:=parts.duplicate(true)
	var r:=Mount.suggest(parts,kind,COLOR)
	check(not r.error.is_empty() and r.parts.is_empty() and parts==saved,tag+" leaves the draft untouched")

func _constraints():
	var parts:=[]
	Bricks._add(parts,"battery",44,44,175,COLOR)
	_rejected(parts,SHIELD,"No headroom")
	parts[0].y=0
	_rejected(parts,"motor","Non-weapon")
	_rejected(parts,"unknown","Unknown kind")
	var fit:=Mount.suggest(parts,GUNS[2],COLOR)
	check(fit.error.is_empty() and Assembly.problem(fit.parts,parts).is_empty(),"Fits at the board boundary")
	for blocked in ["wheel","track","canopy","antenna","scanner","light","tile_4x4"]:
		var top:=parts.duplicate(true)
		top[0].x=-2
		top[0].z=-2
		var spec:Dictionary=Bricks.catalog()[blocked]
		for x in range(-2,2,spec.w):
			for z in range(-2,2,spec.d):Bricks._add(top,blocked,x,z,5,COLOR)
		_rejected(top,GUNS[0],"No direct mounting on "+blocked)

func _install(parts:Array,kind:String,tag:String)->bool:
	var prev:=parts.duplicate(true)
	var fit:=Mount.suggest(parts,kind,COLOR)
	check(parts==prev,tag+" suggests without editing")
	check(fit.error.is_empty() and not fit.parts.is_empty(),tag+" has a powered location")
	if fit.parts.is_empty():return false
	var gun:Dictionary=fit.parts.back()
	check(gun.kind==kind and gun.c==COLOR and gun.r==0,tag+" preserves color and forward orientation")
	for p in fit.parts:
		check(Assembly.problem([p],parts).is_empty(),tag+" fits its slot without collisions")
		parts.append(p)
	return true

func _presets():
	var models:=Bricks.presets()
	var vehicles:=0
	for title in models:
		var kit:Array=models[title]
		if not kit.any(func(p):return p.kind=="battery"):
			_rejected(kit,SHIELD,title)
			continue
		vehicles+=1
		# Cannons share a footprint; only the smaller shield changes the
		# geometry when the child chooses a different order of assembly.
		for i in 4:
			var order:=GUNS.duplicate()
			order.insert(i,SHIELD)
			var parts:=kit.duplicate(true)
			var wanted:=[]
			for kind in order:
				if not _install(parts,kind,title+" "+kind):break
				wanted.append(parts.size()-1)
			check(wanted.size()==4 and Mount.linked(parts)==wanted,title+" powers four kinds at once")
			if i==3:_rejected(parts,GUNS[1],title+" duplicate")
	check(vehicles==8,"Exercised every powered preset")

func _initialize():
	_electrical()
	_constraints()
	_presets()
	print("Weapon mounts: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

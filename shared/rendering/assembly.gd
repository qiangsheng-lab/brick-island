extends "res://core/building/assembly_grid.gd"
## Instantiate the same grid data used by gameplay and the editor.
const Bricks = preload("res://shared/rendering/bricks.gd")

static func place(n:Node3D,p:Dictionary):
	n.position=position(p)
	n.rotation.y=int(p.r)*PI/2
	n.scale.x=-1 if p.get("flip",false) else 1

static func make(parts:Array,center:=true)->Node3D:
	var root:=Node3D.new()
	var a:=bounds(parts)
	var off:=Vector3(a.get_center().x,a.position.y*UNIT,a.get_center().z) if center else Vector3.ZERO
	for p in parts:
		var n:Node3D=Bricks.make(p.kind,Color(p.c))
		place(n,p)
		n.position-=off
		root.add_child(n)
	return root

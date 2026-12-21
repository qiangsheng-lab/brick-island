extends RefCounted
const Bricks=preload("res://bricks.gd")
const UNIT=.36

static func dims(p:Dictionary)->Vector3i:
	var k:Dictionary=Bricks.catalog()[p.kind]
	return Vector3i(k.d,k.h,k.w) if int(p.r)%2 else Vector3i(k.w,k.h,k.d)

static func grid(p:Dictionary)->AABB:
	return AABB(Vector3(p.x,p.y,p.z),Vector3(dims(p)))

static func bounds(parts:Array)->AABB:
	if parts.is_empty(): return AABB()
	var a:=grid(parts[0])
	for i in range(1,parts.size()): a=a.merge(grid(parts[i]))
	return a

static func position(p:Dictionary)->Vector3:
	var q:=grid(p)
	return Vector3(q.get_center().x,p.y*UNIT,q.get_center().z)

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

static func offset(parts:Array,delta:Vector3i)->Array:
	var out:=parts.duplicate(true)
	for p in out:
		p.x=int(p.x)+delta.x
		p.y=int(p.y)+delta.y
		p.z=int(p.z)+delta.z
	return out

static func turn(parts:Array,mirror:=false)->Array:
	var a:=bounds(parts)
	var out:=parts.duplicate(true)
	var shift:=roundi((a.size.x-a.size.z)*.5)
	for p in out:
		var q:=grid(p)
		if mirror:
			p.x=roundi(a.position.x+a.end.x-q.end.x)
			p.r=posmod(-int(p.r),4)
			p.flip=not p.get("flip",false)
		else:
			p.x=roundi(a.position.x+shift+q.position.z-a.position.z)
			p.z=roundi(a.position.z-shift+a.end.x-q.end.x)
			p.r=posmod(int(p.r)+1,4)
	return out

static func problem(candidate:Array,others:Array)->String:
	for p in candidate:
		var a:=grid(p)
		if a.position.y<0 or a.end.y>180 or a.position.x< -48 or a.position.z< -48 or a.end.x>48 or a.end.z>48:
			return "超出拼装区了，试试移回底板"
		for b in others:
			if a.intersects(grid(b)): return "这里有零件了，先移到空位再试"
	return ""

extends RefCounted
## Shared grid maths for workshop editing, collision checks and simulation.
## No mesh construction or scene dependencies.
const Parts = preload("res://core/building/part_catalog.gd")
const UNIT = Parts.UNIT

static func dims(p:Dictionary)->Vector3i:
	var k:Dictionary=Parts.catalog()[p.kind]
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
	var boxes:Array[AABB]=[]
	for other in others:boxes.append(grid(other))
	return problem_grid(candidate,boxes)

# The workshop already has the placed pieces' bounds for picking. A moved
# group may occupy its old space, but it must not overlap another piece.
static func problem_grid(candidate:Array,boxes:Array[AABB],ignore:Array=[])->String:
	for p in candidate:
		var a:=grid(p)
		if a.position.y<0 or a.end.y>180 or a.position.x< -48 or a.position.z< -48 or a.end.x>48 or a.end.z>48:
			return "超出拼装区了，试试移回底板"
		for i in boxes.size():
			if a.intersects(boxes[i]) and i not in ignore:return "这里有零件了，先移到空位再试"
	return ""

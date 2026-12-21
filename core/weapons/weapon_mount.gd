extends RefCounted
## Follow the same grid-face power bus as the mechanical lab. The workshop
## may also contain disconnected decorations, so merely owning a cell isn't
## enough to activate a weapon on the other side of the board.
const Bricks=preload("res://core/building/part_catalog.gd")
const Assembly=preload("res://core/building/assembly_grid.gd")

static func _powered(parts:Array)->Dictionary:
	var power:={}
	var queue:Array[int]=[]
	for i in parts.size():
		if parts[i].kind=="battery":
			power[i]=true
			queue.append(i)
	if queue.is_empty():return power

	# Index low faces in small patches. Only compare rectangles sharing a
	# patch of the same plane, even when many pieces occupy the same layer.
	var faces:=[{},{},{}]
	var edges:=[]
	var boxes:Array[AABB]=[]
	for i in parts.size():
		var box:=Assembly.grid(parts[i])
		boxes.append(box)
		edges.append([])
		for a in 3:
			var b:=(a+1)%3
			var c:=(a+2)%3
			for u in range(int(box.position[b])>>3,((int(box.end[b])-1)>>3)+1):
				for v in range(int(box.position[c])>>3,((int(box.end[c])-1)>>3)+1):
					var patch:=Vector3i(box.position[a],u,v)
					if not faces[a].has(patch):faces[a][patch]=[]
					faces[a][patch].append(i)
	for i in boxes.size():
		var box:=boxes[i]
		for a in 3:
			var b:=(a+1)%3
			var c:=(a+2)%3
			for u in range(int(box.position[b])>>3,((int(box.end[b])-1)>>3)+1):
				for v in range(int(box.position[c])>>3,((int(box.end[c])-1)>>3)+1):
					for j in faces[a].get(Vector3i(box.end[a],u,v),[]):
						var other:=boxes[j]
						if box.position[b]>=other.end[b] or other.position[b]>=box.end[b]:continue
						if box.position[c]>=other.end[c] or other.position[c]>=box.end[c]:continue
						if j not in edges[i]:
							edges[i].append(j)
							edges[j].append(i)
	while not queue.is_empty():
		var i:int=queue.pop_back()
		for j in edges[i]:
			if not power.has(j):
				power[j]=true
				queue.append(j)
	return power

static func linked(parts:Array)->Array[int]:
	var indices:Array[int]=[]
	var catalog:=Bricks.catalog()
	var power:=_powered(parts)
	for i in parts.size():
		if power.has(i) and catalog[parts[i].kind].role=="weapon":indices.append(i)
	return indices

enum { VOID, FRAGILE, LAMP, FLAT, RAIL, STUD }
# A cell stores the top layer and surface kind. Only studs wired to the
# battery count as anchors. Keep modules clear of wheels, glass and lamps.
static func _surface(part:Dictionary,box:AABB,pt:Vector2i)->int:
	match Bricks.catalog()[part.kind].profile:
		"plate","brick","cargo","motor","battery","controller","servo","vent","port":return STUD
		"light":return LAMP
		"tile","badge":return FLAT
		"rail":return RAIL
		"round":
			var d:=Vector2(pt.x+.5-box.get_center().x,pt.y+.5-box.get_center().z)
			return STUD if Bricks.round_socket(box.size.x,d) else FLAT
		"slope","stripe":
			if Bricks.catalog()[part.kind].d==1:return FLAT
			var back:=[pt.y==box.position.z,pt.x==box.position.x,pt.y==box.end.z-1,pt.x==box.end.x-1]
			return STUD if back[int(part.r)%4] else FLAT
	return FRAGILE

static func _roof(parts:Array,power:Dictionary)->Dictionary:
	var roof:={}
	for i in parts.size():
		var p:Dictionary=parts[i]
		var box:=Assembly.grid(p)
		var top:=int(box.end.y)
		for x in range(box.position.x,box.end.x):
			for z in range(box.position.z,box.end.z):
				var pt:=Vector2i(x,z)
				if not roof.has(pt) or top>roof[pt].x:
					roof[pt]=Vector2i(top,_surface(p,box,pt) if power.has(i) else FRAGILE)
	return roof

static func _error(reason:String)->Dictionary:
	return {"parts":[],"error":reason}

# All four modules share a two-stud-wide base and point along +Z.
static func _site(at:Vector2i,spec:Dictionary,offsets:Array[Vector2i],roof:Dictionary,center:Vector3)->Dictionary:
	if at.x< -48 or at.y< -48 or at.x+spec.w>48 or at.y+spec.d>48:return {}
	var y:=0
	var low:=180
	for offset in offsets:
		var col:Vector2i=roof.get(at+offset,Vector2i.ZERO)
		if col.x==0:return {}
		low=mini(low,col.x)
		y=maxi(y,col.x+int(col.y in [FRAGILE,LAMP]))
	if y+spec.h>180 or y-low>4:return {}
	var anchors:=0
	var studs:=0
	var pads:=[]
	var room:=false
	for row in spec.d:
		var pt:=at+Vector2i(0,row)
		var a:Vector2i=roof[pt]
		var b:Vector2i=roof[pt+Vector2i.RIGHT]
		for top in [a,b]:
			if top.x==y and top.y==STUD:
				anchors+=1
				studs+=1
		# Bridge a recessed rail or lower pair of studs with ordinary
		# plates, but only if a real powered anchor supports the mount.
		var lamp:=a.x==b.x and STUD in [a.y,b.y] and LAMP in [a.y,b.y]
		if ((a==b and a.y in [STUD,RAIL]) or lamp) and y-a.x in [1,2,3,4]:
			pads.append(Vector2i(row,a.x))
			if a.y==STUD or lamp:anchors+=2
			studs+=2
		if (a==b and a.y==STUD) or lamp:
			for side in [-2,2]:
				var p:Vector2i=pt+Vector2i(side,0)
				var c:Vector2i=roof.get(p,Vector2i.ZERO)
				var d:Vector2i=roof.get(p+Vector2i.RIGHT,Vector2i.ZERO)
				if c.x==a.x and d.x==a.x and STUD in [c.y,d.y]:room=true
	if anchors<2:return {}
	var dx:=absf(at.x+spec.w*.5-center.x)
	var dz:float=at.y+spec.d*.5-center.z
	# Prefer more support and leave space for a second module. Shields
	# go toward the back, launchers prefer a clear view of the road.
	var score:=studs*6+int(room)*2.5+y*.8-dx*1.5-absf(dz)*.4
	score-=pads.size()*1.2+(y-low)*.2
	if spec.profile=="shield_emitter":score-=clampf(dz,-4,4)*3
	else:
		for step in 8:
			var z:int=at.y+spec.d+step
			if roof.get(Vector2i(at.x,z),Vector2i.ZERO).x>y+3 or roof.get(Vector2i(at.x+1,z),Vector2i.ZERO).x>y+3:
				score-=30
				break
	return {"at":at,"y":y,"pads":pads,"score":score}

# Merge neighbouring spacers, using one brick instead of three plates.
# The caller can insert these ordinary pieces as one undoable edit.
static func _kit(site:Dictionary,kind:String,color:String)->Array:
	var at:Vector2i=site.at
	var y:int=site.y
	var pads:Array=site.pads
	var kit:=[]
	var catalog:=Bricks.catalog()
	var i:=0
	while i<pads.size():
		var pad:Vector2i=pads[i]
		var count:=1
		while i+count<pads.size() and pads[i+count]==pad+Vector2i.RIGHT*count:count+=1
		var layer:=pad.y
		while layer<y:
			var unit:="brick" if y-layer>=3 else "plate"
			var shape:=unit+("_1x2" if count==1 else "_2x%d"%count)
			kit.append({"kind":shape,"x":at.x,"y":layer,"z":at.y+pad.x,"c":"344967","r":int(count==1)})
			layer+=catalog[shape].h
		i+=count
	kit.append({"kind":kind,"x":at.x,"y":y,"z":at.y,"c":color,"r":0})
	return kit

static func suggest(parts:Array,kind:String,color:String)->Dictionary:
	var catalog:=Bricks.catalog()
	if not catalog.has(kind) or catalog[kind].role!="weapon":return _error("请选择一个武器零件")
	if parts.is_empty():return _error("先搭好车身，装上电池组再来试试")
	var power:=_powered(parts)
	if power.is_empty():return _error("车身还没有电池组。先到「动力」装一块电池组")
	for i in power:
		if parts[i].kind==kind:return _error("已经装好"+catalog[kind].name+"了，同类效果不叠加")

	var roof:=_roof(parts,power)
	var center:=Assembly.bounds(parts).get_center()
	var offsets:Array[Vector2i]=[]
	var spec:Dictionary=catalog[kind]
	for dx in spec.w:
		for dz in spec.d:offsets.append(Vector2i(dx,dz))
	var options:={}
	for pt in roof:
		if roof[pt].y==STUD:
			for offset in offsets:options[pt-offset]=true
	var best:={}
	for at:Vector2i in options:
		var site:=_site(at,spec,offsets,roof,center)
		if not site.is_empty() and (best.is_empty() or site.score>best.score):best=site
	if best.is_empty():return _error("车顶没有合适的安装位，试试先加块薄板")
	return {"parts":_kit(best,kind,color),"error":""}

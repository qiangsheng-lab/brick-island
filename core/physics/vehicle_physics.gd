extends RefCounted
## Analyze an assembly without constructing a trial page or a scene.
# The transmission is a graph whose mechanical edges are a subset of face
# connections. x is the shaft axis. Only touching pairs of gears transfer
# rotation across y/z. Plates carry an automatic low-voltage power bus.
const Bricks = preload("res://core/building/part_catalog.gd")
const AXIAL = ["motor", "gear", "axle", "wheel", "track"]
const ROLLING = ["wheel", "track"]

static func _trace(prev: Dictionary, i: int) -> Array:
	var chain := []
	while i >= 0:
		chain.push_front(i)
		i = prev[i]
	return chain

# Loose link bricks can also form a track. Require a single closed contour
# around the wheel in its rolling plane; a stack of loose links adds no grip.
static func _link_loops(defs:Array, edges:Array, lows:Array[Vector3i], highs:Array[Vector3i], parts:Array, shafts:Array) -> Dictionary:
	var loops := {}
	var seen := {}
	for i in defs.size():
		if defs[i].role!="link" or seen.has(i): continue
		var axis := 0 if int(parts[i].r)%2==0 else 2
		var forward := 2-axis
		var low:Vector3i = lows[i]
		var high:Vector3i = highs[i]
		var open := [i]
		var links := []
		var wheels := {}
		var closed := true
		seen[i] = true
		while not open.is_empty():
			var j:int = open.pop_back()
			links.append(j)
			low = low.min(lows[j])
			high = high.max(highs[j])
			var neighbors := 0
			for k in edges[j]:
				if defs[k].role=="wheel" and int(parts[i].r)%2==int(parts[k].r)%2:
					wheels[k] = true
				if defs[k].role!="link" or lows[k][axis]!=low[axis] or highs[k][axis]!=high[axis]: continue
				neighbors += 1
				if not seen.has(k):
					open.append(k)
					seen[k] = true
			if neighbors!=2: closed = false
		if not closed or links.size()<6: continue
		var last := -1
		for w in wheels:
			if lows[w][forward] <= low[forward] or highs[w][forward] >= high[forward]: continue
			if lows[w].y <= low.y or highs[w].y >= high.y: continue
			loops[w] = links
			if last>=0:
				var gain:float = float(defs[last].d)/float(defs[w].d)
				shafts[last].append([w,gain])
				shafts[w].append([last,1.0/gain])
			last = w
	return loops

static func analyze(parts: Array) -> Dictionary:
	var catalog := Bricks.catalog()
	var result := {"speed":0.0, "grip":0.0, "power":0.0, "mass":0.0, "ratio":1.0, "motors":0, "drives":0, "cells":0, "connected":0, "track":false, "paths":[], "spins":{}, "links":{}, "reason":"", "code":"ok"}
	var defs := []
	var lows : Array[Vector3i] = []
	var highs : Array[Vector3i] = []
	var faces := [{},{},{}]
	var edges := []
	var shafts := []
	var batteries := []
	var motors := []
	var bottom := 999999
	for i in parts.size():
		var part:Dictionary = parts[i]
		var d: Dictionary = catalog.get(part.kind, {"role":"brick", "mass":0.0, "w":1,"d":1,"h":1})
		defs.append(d)
		result.mass += float(d.mass)
		if d.role == "motor": motors.append(i)
		if d.role == "battery": batteries.append(i)
		var rot := (int(part.r) % 2) != 0
		var lo := Vector3i(int(part.x),int(part.y),int(part.z))
		var hi := lo + Vector3i(int(d.d if rot else d.w),int(d.h),int(d.w if rot else d.d))
		bottom = mini(bottom,lo.y)
		lows.append(lo)
		highs.append(hi)
		edges.append([])
		shafts.append([])
		for a in 3:
			if not faces[a].has(lo[a]): faces[a][lo[a]] = []
			faces[a][lo[a]].append(i)
	result.cells = batteries.size()
	result.motors = motors.size()
	for i in parts.size():
		var role: String = defs[i].role
		for a in 3:
			var b := (a+1)%3
			var c := (a+2)%3
			for j in faces[a].get(highs[i][a],[]):
				if lows[j][b] >= highs[i][b] or highs[j][b] <= lows[i][b]: continue
				if lows[j][c] >= highs[i][c] or highs[j][c] <= lows[i][c]: continue
				edges[i].append(j)
				edges[j].append(i)
				if role not in AXIAL or defs[j].role not in AXIAL: continue
				var axis := 0 if int(parts[i].r)%2 == 0 else 2
				var other := 0 if int(parts[j].r)%2 == 0 else 2
				if axis != other: continue
				if a == axis:
					# The drive wheel on a track can slide along its axle slot.
					# Other couplings need a coaxial contact within one stud.
					if "track" not in [role,defs[j].role]:
						var center_delta:Vector3i = (lows[i]+highs[i]-lows[j]-highs[j]).abs()
						if center_delta.y>3 or center_delta[2-axis]>2: continue
					shafts[i].append([j,1.0])
					shafts[j].append([i,1.0])
				elif role == "gear" and defs[j].role == "gear":
					var gain := -float(defs[i].get("teeth",8))/float(defs[j].get("teeth",8))
					shafts[i].append([j,gain])
					shafts[j].append([i,1.0/gain])
	var loops := _link_loops(defs,edges,lows,highs,parts,shafts)
	var bus := {}
	var queue := batteries.duplicate()
	for i in batteries: bus[i] = -1
	while not queue.is_empty():
		var i:int = queue.pop_front()
		for j in edges[i]:
			if not bus.has(j):
				bus[j] = i
				queue.append(j)
	var prev := {}
	var rev := {}
	for i in motors:
		if bus.has(i):
			prev[i] = -1
			rev[i] = 1.0
			queue.append(i)
	var rolling := []
	var grounded := []
	for i in defs.size():
		if defs[i].role in ROLLING:
			rolling.append(i)
			if lows[i].y <= bottom+1: grounded.append(i)
	while not queue.is_empty():
		var i:int = queue.pop_front()
		for edge in shafts[i]:
			var j:int = edge[0]
			if prev.has(j): continue
			prev[j] = i
			rev[j] = rev[i] * edge[1]
			queue.append(j)
	result.drives = rolling.size()
	result.spins = rev
	var sources := {}
	var active_cells := {}
	var ratios := 0.0
	var tread_count := 0
	for i in grounded:
		if prev.has(i):
			var shaft := _trace(prev, i)
			var supply := _trace(bus, shaft[0])
			sources[shaft[0]] = true
			active_cells[supply[0]] = true
			supply.pop_back()
			result.paths.append(supply + shaft)
			result.connected += 1
			ratios += clampf(1.0/absf(rev[i]),0.25,5.0)
			if defs[i].role == "track" or loops.has(i): tread_count += 1
			if loops.has(i): result.links[i] = loops[i]
	var issue := []
	if parts.is_empty(): issue = ["empty","先在工坊拼一辆车，再来试车。"]
	elif batteries.is_empty(): issue = ["battery","缺少电池。把电池接到车身上供电。"]
	elif motors.is_empty(): issue = ["motor","缺少电机。请在动力区添加电机。"]
	elif prev.is_empty(): issue = ["wire","电池与电机分离。用积木把它们连成一体。"]
	elif rolling.is_empty(): issue = ["drive","安装履带或车轮，将它们与电机相连。"]
	elif grounded.is_empty(): issue = ["clearance","车底触地。请把车轮或履带装低一些。"]
	elif sources.is_empty(): issue = ["shaft","传动中断。让电机的轴端贴合车轮、履带或传动轴。"]
	if not issue.is_empty():
		result.code = issue[0]
		result.reason = issue[1]
		return result
	result.track = tread_count > 0
	result.ratio = ratios/result.connected
	result.power = minf(sources.size()*0.5, active_cells.size()*1.1)
	var load := maxf(0.32, result.mass/18.0)
	var supply_ratio: float = result.power/load
	result.speed = clampf(1.18*sqrt(supply_ratio)/pow(result.ratio,0.65),0.12,2.1)
	result.grip = clampf(0.46+tread_count*0.28+(result.connected-tread_count)*0.085,0.46,1.5)
	result.reason = "动力通畅，%d 个驱动件已接入。" % result.connected
	if result.connected < result.drives:
		result.reason = "%d 个主动轮，%d 个从动轮。试试增加动力连接。" % [result.connected, result.drives-result.connected]
	if not result.links.is_empty():
		result.reason = "履带闭合，%d 个轮组获得额外抓地力。" % result.links.size()
	return result

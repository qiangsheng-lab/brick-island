extends RefCounted
## Text and readings used by both the moving truck and the inspector.
## A bridge's load share is not a member's capacity utilization.
const Rules=preload("res://features/bridge/bridge_rules.gd")
const EPS=1.0e-7

static func percent(ratio:float)->String:
	# Keep a near-limit result on the right side of the pass/fail boundary.
	if ratio>1.0 and ratio<1.005:return ">100%"
	if ratio<1.0 and ratio>=.995:return "<100%"
	if ratio>EPS and ratio<.005:return "<1%"
	return "%.0f%%"%(ratio*100)

static func part_name(s:Dictionary,id:int)->String:
	match s.kind:
		"deck":return "第 %d 段桥面"%(id+1)
		"brace":return "第 %d 格%s斜撑"%[floori(minf(s.a.x,s.b.x))+1,"左" if s.a.y==0 else "右"]
		"beam":return "第 %d 根横梁"%(floori(s.a.x)+1)
		_:return "%d 格处的桥墩"%roundi(s.a.x)

static func info(run,id:int)->Dictionary:
	var f:Dictionary=run.frame
	var s:Dictionary=run.slots[id]
	var axial:float=f.axial[id]
	var limit:=Rules.AXIAL_LIMIT if s.kind=="deck" else (Rules.PIER_LIMIT if s.kind=="pier" else Rules.ROD_LIMIT)
	var result:={"name":part_name(s,id),"ratio":f.stress[id],"active":f.active.has(id),
		"axial":absf(axial),"direction":"拉力" if axial>0 else "压力","limit":limit,
		"kind":s.kind,"governs":"axial","moment":0.0,"sag":0.0,"axial_ratio":absf(axial)/limit}
	if absf(axial)<EPS:result.direction="轴力"
	if s.kind=="deck":
		result.moment=maxf(absf(f.moments[id]),absf(f.moments[id+1]))
		result.sag=maxf(absf(f.dy[id]),absf(f.dy[id+1]))
		result.moment_ratio=result.moment/Rules.MOMENT_LIMIT
		result.sag_ratio=result.sag/Rules.DEFLECTION_LIMIT
		result.strength=result.moment_ratio+result.axial_ratio
		result.governs="sag" if result.sag_ratio>result.strength else "strength"
	return result

static func reason(d:Dictionary)->String:
	if not d.active:return "没接通支撑，暂时帮不上忙。"
	if d.governs=="sag":return "挠度 %.4f 格，上限 %.2f 格。"%[d.sag,Rules.DEFLECTION_LIMIT]
	if d.governs=="strength":
		if d.axial_ratio>EPS:
			return "弯矩用掉 %s，%s再用掉 %s。"%[percent(d.moment_ratio),d.direction,percent(d.axial_ratio)]
		return "弯矩 %.2f，上限 %.2f。"%[d.moment,Rules.MOMENT_LIMIT]
	return "%s %.2f，上限 %.0f。"%[d.direction,d.axial,d.limit]

static func why(d:Dictionary)->String:
	if not d.active:
		return "这块占了预算，却没能加固桥面。两组 V 形斜撑的底端要用一排连续的横梁连起来，才能一起分担力。"
	if d.kind=="pier":
		if d.axial<EPS:return "车在这里时，桥墩几乎不用出力。把车移近它，看读数怎么变。"
		if d.direction=="拉力":return "这里的桥面想翘起来，桥墩的固定扣把它向下拉住，所以桥墩受拉。"
		return "桥面压着桥墩，桥墩也向上托住桥面。多了这个支点，桥面悬空的一段变短了。"
	if d.kind!="deck":
		if d.axial<EPS:return "它已经接好，但车在这里时几乎没有拉压。移动车，看看它什么时候出力。"
		var motion:="两头被往外拉，积木会伸长一点。" if d.direction=="拉力" else "两头被往里挤，积木会缩短一点。"
		return motion+("横梁把两组斜撑连起来，帮桥面抵抗弯曲。" if d.kind=="beam" else "斜撑把力传到所连接的桥面和横梁。")
	if d.governs=="sag":
		return "桥面离开原来位置的距离叫挠度。这里先要管住变形，缩短悬空的一段或用三角形加固。"
	if d.axial>EPS:
		return "桥面既会弯，还受到沿桥面的%s。两项要一起算，再和挠度用量比，取较大值。"%d.direction
	return "弯矩表示让桥面弯曲的作用有多强。这段桥面主要在抵抗弯曲，沿着桥面的拉压几乎为零。"

static func balance(f:Dictionary)->Dictionary:
	var down:=0.0
	var up:=0.0
	var hold:=0.0
	var clockwise:=0.0
	var counter:=0.0
	for i in f.weights.size():
		down+=f.weights[i]
		clockwise+=i*f.weights[i]
		var force:float=f.reactions[i]
		up+=maxf(0,force)
		hold+=maxf(0,-force)
		counter+=i*force
	return {"up":up,"hold":hold,"total":down,"truck":maxf(0,down-f.dead_load),
		"clockwise":clockwise,"counter":counter}

static func support_text(f:Dictionary)->String:
	var b:=balance(f)
	if b.hold>.005:return "上托 %.2f，扣子下拉 %.2f 防止翘起。\n合起来托住 %.2f 的重量。"%[b.up,b.hold,b.total]
	return "车轮下压 %.2f，桥自重 %.2f。\n支点合力向上托住 %.2f。"%[b.truck,f.dead_load,b.total]

static func position_text(x:float,n:int)->String:
	if x<0:return "车心还在左岸"
	if x>n:return "车心已到右岸"
	return "车心距左岸 %.2f 格"%x

extends RefCounted
## Dimensions are grid cells, height is in plates. Keys are persisted in saves.
## Keep registration order stable because tools/thumbs.gd packs tiles in that order.
const UNIT := 0.36
static var _parts: Dictionary = {}

# Preserve the original attachment pattern independently of the visible rim.
# In particular the 2x2 drum has a smooth top, with no valid corner anchors.
static func round_socket(diameter:float,offset:Vector2) -> bool:
	return offset.length()<=diameter*.5-.295

static func _register(key: String, title: String, cat: String, w: int, d: int, h: int, role: String, profile: String = "", factor: float = 1.0) -> void:
	_parts[key] = {"name":title, "cat":cat, "w":w, "d":d, "h":h, "role":role, "mass":snappedf(maxf(.014, w*d*h*.009*factor),.001), "profile":profile if profile else role}

static func catalog() -> Dictionary:
	if not _parts.is_empty():
		return _parts
	# Canonical sizes use the shorter side first; the editor rotates them.
	for family in ["brick","plate","tile","slope","wedge","ridge","rail"]:
		var cat := "基础" if family == "brick" else ("薄板" if family in ["plate","tile"] else "造型")
		var title: String = {"brick":"方砖","plate":"薄板","tile":"光面板","slope":"斜坡","wedge":"斜角板","ridge":"屋脊","rail":"格栅板"}[family]
		var role := "brick" if family == "brick" else ("plate" if family in ["plate","tile","rail"] else "slope")
		var h := 1 if role == "plate" else 3
		var sizes := [Vector2i(2,4),Vector2i(2,2),Vector2i(1,2),Vector2i(1,1),Vector2i(1,4),Vector2i(2,3)]
		for w in [1,2,3,4,5,6,8,10,12]:
			for d in [1,2,3,4,5,6,7,8,9,10,12,14,16]:
				if d >= w and not sizes.has(Vector2i(w,d)):
					sizes.append(Vector2i(w,d))
		for size in sizes:
			var w: int = size.x
			var d: int = size.y
			if family in ["wedge","ridge","rail","slope"] and (w > 6 or d > 8):
				continue
			if family in ["wedge","ridge"] and d < 2:
				continue
			var suffix := "%d×%d" % [w,d]
			_register("%s_%dx%d" % [family,w,d], title+" "+suffix, cat,w,d,h,role,family)
	for s in [1,2,3,4,6,8]:
		_register("round_%d"%s,"圆砖 %d"%s,"基础",s,s,3,"brick","round")
		_register("dish_%d"%s,"圆盘 %d"%s,"薄板",s,s,1,"plate","round")
		_register("cone_%d"%s,"锥台 %d"%s,"造型",s,s,3,"slope","cone")
	_register("pin","连接销","机械",2,1,3,"pin")
	for d in [5,3,2,4,6,7,8,9,10,11,12,13,15]:
		_register("beam_1x%d"%d,"%d 孔梁"%d,"机械",1,d,3,"beam")
	for length in [4,2,3,5,6,7,8,9,10,12,14,16]:
		_register("axle_%d"%length,"十字轴 %d"%length,"机械",length,1,3,"axle","",.45)
	for teeth in [8,12,16,20,24,28,32]:
		var size := int(teeth/4.0)
		var key := "gear_%d"%teeth
		_register(key,"%d 齿轮"%teeth,"机械",1,size,3*size,"gear","",.8)
		_parts[key].teeth = teeth
	_register("motor","驱动电机","动力",2,4,5,"motor","",1.8)
	_register("battery","电池组","动力",4,4,5,"battery","",1.8)
	_register("controller","控制器","动力",4,2,5,"controller")
	_register("servo","伺服电机","动力",2,2,5,"servo")
	_register("track","越野履带","轮履",2,14,10,"track","",.75)
	_register("link","履带片","轮履",2,1,1,"link")
	_register("wheel","越野轮","轮履",2,4,11,"wheel","",.8)
	_register("wheel_small","小车轮","轮履",1,2,6,"wheel","",.8)
	_register("wheel_large","工程轮","轮履",3,6,17,"wheel","",.8)
	_register("sensor","双目传感器","设备",2,1,2,"sensor")
	_register("light","探照灯","设备",1,1,2,"light")
	_register("canopy","观景驾驶舱","设备",6,6,7,"window","canopy")
	_register("antenna","天线","设备",1,1,11,"decor","antenna",.4)
	_register("beacon","信号灯","设备",1,1,3,"light","beacon")
	_register("cargo","补给箱","设备",2,3,3,"decor","cargo")
	_register("badge","星标面板","设备",2,2,1,"decor","badge")
	_register("vent","进气格栅","设备",2,1,2,"decor","vent")
	_register("port","散热器","设备",1,3,3,"decor","port")
	_register("scanner","车顶探灯","设备",4,1,2,"light","scanner")
	_register("stripe","导向板","设备",2,3,3,"slope","stripe")
	_register("flag","队旗","建筑",3,1,12,"decor","flag")
	_register("tree","松树","建筑",4,4,20,"decor","tree")
	for w in [2,3,4,5,6]:
		_register("window_%d"%w,"窗户 %d"%w,"建筑",w,1,6,"window")
		_register("door_%d"%w,"大门 %d"%w,"建筑",w,1,12,"decor","door")
		_register("fence_%d"%w,"围栏 %d"%w,"建筑",w,1,4,"decor","fence")
	_register("bubble_cannon","泡泡连发炮","武器",2,3,6,"weapon","bubble_cannon")
	_register("frost_cannon","冰晶减速炮","武器",2,3,6,"weapon","frost_cannon")
	_register("pulse_cannon","星环脉冲炮","武器",2,3,6,"weapon","pulse_cannon")
	_register("shield_emitter","能量护盾","武器",2,2,4,"weapon","shield_emitter")
	for spec in _parts.values():
		spec.make_read_only()
	_parts.make_read_only()
	return _parts

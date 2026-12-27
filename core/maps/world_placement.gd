extends RefCounted
## Terrain paint, scenery, landmarks and deployment share a board. A walkable
## cell is not necessarily a building site (e.g. a ford or a bridge).
const Sim=preload("res://core/simulation/world_sim.gd")
const BRIDGE=6
const FLOWERS=7
const PINE=8
const LAMP=12
const ARCH=13
# Terrain ids 16–18 are saved on the board. The editor already assigned
# those button ids to the height and landmark tools.
const RAISE=15
const LOWER=16
const LEVEL=17
const FIRST_MARK=18
const STAMP=21
const FORD=22
const GRAVEL=23
const ICE=24

static func dry(tile:int)->bool:
	return tile%20 in [1,2,3,4,5,Sim.GRAVEL]

static func has_mark(board:Dictionary,id:int)->bool:
	for mark in board.marks:
		if int(mark)==id:return true
	return false

static func occupied(board:Dictionary,id:int)->bool:
	if has_mark(board,id):return true
	for u in board.units:
		if int(u[2])==id:return true
	return false

static func hint(tool:int)->String:
	match tool:
		PINE:return "松树能种在草坪、雪地和泥地"
		FLOWERS:return "花丛能种在草坪和泥地"
		BRIDGE:return "木桥只能架在水域和浅滩上"
		3:return "道路铺在陆地上，过河请用木桥"
		LAMP,ARCH:return "选空地或道路，避开单位和地标"
		9,10,11,14,STAMP:return "选陆地空位，用草坪移除建筑"
		18,19,20:return "选空旷的陆地，避开其他地标和单位"
		FORD:return "浅滩可以通行，不能种树或盖房"
		GRAVEL:return "碎石铺在陆地上，过河请用木桥"
		ICE:return "在水域或浅滩上画冰面，车辆会慢行"
	return "拖动画地形，双指缩放或平移"

static func painted(tile:int,tool:int)->int:
	var k:=tile%20
	var height:=floori(float(tile)/20)
	match tool:
		0,BRIDGE:return tool
		FORD:return Sim.SHALLOW
		GRAVEL:return height*20+Sim.GRAVEL
		ICE:return Sim.ICE
		RAISE:return mini(height+1,5)*20+(1 if k in [0,BRIDGE,Sim.SHALLOW] else k)
		LOWER:return maxi(height-1,0)*20+k
		LEVEL:return k
		STAMP:return height*20+Sim.BUILDING
	return height*20+tool

static func paint_error(board:Dictionary,id:int,tool:int)->String:
	var tile:=int(board.tiles[id])
	var k:=tile%20
	var pins=board.get("strategy_pins")
	if pins is Array and (tool in [18,19,20] or not dry(painted(tile,tool))):
		for pin in pins:
			if pin==id:return "这里有战略地标，请先移动它或恢复自动放置"
	if tool>=FIRST_MARK and tool<STAMP:
		if not dry(tile):return "地标要放在没有物件的陆地上"
		if occupied(board,id):return "这里有地标或单位，请换一个空位"
		return ""
	if tool==BRIDGE and k not in [0,Sim.SHALLOW,BRIDGE]:return hint(tool)
	if tool==ICE and k not in [0,Sim.SHALLOW,Sim.ICE]:return hint(tool)
	if tool==RAISE and k==Sim.ICE:return "冰面不能抬高，先用水域画笔化冰"
	if tool in [3,GRAVEL] and k in [0,Sim.SHALLOW,Sim.ICE,BRIDGE]:return hint(tool)
	if tool==STAMP or (tool>=FLOWERS and tool<=14):
		if occupied(board,id):return "这里有地标或单位，请换一个空位"
		if k==Sim.BUILDING and tool==STAMP:return ""
		if k in [0,Sim.SHALLOW,Sim.ICE,BRIDGE]:
			var where:String={0:"深水",Sim.SHALLOW:"浅滩",Sim.ICE:"冰面",BRIDGE:"木桥"}[k]
			if tool==PINE:return "这里是"+where+"，请把松树种在岸上"
			if tool==FLOWERS:return "这里是"+where+"，请把花种在岸上"
			return "这里是"+where+"，请选择陆地上的空位"
		if k==tool:return ""
		if not dry(tile):return "这里已有物件，请先用草坪清理"
		if tool==PINE and k not in [1,4,5]:return hint(tool)
		if tool==FLOWERS and k not in [1,5]:return hint(tool)
		if k==3 and tool not in [LAMP,ARCH]:return "道路要留给车走，请选旁边的空地"
		return ""
	var next:=painted(tile,tool)
	if next==tile:return ""
	if not dry(next):
		if has_mark(board,id):return "请先把地标移到其他陆地"
		for u in board.units:
			if int(u[2])!=id:continue
			if int(u[1])==2:return "泡泡塔要建在陆地上，请先移走"
			if not Sim.passable(next):return "这里有单位，不能改成深水"
	return ""

static func deployment_error(board:Dictionary,id:int,team:int,kind:int)->String:
	if kind==-1:return ""
	var tile:=int(board.tiles[id])
	if not dry(tile):
		if kind==2:return "泡泡塔只能建在陆地空位上"
		if tile%20 not in [BRIDGE,Sim.SHALLOW,Sim.ICE]:return "请选择空地、木桥、浅滩或冰面"
	if has_mark(board,id):return "这里有地标，请换一个空位"
	for u in board.units:
		if int(u[2])!=id:continue
		# Hidden family teams and inactive units still own their cells.
		if int(u[0])!=team or (int(board.mode)==2 and int(u[1])!=2):
			return "这个位置不能布阵，请换一个空位"
	return ""

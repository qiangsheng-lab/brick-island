extends RefCounted
## Produce a private arena. Never stamp a deposit, an HQ or a route on the
## editor's island. Optional pins are cells, -1 means automatic placement.
const World=preload("res://core/simulation/world_sim.gd")
const Placement=preload("res://core/maps/world_placement.gd")
const Armor=preload("res://core/maps/armor_fields.gd")
const Roads=preload("res://core/strategy/routes.gd")
const PINS=["蓝队资源","红队资源","北补给站","南补给站","蓝队出生区","红队出生区"]

static func pins(data:Dictionary)->Array:
	var stored=data.get("strategy_pins",[])
	var copy:=[-1,-1,-1,-1,-1,-1]
	if not stored is Array:return copy
	for j in mini(copy.size(),stored.size()):
		var v=stored[j]
		if (v is int or v is float) and is_finite(v) and v>=0 and v<data.tiles.size() and int(v)==v:copy[j]=int(v)
	return copy

static func pin_error(board:Dictionary,slot:int,cell:int)->String:
	if cell<0 or cell>=board.tiles.size() or not Placement.dry(board.tiles[cell]):
		return "请选择没有建筑的干燥陆地"
	if Placement.has_mark(board,cell) and not (slot>=4 and cell==board.marks[slot-4]):
		return "这里已有任务地标"
	var previous:=pins(board)
	if slot>=4:
		var other_side:=1-(slot-4)
		var other:int=previous[4+other_side]
		if other<0:other=board.marks[other_side]
		if _overlap(cell,other,board.n):return "请把两个出生区分开，给指挥部留出空间"
	for i in previous.size():
		if i!=slot and previous[i]==cell:return "这里已有"+PINS[i]
	return ""

static func _overlap(a:int,b:int,n:int)->bool:
	return absi(a%n-b%n)<3 and absi(a/n-b/n)<3

static func make(source:Dictionary)->Dictionary:
	var b:=source.duplicate(true)
	var n:=int(b.n)
	b.units=[]
	b.marks=b.marks.map(func(cell):return int(cell))
	var marked:=pins(b)
	var armor:bool=b.get("armor",false)
	if armor:
		_relieve(b)
		b.mode=World.Modes.Id.CAPTURE
		b.flags=Armor.lanes(n).map(func(z):return int(z)*n+n/2)
	else:b.flags=[int(b.marks[2])] if b.mode==World.Modes.Id.CAPTURE else []
	var grid:=Roads.new()
	grid.init(b)
	var used:=[]
	for side in 2:
		if marked[4+side]>=0:b.marks[side]=marked[4+side]
	if _overlap(b.marks[0],b.marks[1],n):return {"error":"两个出生区重叠，请给双方指挥部留出空间"}
	for i in 3:
		var m:=int(b.marks[i])
		if not grid.legal(m) or m in used:return {"error":"检查双方出生区和中央目标，须分开并能通行"}
		if grid.path(b.marks[0],m).is_empty():return {"error":"蓝营、红营和中央目标之间没有通路，请修桥或平整陡坡"}
		used.append(m)
	for f in b.flags:
		if f not in used:used.append(f)
	b.mines=[]
	b.posts=[]
	# Explicit pins take precedence over every generated site.
	for slot in 4:
		var fixed:int=marked[slot]
		if fixed<0:continue
		if fixed in used or not Placement.dry(b.tiles[fixed]) or grid.path(b.marks[0],fixed).is_empty():
			return {"error":PINS[slot]+"位置被占用、被水淹没或没有通路，请在地图编辑中调整"}
		used.append(fixed)
	for slot in 4:
		var cell:int=marked[slot]
		var side:=slot%2
		var camp:int=b.marks[side]
		if cell<0:
			var shift:=maxi(4,n/10) if slot<2 else n/4
			var anchor:=grid.xy(camp if slot<2 else b.marks[2])
			anchor.y=clampi(anchor.y+(-shift if side==0 else shift),1,n-2)
			if slot>=2:anchor.x=clampi(anchor.x+(-1 if side==0 else 1)*n/8,1,n-2)
			for candidate in grid.around(grid.index(anchor),n/3):
				if not Placement.dry(b.tiles[candidate]):continue
				var close:=false
				for other in used:
					if grid.xy(candidate).distance_squared_to(grid.xy(other))<10:
						close=true
						break
				if close:continue
				if not grid.path(camp,candidate).is_empty():
					cell=candidate
					break
		if cell<0:return {"error":"缺少"+PINS[slot]+"的可达空地，请在地图编辑中指定"}
		used.append(cell)
		if slot<2:b.mines.append(cell)
		else:b.posts.append(cell)
	# Reserve a 3×3 headquarters. Couriers, returning squads, newly built
	# vehicles and cloud waves all use the same accessible outside edge.
	grid.reserve_bases()
	b.gates=[]
	for cell in b.mines+b.posts+b.flags:
		if grid.path(cell,b.marks[2]).is_empty():return {"error":"指挥部挡住了地标或通路，请移动出生区"}
	for side in 2:
		var home:int=b.marks[side]
		var best:=-1
		var steps:=2147483647
		for cell in grid.around(home,2):
			if cell in used or not grid.legal(cell):continue
			var route:=grid.path(cell,b.marks[2])
			if route.is_empty():continue
			var weight:=route.size()+int(not Placement.dry(b.tiles[cell]))*n
			if weight<steps:
				steps=weight
				best=cell
		if best<0:return {"error":"请在指挥部外留出到中央目标的通道"}
		b.gates.append(best)
		used.append(best)
	b.spawns=[[],[]]
	for side in 2:
		var at:=grid.xy(b.marks[side])
		var delta:=grid.xy(b.marks[2])-at
		var dir:=Vector2i(signi(delta.x),0) if absi(delta.x)>=absi(delta.y) else Vector2i(0,signi(delta.y))
		var across:=Vector2i(absi(dir.y),absi(dir.x))
		for offset in [dir-across*3,dir+across*3,dir*4-across*2,dir*4+across*2]:
			var center:=grid.index((at+offset).clampi(0,n-1))
			for candidate in grid.around(center,6):
				if candidate in used or not Placement.dry(b.tiles[candidate]):continue
				var d:=grid.xy(candidate).distance_to(at)
				if d<3 or d>6:continue
				if b.spawns[side].any(func(id):return grid.xy(id).distance_to(grid.xy(candidate))<2.0):continue
				if grid.path(b.gates[side],candidate).is_empty():continue
				b.spawns[side].append(candidate)
				used.append(candidate)
				break
		if b.spawns[side].size()<4:return {"error":("蓝" if side==0 else "红")+"队出生区过窄，请在营地周围留出平地"}
	return {"map":b,"error":""}

# The original six files remain intact for classic play. In strategy games
# connect them behind each front, through the centre and at the outer flanks.
static func _relieve(board:Dictionary):
	var n:=int(board.n)
	var lanes:=Armor.lanes(n)
	var home:=5 if n==32 else Armor.launch(n,false)
	for z in range(lanes.front()-2,lanes.back()+3):
		for x in n:
			var back:=mini(x,n-1-x)
			var lateral:=absi(back-home)<=1 or absi(x-n/2)<=2
			var cross:=false
			for line in lanes:
				if absi(z-line)<=1:cross=true
			if not lateral and not cross:continue
			var index:int=z*n+x
			var land:=int(board.tiles[index])%20
			if land==0:land=World.ICE if board.armor_index==2 else World.SHALLOW
			if not World.passable(land):land=1
			board.tiles[index]=land

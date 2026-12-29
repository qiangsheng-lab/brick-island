extends RefCounted
## A small, immutable description of the three fronts. The old editor keeps
## ownership of its terrain, buildings, deployments and task.
const World=preload("res://core/simulation/world_sim.gd")
const Campaign=preload("res://core/simulation/campaign_rules.gd")
const Armor=preload("res://core/maps/armor_fields.gd")
const Grid=preload("res://core/strategy/routes.gd")
const Modes=World.Modes
const LANE=["北路","中路","南路"]
const TERRAIN=["草原","山地","水岸","林地","沙地","冰原"]
const GOALS=["接力运送","争夺战旗","拦截云团","运料修桥","自由练习"]
const CHALLENGES=[
	"同一回合拿下中路和一条边路",
	"让运输车接应一批粮食回营",
	"用地形计守住有两朵云的路",
	"连续两回合拿下中路",
	"从两条不同的路运水回营",
	"第 4 回合起用计守住双云的路"]
const QUESTIONS=[
	"如果都挤在中路，谁去接应绕行的伙伴？",
	"刚拿到粮就把车调走，会发生什么？",
	"利用岸边的浮桥，能给同伴争取多少支援？",
	"要连守两轮，哪一辆车该先掩护？",
	"只守一条水路，队友还能从哪里送水？",
	"怎样给后半程留出足够的计策点？"]
enum Land { PLAIN, HILL, WATER, WOOD, SAND, ICE }

static func names(tab:String)->Array:
	match tab:
		"campaign":return Campaign.Fields.NAMES
		"armor":return Armor.NAMES
	return Modes.TITLES

static func mode(tab:String,index:int)->int:
	if tab=="campaign":return Campaign.Fields.MODES[index]
	if tab=="armor":return Modes.Id.CAPTURE
	return index

static func goods(field:Dictionary)->String:
	if field.tab=="campaign":return "粮" if field.index==1 else "水"
	return "建材" if field.mode==Modes.Id.TRANSPORT else "水晶"

static func goal(f:Dictionary)->String:
	if f.tab=="armor":return "每轮拿下两座信标得 1 分，最后比总分。"
	match f.mode:
		Modes.Id.CRYSTAL:return "先装%s，再赢同一路送回。比送达数。"%goods(f)
		Modes.Id.DEFENSE:return "守住营地，漏过 5 朵云就要重试。平手能守住。"
		Modes.Id.TRANSPORT:return "装货后再赢同一路修一段桥。修好 3 段。"
		Modes.Id.FREE:return "练习换阵和用计，随时可以退出。不限胜负。"
	return "每路 1 分，金旗 2 分。最后比总分。"

static func detail(f:Dictionary)->String:
	if f.tab=="armor":return "只拿一座不能得分。两路小胜，也能赢过一路大胜。"
	match f.mode:
		Modes.Id.CRYSTAL,Modes.Id.TRANSPORT:
			return "第一次赢，装上%s。再赢一次同样的路，就能送达。平手会把货留在原地，输掉会丢掉这批货。"%goods(f)
		Modes.Id.DEFENSE:return "每轮三路都有云，标双云的路有两朵。蓝队力量不低于红队就能全部拦住。"
		Modes.Id.FREE:return "练习中每回合都有 5 点计策，可以试试不同的军师。练习不会发星星。"
	return "金旗会换路。双方力量相同时，这一路都不得分。看下一轮的金旗在哪，再决定谁休整。"

static func lesson(f:Dictionary)->String:
	if f.tab=="campaign":return CHALLENGES[f.index]
	if f.tab=="armor":return "同一轮拿下南北两座信标"
	if f.mode==Modes.Id.DEFENSE:return "用地形计守住有两朵云的路"
	if f.mode in [Modes.Id.CRYSTAL,Modes.Id.TRANSPORT]:return "从两条不同的路送回物资"
	return "同一回合拿下中路和一条边路"

static func turns(f:Dictionary)->int:
	return 5 if f.n==32 else 6

static func weather(f:Dictionary,round_no:int)->int:
	if f.tab=="campaign":
		match int(f.index):
			1:return 3 if round_no in [2,3] else 0
			3,4:return 3 if round_no>=4 else 0
			5:return 5 if round_no<4 else 0
	return int(f.weather)

static func feature(f:Dictionary,round_no:int)->int:
	if f.tab=="armor" or f.mode not in [Modes.Id.CAPTURE,Modes.Id.DEFENSE,Modes.Id.FREE]:return -1
	return (1+(round_no-1)*(1+int(f.index)%2))%3

static func _land(b:Dictionary,at:int,grid:Grid)->int:
	# Classify the ground at the rendezvous and the surrounding landscape.
	# A ford or bridge on dry approaches still belongs to the water route.
	var tile:=int(b.tiles[at])
	if tile%20 in [4,World.ICE]:return Land.ICE
	if tile%20 in [6,World.SHALLOW]:return Land.WATER
	if tile>=20:return Land.HILL
	if tile%20 in [2,5,World.GRAVEL]:return Land.SAND
	var votes:=[0,0,0,0,0,0]
	var radius:=clampi(int(b.n)/10,3,8)
	for i in grid.around(at,radius):
		var value:=int(b.tiles[i])
		match value%20:
			0,6,World.SHALLOW:votes[Land.WATER]+=2
			4,World.ICE:votes[Land.ICE]+=2
			8:votes[Land.WOOD]+=5
			2,5,World.GRAVEL:votes[Land.SAND]+=2
			_:
				if value>=20:votes[Land.HILL]+=2
	var best:int=votes.max()
	return Land.PLAIN if best<radius*3 else votes.find(best)

static func _connected(grid:Grid,mid:int)->PackedByteArray:
	# Flood once. A 128 × 128 editor map can contain thousands of
	# unreachable but otherwise passable cells on a neighbouring island.
	var seen:=PackedByteArray()
	seen.resize(grid.n*grid.n)
	if not grid.legal(mid):return seen
	var stack:Array[int]=[mid]
	seen[mid]=1
	while not stack.is_empty():
		for cell in grid.narrow.get_point_connections(stack.pop_back()):
			if seen[cell]:continue
			seen[cell]=1
			stack.append(cell)
	return seen

static func read(tab:String,index:int,board:Dictionary)->Dictionary:
	var n:=int(board.n)
	var grid:=Grid.new()
	grid.init(board,false)
	var mid:=int(board.marks[2])
	var reached:=_connected(grid,mid)
	for side in 2:
		var base:=int(board.marks[side])
		if not grid.legal(base) or not reached[base]:
			return {"error":"营地到中央目标没有通路。请在地图编辑里修桥或平整陡坡。"}
	var center:=grid.xy(mid)
	var cells:=[]
	var terrain:=[]
	for lane in 3:
		var aim:=center
		aim.y=clampi(center.y,n/5,n-1-n/5)+(lane-1)*(n/5)
		if tab=="campaign" and n==World.EXPEDITION_FIELD:aim.y=center.y+(lane-1)*Campaign.Fields.Expedition.WING
		if tab=="armor":aim.y=Armor.lanes(n)[lane]
		var chosen:=-1
		for cell in grid.around(grid.index(aim),n/6):
			if not reached[cell] or cell in cells:continue
			var y:=grid.xy(cell).y
			if lane==0 and y>=clampi(center.y,n/5,n-1-n/5):continue
			if lane==2 and y<=grid.xy(cells[1]).y:continue
			if lane==1 and y<=grid.xy(cells[0]).y:continue
			chosen=cell
			break
		if chosen<0:return {"error":LANE[lane]+"没有可达的落脚点。请把北、中、南三路接通。"}
		cells.append(chosen)
		terrain.append(_land(board,chosen,grid))
	return {"tab":tab,"index":index,"name":names(tab)[index],"mode":mode(tab,index),
		"n":n,"weather":int(board.weather),"land":terrain,"cells":cells,
		"map":str(board.name).strip_edges().left(32)}

static func source(tab:String,index:int,n:int,world:Dictionary)->Dictionary:
	if tab=="campaign":return Campaign.Fields.create(index,n)
	if tab=="armor":return Armor.create(index,n)
	return world if world.has("tiles") else World.create_map(World.DEFAULT_FIELD)

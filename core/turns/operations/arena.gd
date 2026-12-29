extends RefCounted
## One logical cell per tile on the actual map. Costs have integer tenths
## of a road step. Picking, paths, travel time and sight use this same grid.
const Squad=preload("res://core/turns/squad.gd")
const Field=Squad.Field
const World=Field.World
const M=Field.Modes.Id
const Grid=Field.Grid
const TITLE=["草坪","沙地","道路","雪地","泥地","桥面","花丛","松林","山石","城墙","房屋","路灯","拱门","沙漠塔","建筑","浅滩","碎石","冰面"]
const SPEED=[5,8,5,6,6]
const REACH=[3,3,6,2,3]
const SIGHT=[6,10,6,5,6]
const HITS=[3,3,5,1,2]
const ROLES=["近身挡住冲击，能替身边伙伴抵挡。","跑得最远，视野最广。林木和山脊仍会遮挡。","射程最远，登高还能打得更远。","一次可装两份。装好后自动规划回营路。","每轮给身边受损最多的伙伴修复 3 点。"]
const KITS=["轻装","越野轮","稳固货架","加厚挡板","望远镜","工具箱","蓄能盒"]
const MODULES=["从观察地形开始","飞轮车多走两格路","装货的运输车不减速","蓝队掩护多抵挡 1 点","泡泡炮射程多一格","休整多恢复 2 点","开局多 2 点计策"]
var grid:=Grid.new()
var board:Dictionary
var n:int
var scale:int
var expedition:=false
var tab:String
var index:int
var mode:int
var name:String
var posts:=[]
var starts:=[]
var vicinity:=[]
var connected:=PackedByteArray()
var bays:=[{},{}]
var ceiling:=9
var err:=""
var _weather:=-1
var _cover:={}

func _init(section:String,stage:int,source:Dictionary):
	tab=section
	index=stage
	name=Field.names(tab)[index]
	mode=Field.mode(tab,index)
	# Do not let any combat order, even a reloaded one, edit a project.
	if source.is_empty():
		err="地图数据不完整。请打开地图工坊，检查地形和三处地标。"
		return
	board=source.duplicate(true)
	board.mode=mode
	n=int(board.n)
	# Keep unit range, road budget and sight at the 64-cell scale on new
	# expeditions. Older 128-cell workshop replays still use their own scale.
	expedition=tab!="battle" and n==World.EXPEDITION_FIELD
	var spread:=n/World.QUICK_FIELD
	scale=World.DEFAULT_FIELD/World.QUICK_FIELD if expedition else spread
	for i in 3:board.marks[i]=int(board.marks[i])
	grid.init(board,false)
	grid.index_sight()
	var mid:=int(board.marks[2])
	connected=Field._connected(grid,mid)
	for cell in board.marks:
		if not reachable(cell) or board.marks.count(cell)>1:
			err="两个营地和中央目标要分开，还要有路相通。请修桥或平整陡坡。"
			return
	posts=[mid]
	var c:=grid.xy(mid)
	for direction in [-1,1]:
		var y:=clampi(c.y+direction*(n/4 if tab!="campaign" or expedition else n/6),2,n-3)
		if tab=="armor":y=Field.Armor.lanes(n)[0 if direction<0 else 2]
		var x:=c.x
		if tab=="campaign" and index in [1,4]:x=clampi(x+direction*2*spread,2,n-3)
		var chosen:=_space(grid.index(Vector2i(x,y)),board.marks+posts,4*scale)
		if chosen<0:
			err="中央目标周围没有足够的落脚点。把附近的陆地接起来。"
			return
		posts.append(chosen)
	for i in 3:vicinity.append(radius(posts[i]))
	# Stagger the two deployments on opposite sides of the actual marks.
	for side in 2:
		var base:int=board.marks[side]
		if transport():
			# The same cells drive the overlay, routing and unloading.
			for cell in grid.around(base,ceili(radius(base))):
				if reachable(cell) and distance(cell,base)<=radius(base) and direct(cell,base):
					bays[side][cell]=true
		var from:=grid.xy(base)
		var target:=grid.xy(mid)-from
		var toward:=Vector2i(signi(target.x),0) if absi(target.x)>=absi(target.y) else Vector2i(0,signi(target.y))
		var lateral:=Vector2i(absi(toward.y),absi(toward.x))
		var positions:=[]
		for loc in [Vector2i(4,0),Vector2i(3,-5),Vector2i(1,-3),Vector2i(3,4),Vector2i(0,3)]:
			var at:Vector2i=from+toward*loc.x*spread+lateral*loc.y*spread
			at=at.clamp(Vector2i.ZERO,Vector2i.ONE*(n-1))
			var cell:=_space(grid.index(at),starts+positions+board.marks,2*scale)
			if cell<0:
				err="请在两座营地旁给车队多留一些空地。"
				return
			positions.append(cell)
		starts.append_array(positions)
	ceiling=9 if n==32 else 11
	if expedition:ceiling=20 if transport() else 16
	if tab=="battle":
		# Unusually winding creations deserve time to get home too.
		var length:=maxi(route(board.marks[0],mid).size(),route(board.marks[1],mid).size())
		ceiling=clampi(ceili(length*2.7/(5*scale))+2,ceiling,20)
	configure(weather(1))

func reachable(at:int)->bool:
	return at>=0 and at<n*n and connected[at]!=0

func _space(origin:int,used:Array,gap:int)->int:
	var fallback:=-1
	var best:=0.
	var limit:=mini(n,7*scale)
	for cell in grid.around(origin,limit):
		if not reachable(cell) or cell in used:continue
		var nearest:=INF
		for point in used:nearest=minf(nearest,distance(cell,point))
		if nearest>=gap:return cell
		if nearest>best:
			best=nearest
			fallback=cell
	if fallback<0:
		for cell in grid.around(origin,n):
			if reachable(cell) and cell not in used:return cell
	return fallback

func distance(a:int,b:int)->float:
	return grid.xy(a).distance_to(grid.xy(b))

func anchor(post:int,team:int)->int:
	# Armour courses mirror around the seam between the middle two tiles.
	# Both are part of the beacon. Each team approaches its nearer half.
	return posts[post]-int(tab=="armor" and team==0)

func on_center(at:int,post:int)->bool:
	return at==anchor(post,0) or at==anchor(post,1)

func radius(at:int)->float:
	return 2.05*scale if at in board.marks.slice(0,2) else 1.6*scale

func pos(at:int)->Vector3:
	return Vector3(at%n,World.y(board.tiles[at]),at/n)

func title(at:int)->String:
	var k:=int(board.tiles[at])%20
	return TITLE[k-1] if k>0 and k<=TITLE.size() else "深水"

func coord(at:int)->String:
	return "%d,%d"%[at%n+1,at/n+1]

func weather(turn:int)->int:
	if tab=="campaign":
		match index:
			1:return 3 if turn in [3,4,5] else 0
			3,4:return 3 if turn>=5 else 0
			5:return 5 if turn<=4 else 0
	return int(board.weather)

func cost(cell:int,climate:int)->int:
	match int(board.tiles[cell])%20:
		3,6:return 10
		5:return 26 if climate==3 else 19
		World.SHALLOW:return 29 if climate==3 else 21
		World.ICE:return 18
		World.GRAVEL:return 16
		2,4:return 14
	return 12

func expense(a:int,b:int,climate:int)->int:
	return cost(b,climate)+(6 if pos(b).y>pos(a).y+.4 else 0)

func configure(climate:int):
	if climate==_weather:return
	_weather=climate
	grid.set_narrow_costs(func(cell:int):return cost(cell,climate)*.1)

func route(a:int,b:int,via:=-1)->Array:
	if via<0 or via==a or via==b:return grid.path(a,b)
	var one:=grid.path(a,via)
	var two:=grid.path(via,b)
	if one.is_empty() or two.is_empty():return []
	return one+two.slice(1)

func cover(cell:int)->bool:
	if _cover.has(cell):return _cover[cell]
	for p in grid.around(cell,1):
		if int(board.tiles[p])%20 in [8,9,10,11,14,World.BUILDING]:
			_cover[cell]=true
			return true
	_cover[cell]=false
	return false

func direct(a:int,b:int)->bool:
	return grid.clear_shot(pos(a)+Vector3.UP*.82,pos(b)+Vector3.UP*.82)

func sight(id:int,cell:int,climate:int)->float:
	var factor:=.55 if climate==5 else (.74 if climate==2 else (.84 if climate in [3,4] else 1.))
	return (SIGHT[id%5]*factor+clampi(int(board.tiles[cell])/20,0,3))*scale

func reach(id:int,cell:int,kit:int)->float:
	var extra:=int(id==2 and kit==4)+int(int(board.tiles[cell])>=40)
	return (REACH[id%5]+extra)*scale+.2

func transport()->bool:
	return mode in [M.CRYSTAL,M.TRANSPORT]

func goods()->String:
	return Field.goods({"mode":mode,"index":index,"tab":tab})

func labels()->Array:
	if tab=="armor":return ["中央信标","北信标","南信标"]
	if transport():
		var base:="粮仓" if tab=="campaign" and index==1 else ("泉眼" if tab=="campaign" else ("料场" if mode==M.TRANSPORT else "矿场"))
		return ["主"+base,"北"+base,"南"+base]
	if mode==M.DEFENSE:return ["前哨","北渡口","南渡口"]
	return ["主旗","瞭望台","修理站"]

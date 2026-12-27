extends RefCounted
## A map lens over the same graphs and traction model as strategy play.
## Paths only depend on terrain and buildings. Occupants are not reservations.
const S=preload("res://core/strategy/strategy_sim.gd")
const World=preload("res://core/simulation/world_sim.gd")
const Fields=preload("res://core/maps/armor_fields.gd")
const Armor=preload("res://core/simulation/armor_sim.gd")
const EXTRA=["自建建筑","浅滩","碎石","冰面"]
const M=World.Modes
var targets:=[]
var start:=-1
var end:=-1
var routes:=[]
var rts:=false
var armor:=false

func setup(s):
	targets=[]
	routes=[]
	rts=s.snap.has("strategy_version")
	armor=s.board.get("armor",false)
	if armor:
		for i in 3:
			var spot:int=Fields.lanes(s.n)[i]*s.n+int(s.n)/2
			targets.append([["A 北线","B 中线","C 南线"][i],spot])
	elif s.mode==M.Id.DEFENSE:
		targets.append(["入口",s.board.gates[1] if rts else s.board.marks[1]])
	else:targets.append(["中央",s.board.marks[2]])
	if rts:
		if not armor:
			for i in 2:targets.append([["北站","南站"][i],s.board.posts[i]])
		start=_origin(s)
	else:start=-1
	trace(s,targets[1 if armor else 0][1])

static func _origin(s)->int:
	# The HQ and its yard are reserved. Prefer one common nearby starting
	# square that fits both chassis, reachable from the team's gate.
	var gate:int=s.board.gates[0]
	for cell in s.grid.around(gate,4):
		if s.grid.legal(cell,true) and not s.grid.path(gate,cell).is_empty():return cell
	return gate

static func _model(s,design:String)->Dictionary:
	return {"move_factor":1.0,"slow":0.0,"grip":maxf(.25,float(s.snap.rosters[0][design].stats.grip))}

static func estimate(s,road:Array,design:String)->int:
	if road.is_empty():return -1
	var ticks:=0
	var u:=_model(s,design)
	for i in range(1,road.size()):
		var step:Vector3=s.pos(road[i])-s.pos(road[i-1])
		var scale:=S.Traffic.speed_scale(u,s.board.tiles[road[i]],step.y>.001,s.weather)
		# Traffic finishes at most one cell per simulation tick.
		ticks+=ceili(step.length()/(S.R.SPEED[design]*World.STEP*scale)-.000001)
	return ticks

func trace(s,to:int):
	if to<0 or to>=s.n*s.n:return
	end=to
	routes=[]
	if not rts:
		_classic(s)
		return
	for design in ["light","heavy"]:
		var wide:bool=design=="heavy"
		var path:Array=s.grid.path(start,end,wide)
		var ticks:=estimate(s,path,design)
		var hint:="这两格之间没有通路"
		if not s.grid.legal(start,wide):hint="起点空间不足"
		elif not s.grid.legal(end,wide):hint="终点放不下" if s.grid.legal(end) else "终点不能通行"
		elif ticks>=0:hint="%d 格路程    约 %.1f 秒"%[path.size()-1,ticks*.1]
		routes.append({"path":path,"time":ticks,"text":("轻车    " if not wide else "重车    ")+hint})

func _classic(s):
	if armor:
		var lane:int=0
		for i in 3:
			if targets[i][1]==end:lane=i
		for i in 2:
			var z:int=Fields.tracks(s.n)[2*lane+i]
			var path:=[]
			for x in range(Fields.launch(s.n,false),int(s.n)/2-1):path.append(z*s.n+x)
			routes.append({"path":path,"text":["上排车道","下排车道"][i]+"    第 %d 行"%(z+1)})
		return
	for u in s.units:
		if not u.active or u.path.size()<2:continue
		if (u.kind!=4 if s.mode==M.Id.DEFENSE else u.team!=0):continue
		var path:Array=u.path.slice(u.index)
		if path.size()<2 or routes.any(func(row):return row.path==path):continue
		var label:String="云团" if u.kind==4 else World.UNITS[u.kind]
		routes.append({"path":path,"text":"%s %d    剩余 %d 步"%[label,u.id+1,path.size()-1]})
		if routes.size()==2:return

func reasoning(s)->String:
	if not rts:
		if armor:return "车队沿固定车道行驶。看看同一条线的上下两排，哪边经过的慢地面更多？"
		if routes.is_empty():return "目前没有移动路线。等伙伴或云团出发后再来，看看哪一段容易慢下来。"
		return "线条跟着当前路线走，最多显示两条。左边地图上，哪一段会让队伍慢下来？"
	if routes[0].time<0:return "所选位置不通。试着点一格平地，看看附近的水域、陡坡或建筑挡住了哪条路。"
	if routes[1].time<0:return "轻车能到，重车需要沿途留出 3 × 3 格空间。试着把终点移到开阔处。"
	var delay:float=(routes[1].time-routes[0].time)*.1
	if delay>0:return "要同时到，重车约需早出发 %.1f 秒。想一想，是车速还是绕路拉开了差距？"%delay
	if delay<0:return "这条路上重车估计快 %.1f 秒。比较两种车走的路和地面。"%(-delay)
	return "预计同时到达。换一个目标，看看桥面宽度会不会改变结果。"

static func surface(tile:int)->String:
	var k:=tile%20
	if k<World.BRUSHES.size():return World.BRUSHES[k]
	return EXTRA[k-15] if k<19 else "其他"

func inspect(s,cell:int)->String:
	if cell<0 or cell>=s.n*s.n:return ""
	var tile:=int(s.board.tiles[cell])
	var name:="%s    第 %d 行  %d 列    高度 %d 层"%[surface(tile),cell/s.n+1,cell%s.n+1,tile/20]
	if rts:
		if not s.grid.legal(cell):
			if s.grid.sites.has(cell):return name+"\n营地或建筑正在占用这一格，车辆需要绕开。"
			return name+"\n这里不能通行。点点旁边的格子，找出一条能走的路。"
		var scale:=S.Traffic.speed_scale(_model(s,"light"),tile,false,s.weather)
		var width:="容得下重车" if s.grid.legal(cell,true) else "重车空间不足"
		return name+"\n"+width+"。按当前天气，轻车平走约为原速的 %d%%。"%roundi(100*scale)
	if armor:
		if cell/s.n not in Fields.tracks(s.n):return name+"\n这里在固定车道外。点一下车道，看看路面对车速的影响。"
		var speed:=roundi(100*Armor.terrain_scale(tile))
		return name+"\n这一段车道的地面让车辆按原速的 %d%% 行驶。"%speed
	if s.nav.is_point_solid(s.xy(cell)):return name+"\n这里有障碍，试着沿可走的地面找到另一边。"
	if s.mode==M.Id.DEFENSE:return name+"\n云团飘过能走的路。找找塔能同时照顾几条路的地方。"
	if tile%20 in [2,4,5,16,17,18]:return name+"\n这种地面会让车辆慢下来，比较一下附近的路。"
	if s.weather==3 and tile%20 in [3,6]:return name+"\n铺好的路和桥不会额外受到下雨减速的影响。"
	return name+"\n地势升高时，上坡会更费力。点点旁边一格，比一比高度。"

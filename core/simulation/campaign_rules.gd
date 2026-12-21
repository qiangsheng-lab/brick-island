extends RefCounted

const Modes = preload("res://core/simulation/game_modes.gd")
const Fields=preload("res://core/maps/world_battlefields.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Placement=preload("res://core/maps/world_placement.gd")
const B=preload("res://core/building/model_presets.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const COST=[3,1,2,2]
const ROUTES=["自动","上路","下路"]
# The history belongs to the briefing, not the score. The miniature routes,
# weather, reinforcements and assignments are invented for the board game.
const MISSIONS=[
	{"year":"公元前204年","task":"峡谷夺旗","goal":42,"budget":8,"fast":19,"wave":0,
	"story":"韩信在井陉口附近背水列阵，另派一支队伍绕到赵军营地换旗。山间的路很窄，走哪条路、何时到达都很重要。",
	"tip":"中路短，山路要爬坡。让几个队员一起站到黄旗下，分数会涨得更快。",
	"change":"第 12 秒，红队会有一名增援。","events":[[12,"red"]]},
	{"year":"公元200年","task":"粮草竞运","goal":7,"budget":9,"fast":29,"wave":0,
	"story":"曹操和袁绍在官渡相持。袁军存粮的乌巢遭到袭击，前方补给受到影响。把粮食运到需要的地方，和准备粮食一样重要。",
	"tip":"粮草要运回蓝营才计分。下雨后浅滩更慢，比较走浅滩与绕过木桥的往返时间。",
	"change":"第 6 秒下雨，第 20 秒放晴。","events":[[6,"rain"],[20,"sun"]]},
	{"year":"公元208年","task":"江上守寨","goal":4,"budget":6,"fast":0,"wave":8,
	"story":"赤壁之战发生在长江沿岸。孙刘联军利用风势和水面上的船阵，以火攻击退曹军。江面上的风和船只的排列都影响了战局。",
	"tip":"在蓝营前方的岸边设塔，让相邻的塔都能照顾到桥头。云团靠近时试试全塔连发。",
	"change":"三条浮桥都可能有云团经过，每隔 8 秒来一波。","events":[]},
	{"year":"公元219年","task":"高地争先","goal":60,"budget":10,"fast":17,"wave":0,
	"story":"刘备和曹操的军队在汉中争夺要地。定军山一带山路起伏，黄忠从高处出击。山坡会改变行进速度，也会改变视野。",
	"tip":"上坡会慢下来。让蓝队在接近山顶时鸣鼓加速，试试能否比红队更早站稳。",
	"change":"第 5 秒红队增援，第 9 秒下雨。","events":[[5,"red"],[9,"rain"]]},
	{"year":"公元228年","task":"山下取水","goal":9,"budget":10,"fast":32,"wave":0,
	"story":"街亭之战中，马谡把队伍驻在山上，魏军切断了通往水源的道路。站得高可以看得远，但离开水源太远也会遇到困难。",
	"tip":"从泉眼把水运回蓝营。机器人和小队员也能取水，多派几支小队，观察哪条路先送到。",
	"change":"第 8 秒红队增援，第 15 秒下雨。","events":[[8,"red"],[15,"rain"]]},
	{"year":"公元383年","task":"雾中守渡","goal":6,"budget":8,"fast":0,"wave":6,
	"story":"淝水两岸，东晋与前秦的军队隔水相对。前秦军向后移动时阵形发生混乱，东晋军趁机渡河。河道和行动时机都很关键。",
	"tip":"留意桥面和浅滩的速度差。最后两波云团最多，把冰晶减速留到它们聚在一起时使用。",
	"change":"每隔 6 秒来一波，第 15 秒雾散。","events":[[15,"sun"]]}
]

static func objective(i:int)->String:
	var n:int=MISSIONS[i].goal
	match Fields.MODES[i]:
		1:return "抢占黄旗，每人每秒得 1 分。蓝队先得 %d 分。"%n
		2:return "守住 %d 波云团。漏过 5 只或超时就要重试。"%n
	return "从中央取货，蓝队要先把 %d %s送回营地。"%[n,"袋粮草" if i==1 else "壶水"]

static func bonus(i:int)->String:
	return "没有漏过云团" if Fields.MODES[i]==2 else "%d 秒内完成"%MISSIONS[i].fast

static func create(i:int)->Dictionary:
	var board:=Fields.create(i)
	if board.mode==Modes.Id.DEFENSE:
		board.units=[[0,2,14*32+6],[0,2,18*32+6],[0,2,16*32+8]]
		if i==5:board.units.append([0,2,16*32+14])
		return board
	board.units=[[0,0,16*32+7],[0,1,13*32+7],[0,1,19*32+7],[0,3,16*32+5]]
	if i>=3:board.units.append([0,3,14*32+5])
	board.units.append_array([[1,0,16*32+25],[1,1,13*32+24],[1,3,19*32+24]])
	if i>=3:board.units.append([1,1,16*32+27])
	return board

static func spent(board:Dictionary)->int:
	var used:=0
	for u in board.units:
		if u[0]==0:used+=COST[int(u[1])]
	return used

static func index_at(board:Dictionary,id:int)->int:
	for j in board.units.size():
		if board.units[j][0]==0 and board.units[j][2]==id:return j
	return -1

static func error(board:Dictionary,id:int,kind:int)->String:
	if id<0 or id>=board.tiles.size():return "请点选战场内的格子"
	var prior:=index_at(board,id)
	if kind==-1:return "" if prior>=0 else "请点蓝队单位脚下的底座"
	if board.mode==Modes.Id.DEFENSE and kind!=2:return "守城只需要布置泡泡塔"
	var x:=id%32
	var z:=id>>5
	if kind!=2 and (x<5 or x>8 or z<12 or z>20):return "队员和车辆只能放在蓝色阵地内"
	if kind==2 and (absi(x-3)<=1 and absi(z-16)<=1 or absi(x-28)<=1 and absi(z-16)<=1):return "请给城楼留一点空间"
	if kind==2 and board.mode!=Modes.Id.DEFENSE and (x>15 or (x==15 and absi(z-16)<=1)):return "泡泡塔要放在蓝队一侧，避开中央目标"
	var reason:=Placement.deployment_error(board,id,0,kind)
	if not reason.is_empty():return reason
	var used:=spent(board)
	var copies:=0
	for j in board.units.size():
		var u:Array=board.units[j]
		if j==prior:
			used-=COST[u[1]]
		elif u[0]==0 and u[1]==kind:copies+=1
	if board.mode!=Modes.Id.DEFENSE and copies>=2:return "同一种单位最多放两个，试试搭配其他单位"
	if used+COST[kind]>MISSIONS[board.battlefield].budget:return "点数不够，先移除一个蓝队单位"
	return ""

static func standard(red:bool)->Dictionary:
	var parts:=B.starter()
	var key:="bubble_cannon" if red else "frost_cannon"
	var kit:=Weapons.Mount.suggest(parts,key,Weapons.SPECS[key].color)
	parts.append_array(kit.parts)
	if red:
		for p in parts:
			if p.c=="2368d1":p.c="de4538"
	return {"parts":parts,"actor":{"role":"工程师","suit":"e64c41" if red else "1676ea"},"program":{}}

static func scenario(i:int)->Dictionary:
	var mission:Dictionary=MISSIONS[i]
	var rules:={"time":90,"goal":mission.goal,"wave":maxi(1,mission.wave),"events":[]}
	for e in mission.events:
		rules.events.append({"when":"time","n":e[0],"action":e[1]})
	if Fields.MODES[i]==0:rules.cargo="粮草" if i==1 else "清水"
	return rules

class Assessment:
	var used: int
	var stars := 0
	var efficient := false
	var precise := false
	var draw := false

static func won(sim: Sim) -> bool:
	if sim.mode == Modes.Id.DEFENSE: return sim.outcome == Sim.Outcome.DEFENDED
	return sim.outcome == Sim.Outcome.BLUE_WIN and sim.score[0] >= sim.goal

# A single assessment drives both the medal count and the goal descriptions.
static func assess(sim: Sim) -> Assessment:
	var report := Assessment.new()
	if not sim.finished(): return report
	report.used = spent(sim.board)
	report.draw = sim.outcome == Sim.Outcome.DRAW or (
		sim.outcome == Sim.Outcome.TIMEOUT and sim.score[0] == sim.score[1])
	if not won(sim): return report
	var mission: Dictionary = MISSIONS[sim.board.battlefield]
	report.efficient = report.used < mission.budget
	report.precise = sim.score[1] == 0 if sim.mode == Modes.Id.DEFENSE else sim.ticks <= mission.fast * 10
	report.stars = 1 + int(report.efficient) + int(report.precise)
	return report

static func rating(sim: Sim) -> int:
	return assess(sim).stars

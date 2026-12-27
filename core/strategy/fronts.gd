extends RefCounted
## Objective ownership, convoy scoring and waves use the simulation clock.
const M=preload("res://core/simulation/game_modes.gd")
const Missions=preload("res://core/simulation/campaign_rules.gd")
const R=preload("res://core/strategy/roster.gd")
const AREAS=["A 北线","B 中线","C 南线"]
const ASSIGNMENTS=["过峡谷争旗，分兵守住补给站","护送粮车，抢先运回 10 袋粮",
	"守住三座浮桥，阻止云团进入蓝营","控制山顶，支援两侧山路","护送水车，抢先运回 10 壶水","分守两岸，拦截绕行的云团"]
const BRIEF=["从中央取水晶，先运回 10 颗","占领中央据点，每秒得 1 分",
	"守住 10 波，漏过 5 只就要重试","每 3 批建一段桥，后两段各需要一座补给站","自由建造与演练，随时结束"]
const TIME=600
const SKILL_TICKS=60
var used:=-1
var end_tick:=0
var _events:=[]
var _peak_supply:=0
var _first_control:=-1
var captures:=[0,0]

static func brief(board:Dictionary)->String:
	if board.get("armor",false):return "自由调兵，争夺三个信标，每座每秒得 1 分"
	if board.has("battlefield"):return ASSIGNMENTS[int(board.battlefield)]
	return BRIEF[int(board.mode)]

static func cargo(board:Dictionary)->String:
	match int(board.get("battlefield",-1)):
		1:return "袋粮"
		4:return "壶水"
	return "颗水晶"

func begin(sim):
	sim.next_wave=450
	if sim.board.has("battlefield"):
		var mission:=Missions.mission(sim.board.battlefield,sim.n)
		for event in mission.events:
			_events.append([int(event[0])*70,event[1]])

static func skill_name(mode:int,choice:int)->String:
	if choice==1:return "冰晶减速"
	return "全塔连发" if mode==M.Id.DEFENSE else "鸣鼓加速"

func issue(sim,choice:int):
	used=choice
	end_tick=sim.ticks+SKILL_TICKS
	sim.report(0,skill_name(sim.mode,choice)+" · 6 秒",sim.board.marks[2])

func multiplier(sim,team:int)->float:
	if sim.ticks>=end_tick:return 1.0
	if team==0 and used==0 and sim.mode!=M.Id.DEFENSE:return 1.5
	if team==1 and used==1:return .5
	return 1.0

func _weather(sim):
	while not _events.is_empty() and _events.front()[0]<=sim.ticks:
		var action:String=_events.pop_front()[1]
		match action:
			"rain":
				sim.weather=3
				sim.report(0,"开始下雨，避开泥地和浅滩",sim.board.marks[2])
			"sun":
				sim.weather=0
				sim.report(0,"天气转晴",sim.board.marks[2])
			"red":
				sim.report(0,"红队增援，留意补给线",sim.board.marks[1])
				if sim.opponent!=null:sim.opponent.reinforce(sim)

func _wave(sim):
	sim.waves_sent+=1
	sim.next_wave=sim.ticks+sim.wave*10
	var enter:=int(sim.board.gates[1])
	var home:=int(sim.board.gates[0])
	var paths:=[]
	for i in 3:
		var road:Array=sim.grid.path(enter,home)
		if i!=0:
			var via:int=sim.n/2+sim.n*(sim.n/2+(-sim.n/8 if i==1 else sim.n/8))
			var to:Array=sim.grid.path(enter,via)
			var back:Array=sim.grid.path(via,home)
			if not to.is_empty() and not back.is_empty():road=to+back.slice(1)
		paths.append(road)
	var label:="第 %d 波从红营出发"%sim.waves_sent
	sim.report(0,label,enter)
	for j in mini(4+sim.waves_sent+sim.level,13):
		var u:Dictionary=sim.spawn(1,"cloud",enter,sim.waves_sent>=2 and j%(5-sim.level)==0)
		u.path=paths[(j+sim.waves_sent)%3]
		u.wait=8*j
		u.dest=home
		u.speed=maxf(1.5+sim.waves_sent*.07+sim.level*.15,float(u.path.size())/45.0)
		if sim.waves_sent>=6:
			u.max_hp+=10
			u.hp=u.max_hp

func before(sim):
	_weather(sim)
	if sim.mode==M.Id.DEFENSE:
		if sim.ticks>=sim.next_wave and sim.waves_sent<sim.goal:_wave(sim)
		for u in sim.units:
			if u.kind==4 and u.wait>0:u.wait-=1
			if sim.ticks<end_tick and used==0 and u.kind==2:
				for gun in u.weapons:u.weapon_cool[gun]=maxi(0,u.weapon_cool[gun]-1)

func _control(sim,objectives:bool):
	var spots:Array=sim.board.flags if objectives else sim.board.posts
	var owners:Array=sim.owners if objectives else sim.post_owners
	var power:Array=sim.control if objectives else sim.post_control
	for i in spots.size():
		var at:Vector3=sim.pos(spots[i])
		var balance:=0
		var radius:=3.6 if objectives else 2.6
		for u in sim.units:
			if not u.active or u.kind in [2,4] or u.repair>0 or u.offline or u.pos.distance_squared_to(at)>radius*radius:continue
			balance+=1 if u.team==0 else -1
		var previous:int=owners[i]
		power[i]=clampi(power[i]+clampi(balance,-2,2)*2,-100,100)
		if power[i]>=100:owners[i]=0
		elif power[i]<=-100:owners[i]=1
		elif (previous==0 and power[i]<=0) or (previous==1 and power[i]>=0):owners[i]=-1
		var owner:int=owners[i]
		if previous!=owner and owner>=0:
			var name:String=(AREAS[i] if spots.size()==3 else "中央据点") if objectives else ["北补给站","南补给站"][i]
			sim.report(0,("蓝队" if owner==0 else "红队")+"占领"+name,spots[i])
			captures[owner]+=1
			if owner==0 and objectives and _first_control==-1:_first_control=sim.ticks
		if sim.ticks%10 or owner<0:continue
		if objectives:
			sim.score[owner]+=1
			sim.victory_sites[owner]+=1
		else:
			sim.economy.add(owner,1)
			sim.economy.posts[owner]+=1
			sim.controlled[owner]+=1
	_peak_supply=maxi(_peak_supply,sim.post_owners.count(0))

func after(sim):
	_control(sim,false)
	match sim.mode:
		M.Id.CAPTURE:
			_control(sim,true)
			if maxi(sim.score[0],sim.score[1])>=sim.goal or sim.ticks>=sim.time_limit*10:sim._finish(sim._score_outcome())
		M.Id.CRYSTAL:
			if maxi(sim.score[0],sim.score[1])>=sim.goal or sim.ticks>=sim.time_limit*10:sim._finish(sim._score_outcome())
		M.Id.TRANSPORT:
			if sim.score[0]>=sim.goal:sim._finish(sim.Outcome.BRIDGE_BUILT)
			elif sim.ticks>=sim.time_limit*10:sim._finish(sim.Outcome.TIMEOUT)
		M.Id.DEFENSE:
			var count:=0
			for u in sim.units:
				if u.kind!=4 or not u.active:continue
				if not u.wait:
					var normal:float=u.speed
					u.speed=normal*multiplier(sim,1)
					sim.move_unit(u)
					u.speed=normal
				if u.active:count+=1
			if sim.score[1]>=5:sim._finish(sim.Outcome.BREACHED)
			elif sim.waves_sent==sim.goal and count==0:sim._finish(sim.Outcome.DEFENDED)
			elif sim.ticks>=sim.time_limit*10:sim._finish(sim.Outcome.DEFENSE_TIMEOUT)

static func challenges(board:Dictionary)->Array:
	if board.mode==M.Id.TRANSPORT:return ["占领两座补给站","9 分钟内竣工"]
	if board.mode==M.Id.FREE:return []
	if board.mode==M.Id.DEFENSE:return ["控制补给站累计 30 秒","零漏过"]
	if board.mode==M.Id.CRYSTAL:return ["同时占领两座补给站","损失至多 3 辆车或建筑"]
	return ["曾占领补给站","前 90 秒拿下据点"]

func assessment(sim)->Dictionary:
	var won:bool=sim.outcome in [sim.Outcome.BLUE_WIN,sim.Outcome.DEFENDED,sim.Outcome.BRIDGE_BUILT]
	var side:=_peak_supply>0
	var efficient:=_first_control>=0 and _first_control<=900
	if sim.mode==M.Id.DEFENSE:
		side=sim.controlled[0]>=30
		efficient=sim.score[1]==0
	elif sim.mode==M.Id.CRYSTAL:
		side=_peak_supply==2
		efficient=sim.casualties[0]<=3
	elif sim.mode==M.Id.TRANSPORT:
		side=_peak_supply==2
		efficient=sim.ticks<=5400
	return {"won":won,"secondary":side,"efficient":efficient,"stars":(1+int(side)+int(efficient)) if won else 0}

func advice(sim)->String:
	if sim.mode==M.Id.TRANSPORT:
		if _peak_supply<2:return "让队员分别守住南北补给站，接通三段桥的供料线。"
		return "试着缩短取货路线，比较运输车每次往返用的时间。"
	if sim.mode==M.Id.DEFENSE:
		if sim.score[1]>0:return "留意哪一路漏过云团，试试在几条路的汇合处补一座塔。"
		if sim.board.has("battlefield") and sim.controlled[0]<30:return "派车占领补给站，累计控制 30 秒可以完成额外目标。"
		return "金冠云团会反击。留一名工程队员在塔旁，受损时可以抢修。"
	if sim.casualties[0]>2 and sim.economy.fixed[0]<2:return "前线损失较大。试试建维修站，让掉件的战车先撤回。"
	if sim.controlled[0]<30:return "补给站每秒提供 1 块积木。试试让侦察车先去占领。"
	if sim.mode==M.Id.CRYSTAL and sim.convoys[0]<sim.goal:return "派一辆轻型战车护送运输车，减少途中停机。"
	if sim.economy.stock[0]>200:return "仓库还剩很多积木，试试提前生产一支预备队。"
	return "再试一次不同的分兵路线，比比能否更快完成任务。"

extends RefCounted
## A plan assigns a road and an order to each vehicle. Both sides use the
## same arithmetic, including the preview. A formation is inferred from
## actual deployment, not the last formation button that was touched.
const Field=preload("res://core/turns/field.gd")
const Schema=preload("res://core/storage/save_schema.gd")
const NAMES=["盾卫车","飞轮车","泡泡炮","运输车","修理车"]
const SHORT=["盾卫","飞轮","泡泡","运输","修理"]
const HEALTH=[16,11,11,12,10]
const POWER=[3,4,4,3,2]
const HIT=[1,2,3,1,1]
const TALENTS=["排在最前。掩护时能挡 5 点损伤。","草原、沙地力量 +2。","登上山地，力量 +2。","水岸、冰原力量 +2。","林地力量 +2。出力时给同路受损最多的伙伴修 2 点。"]
const FAVORITE=[1,2,3,4,1,3]
const ACTIONS=["争夺","掩护","休整"]
const PATTERNS=[
	{"name":"锋矢阵","count":[1,3,1],"lanes":[1,0,1,1,2],"bonus":[0,2,0]},
	{"name":"双翼阵","count":[2,1,2],"lanes":[1,0,2,0,2],"bonus":[1,0,1]},
	{"name":"北雁阵","count":[2,2,1],"lanes":[0,2,1,0,1],"bonus":[1,1,0]},
	{"name":"南雁阵","count":[1,2,2],"lanes":[2,0,1,2,1],"bonus":[0,1,1]}]
const CAPTAINS=["飞羽","磐石","小满"]
const MOTTO=["擅长抢旗","擅长守桥","擅长维修"]
# name, strength, shield, bonus damage, repairs per vehicle
const TRICKS=[
	["接力推车",3,0,0,0],["登高望远",3,0,2,0],["浮桥接应",3,2,0,0],
	["林间掩护",2,4,0,0],["铺路板",2,0,0,2],["防滑链",3,3,0,0]]
const SPECIALS=[["顺风出发",5,0,0,0],["连环护盾",3,7,0,0],["移动工坊",2,0,0,5]]
const COST=[0,1,2,3]
const KITS=[
	["轻装","不用额外配件"],
	["越野轮","飞轮车在北路或南路力量 +1"],
	["稳固货架","运输车在我方已装货的路上力量 +2"],
	["加厚挡板","每路掩护时多挡 2 点损伤"],
	["望远镜","泡泡炮在中路力量 +1"],
	["工具箱","主动休整时多恢复 3 点耐久"],
	["蓄能盒","开局多 2 点计策"]]
enum Order { PUSH, GUARD, REST }
enum Art { NONE, CHEER, LOCAL, SPECIAL }

static func formation(which:int)->Dictionary:
	return {"lanes":PATTERNS[which].lanes.duplicate(),"orders":[0,0,0,0,0],"art":0,"target":1}

static func trick(art:int,captain:int,land:int)->Array:
	match art:
		Art.CHEER:return ["齐声鼓劲",1,0,0,0]
		Art.LOCAL:return TRICKS[land]
		Art.SPECIAL:return SPECIALS[captain]
	return ["不用计",0,0,0,0]

static func effect(t:Array)->String:
	var parts:=["力量 +%d"%t[1]]
	if t[2]:parts.append("抵挡 %d"%t[2])
	if t[3]:parts.append("冲击 +%d"%t[3])
	if t[4]:parts.append("同路各修 %d"%t[4])
	return "  ·  ".join(parts)

static func normal(raw:Variant)->Dictionary:
	if not raw is Dictionary or not Schema._index(raw.get("art"),4) or not Schema._index(raw.get("target"),3):return {}
	var plan:={"art":int(raw.art),"target":int(raw.target)}
	for key in ["lanes","orders"]:
		var a=raw.get(key)
		if not a is Array or a.size()!=NAMES.size():return {}
		plan[key]=[]
		for v in a:
			if not Schema._index(v,3):return {}
			plan[key].append(int(v))
	for lane in 3:
		if plan.lanes.count(lane)>3:return {}
	return plan

static func can_cast(plan:Dictionary,art:int,lane:int,health:Array,points:int,land:int)->String:
	if art==Art.NONE:return ""
	if points<COST[art]:return "还差 %d 点计策"%(COST[art]-points)
	var ready:=0
	for i in NAMES.size():
		if plan.lanes[i]==lane and health[i]>0 and plan.orders[i]!=Order.REST:ready+=1
	if not ready:return "这一路需要有车出力"
	if art==Art.LOCAL and land==Field.Land.PLAIN and ready<2:return "草原接力需要两辆车出力"
	return ""

static func power(id:int,health:int,order:int,land:int,weather:int,lane:int,kit:int,loaded:bool)->Dictionary:
	if health<=0 or order==Order.REST:return {"base":0,"terrain":0,"weather":0,"kit":0,"worn":0,"guard":0,"value":0}
	var terrain:=2 if FAVORITE[land]==id else 0
	var climate:=0
	if (weather==3 and id==1) or (weather==5 and id==2):climate=-1
	elif (weather==4 and id==0) or (weather==2 and id==4):climate=1
	var extra:=0
	if kit==1 and id==1 and lane!=1:extra=1
	elif kit==2 and id==3 and loaded:extra=2
	elif kit==4 and id==2 and lane==1:extra=1
	var worn:=-1 if health*2<=HEALTH[id] else 0
	var guard:=-1 if order==Order.GUARD else 0
	return {"base":POWER[id],"terrain":terrain,"weather":climate,"kit":extra,"worn":worn,"guard":guard,
		"value":maxi(1,POWER[id]+terrain+climate+extra+worn+guard)}

static func climate_rule(weather:int)->String:
	match weather:
		2:return "夜晚修理车力量 +1"
		3:return "雨天飞轮车力量 −1"
		4:return "雪天盾卫车力量 +1"
		5:return "雾天泡泡炮力量 −1"
	return "天气不影响力量"

static func deploy(plan:Dictionary,health:Array,points:int,field:Dictionary,weather:int,loaded:Array,side:int,kit:int,captain:int)->Dictionary:
	var lines:=[]
	var count:=[0,0,0]
	var breakdown:=[]
	var rest:=false
	for lane in 3:
		lines.append({"crew":[],"strength":0,"total":0,"damage":0,"shield":0,"formation":0,
			"skill":0,"repair":0,"hit":0,"blocked":0,"target":-1,"heal":0})
	for i in NAMES.size():
		var lane:int=plan.lanes[i]
		var info:Dictionary=lines[lane]
		var order:int=plan.orders[i]
		var amount:=power(i,health[i],order,field.land[lane],weather,lane,kit,loaded[lane]==side)
		breakdown.append(amount)
		if not health[i]:continue
		if order==Order.REST:
			rest=true
			continue
		count[lane]+=1
		info.crew.append(i)
		info.strength+=amount.value
		if order==Order.GUARD:info.shield+=5 if i==0 else 3
		else:info.damage+=HIT[i]
	var pattern:=-1
	for j in PATTERNS.size():
		if count==PATTERNS[j].count:pattern=j
	var art:=trick(plan.art,captain,field.land[plan.target])
	for lane in 3:
		var info:Dictionary=lines[lane]
		if info.shield>0 and kit==3:info.shield+=2
		if pattern>=0:info.formation=PATTERNS[pattern].bonus[lane]
		if lane==plan.target:
			info.skill=art[1]
			info.shield+=art[2]
			info.damage+=art[3]
			info.repair=art[4]
		info.total=info.strength+info.formation+info.skill
		if not info.crew.is_empty():info.target=info.crew.front()
	var remaining:int=points-COST[plan.art]
	return {"form":pattern,"lines":lines,"units":breakdown,"skill":art[0],"spent":COST[plan.art],
		"before":points,"after":mini(5,remaining+1+int(rest)),"rest":rest}

static func repair(side:Dictionary,plan:Dictionary,health:Array,kit:int)->Array:
	var after:=health.duplicate()
	for i in NAMES.size():
		if health[i]==0:
			after[i]=HEALTH[i]
		elif plan.orders[i]==Order.REST:
			after[i]=mini(HEALTH[i],health[i]+(8 if kit==5 else 5))
	for lane in 3:
		var line:Dictionary=side.lines[lane]
		var worst:=-1
		var need:=0
		for id in line.crew:
			if line.target==id:after[id]=maxi(0,health[id]-line.hit)
			if after[id]==0:continue
			after[id]=mini(HEALTH[id],after[id]+line.repair)
			if HEALTH[id]-after[id]>need:
				need=HEALTH[id]-after[id]
				worst=id
		if 4 in line.crew and after[4]>0 and worst>=0:
			line.heal=mini(2,need)
			after[worst]+=line.heal
	return after

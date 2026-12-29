extends RefCounted
## Persistent posts, physical freight and moving clouds. No combat score for
## dealing damage. Winning always requires doing something on the map.
const Engagement=preload("res://core/turns/operations/engagement.gd")
const March=Engagement.March
const Plan=March.Plan
const Arena=Plan.Arena
const M=Arena.M
const GOLD=[
	"让主旗和一处侧翼据点同时变蓝",
	"让伙伴护送运输车把粮送回营地",
	"同一轮由两辆不同的车拦下云团",
	"让蓝队连续两轮守住主旗",
	"让两辆不同的车都送水回营",
	"雾散前至少拦下两朵云"]
const REFLECT=[
	"把所有车都派到主旗，哪边的山路会空出来？",
	"护卫车跑在前面时，谁来照顾装粮慢下来的伙伴？",
	"两辆车守同一座桥，另一座桥上的云团会往哪走？",
	"早到的伙伴该继续赶路，还是留下来警戒？",
	"泉眼离蓝营有多远？最迟要在第几轮往回走？",
	"雾散之前，靠近渡口观察和留在营地等，哪种看得更早？"]

static func goal(a:Arena)->String:
	if a.tab=="armor":return "同时控制两座信标得 1 分。先得 4 分。"
	match a.mode:
		M.CRYSTAL:return "去三处取%s，运回自己营地。先送回 3 份。"%a.goods()
		M.TRANSPORT:return "把建材运回蓝营，每份铺一段，修好 3 段桥。"
		M.DEFENSE:return "守住蓝营外的蓝色防线。漏过 3 朵云就要重试。"
		M.FREE:return "试走路线、侦察和协作，回合结束恢复计策。"
	return "控制主旗每轮得 1 分，先得 4 分。"

static func lesson(a:Arena)->String:
	if a.tab=="campaign":return GOLD[a.index]
	if a.tab=="armor":return "同一轮守住南北两座信标"
	if a.transport():return "两辆不同的车都运回物资"
	if a.mode==M.DEFENSE:return GOLD[2]
	if a.mode==M.FREE:return "去高地观察，比较山下的视野"
	return GOLD[0]

static func score(a:Arena,s:Dictionary)->String:
	match a.mode:
		M.DEFENSE:return "已拦 %d 朵    漏过 %d / 3"%s.score
		M.TRANSPORT:return "桥面  %d / 3 段"%s.score[0]
		M.FREE:return "自由探索"
	return ("送达 " if a.transport() else "得分 ")+" 蓝 %d  ·  红 %d"%s.score

# The final two Fei River waves have the same size on both levels.
# A diversion in the south precedes a concentrated push in the north.
static func waves(a:Arena,turn:int,level:int)->Array:
	if a.mode!=M.DEFENSE or turn<1 or turn>a.ceiling-3:return []
	if a.tab=="campaign" and a.index==5 and level==1:
		if turn==a.ceiling-4:return [2,2,0]
		if turn==a.ceiling-3:return [1,1,1,1,2]
	var j:=(turn+a.index)%3
	if turn==a.ceiling-3:return [j,(j+1)%3,(j+2)%3,0,2]
	if turn==2 or turn>=a.ceiling-5:return [j,(j+2)%3,1]
	return [j]

# Everyone can see the weather forecast. Its path also drives the actual
# wave. Protect the camp perimeter, so waiting on the base is not enough.
static func perimeter(a:Arena,level:int)->float:
	var line:=(7.7 if level==0 else 8.3)*a.scale
	for post in a.posts:line=minf(line,a.distance(post,a.board.marks[0])-1.)
	return maxf(0.,line)

static func forecast(game)->Array:
	var a:Arena=game.area
	var no:int=game.number()
	if a.mode!=M.DEFENSE or no>a.ceiling:return []
	var clouds:Array=game.state.clouds.duplicate()
	for gate in waves(a,no,game.level):clouds.append({"at":a.posts[gate],"gate":gate})
	var base:int=a.board.marks[0]
	var border:=perimeter(a,game.level)
	var result:=[]
	for cloud in clouds:
		var path:=a.route(cloud.at,base)
		var speed:=maxi(4*a.scale,ceili((path.size()-1)/float(a.ceiling-no+1)))
		var trail:=[]
		var arrives:=false
		for i in mini(path.size(),speed+1):
			trail.append(path[i])
			if a.distance(path[i],base)<=border:
				arrives=true
				break
		result.append({"gate":cloud.gate,"trail":trail,"arrives":arrives})
	return result

static func clouds(game,t:Dictionary):
	var a:Arena=game.area
	if a.mode!=M.DEFENSE:return
	var s:Dictionary=t.after
	var next:=[]
	# Existing clouds go first. Every covering toy has at most one volley.
	for wave in forecast(game):
		var trail:=[]
		var hero:=-1
		var leaked:=false
		for cell in wave.trail:
			trail.append(cell)
			for role in [2,1,0,4,3]:
				if not s.life[role] or role in t.interceptors or t.watch.has(role):continue
				if t.orders[role].stance in [Plan.Stance.REST,Plan.Stance.GUARD]:continue
				if not March.can_hit(game,t.smoke,role,s.cells[role],cell):continue
				if a.distance(s.cells[role],cell)>a.sight(role,s.cells[role],t.weather) and not Plan.Recon.sees(a,Plan.Recon.sources(a,s,0,t.weather),cell):continue
				hero=role
				break
			if hero>=0:
				t.interceptors.append(hero)
				s.score[0]+=1
				break
			if wave.arrives and cell==wave.trail.back():
				s.score[1]+=1
				leaked=true
				break
		t.cloud_motion.append({"trail":trail,"hero":hero,"leaked":leaked})
		if hero<0 and not leaked:next.append({"at":trail.back(),"gate":wave.gate})
	s.clouds=next

static func _station(a:Arena,t:Dictionary,id:int)->int:
	var s:Dictionary=t.after
	if not s.life[id] or t.orders[id].stance==Plan.Stance.REST:return -1
	var nearest:=-1
	var range_:=INF
	for j in 3:
		var center:=a.anchor(j,id/5)
		var d:=a.distance(s.cells[id],center)
		if d<=a.vicinity[j] and d<range_ and a.direct(s.cells[id],center):
			nearest=j
			range_=d
	return nearest

static func _freight(a:Arena,t:Dictionary):
	var s:Dictionary=t.after
	var serviced:=[]
	for side in 2:
		if side==1 and a.mode==M.TRANSPORT:continue
		var truck:=3+side*5
		if s.load[truck]>0:
			for j in 5:
				var body:=side*5+j
				if s.life[body] and t.orders[body].stance==Plan.Stance.ESCORT and a.distance(s.cells[body],s.cells[truck])<=3.*a.scale and a.direct(s.cells[body],s.cells[truck]):
					s.escorted[side]=true
		for role in [3,1,4,0,2]:
			var id:int=role+side*5
			if not s.life[id] or t.orders[id].stance==Plan.Stance.REST:continue
			var post:int=t.station[id]
			if s.load[id]>0 and s.cells[id] in a.bays[side]:
				var amount:int=s.load[id]
				if a.mode==M.TRANSPORT:amount=mini(amount,3-s.score[side])
				s.score[side]+=amount
				t.delivery[id]=amount
				if id not in s.returned:s.returned.append(id)
				if id==truck:
					if s.escorted[side] and side==0:s.protected_trip=true
					s.escorted[side]=false
				s.load[id]=0
			elif s.load[id]==0 and post>=0 and t.held[post]==side and post not in serviced:
				s.load[id]=2 if role==3 else 1
				t.pickups[id]=s.load[id]
				serviced.append(post)
		if not s.life[truck]:s.escorted[side]=false

static func settle(a:Arena,t:Dictionary):
	var s:Dictionary=t.after
	for id in 10:t.station.append(_station(a,t,id))
	for j in 3:
		var blue:bool=j in t.station.slice(0,5)
		var red:bool=j in t.station.slice(5)
		var hold:=-2 if blue and red else (-1 if not blue and not red else int(red))
		# A central occupant with a nearby partner can keep working
		# under pressure. A lone car on the point can be pinned down.
		if hold==-2:
			var support:=[]
			for id in 10:
				if t.station[id]!=j or not a.on_center(s.cells[id],j):continue
				var side:=id/5
				if side not in support and t.station.slice(side*5,side*5+5).count(j)>=2:support.append(side)
			if support.size()==1:
				hold=support.front()
				t.secured.append(j)
		t.held.append(hold)
		if hold>=0:s.owners[j]=hold
		elif hold==-2:s.owners[j]=-1
	if a.tab=="armor":
		for side in 2:
			if t.held.count(side)>=2:s.score[side]+=1
	elif a.mode==M.CAPTURE and t.held[0]>=0:s.score[t.held[0]]+=1
	elif a.transport():_freight(a,t)
	var met:=false
	if a.tab=="campaign":
		match a.index:
			1:met=s.protected_trip
			3:met=t.held[0]==0 and t.before.main
			5:met=t.no<=4 and s.score[0]>=2
	if a.tab=="armor":met=t.held[1]==0 and t.held[2]==0
	elif a.index not in [1,3,5] or a.tab!="campaign":
		if a.mode==M.DEFENSE:met=t.interceptors.size()>=2
		elif a.transport():met=s.returned.filter(func(id):return id<5).size()>=2
		elif a.mode==M.CAPTURE:met=t.held[0]==0 and 0 in t.held.slice(1)
	s.main=t.held[0]==0
	if met and not s.lesson:s.lesson=t.no

static func ended(a:Arena,s:Dictionary,completed:int)->bool:
	if completed>=a.ceiling:return true
	match a.mode:
		M.DEFENSE:return s.score[1]>=3 or (completed>=a.ceiling-3 and s.clouds.is_empty())
		M.CRYSTAL,M.TRANSPORT:return s.score.max()>=3
		M.CAPTURE:return s.score.max()>=4
	return false

static func result(a:Arena,s:Dictionary,completed:int)->Dictionary:
	var done:=ended(a,s,completed)
	var won:bool=s.score[0]>s.score[1]
	var tie:bool=s.score[0]==s.score[1] and a.mode in [M.CAPTURE,M.CRYSTAL]
	if a.mode==M.DEFENSE:won=s.score[1]<3
	if a.mode==M.TRANSPORT:won=s.score[0]>=3
	won=won and done and a.mode!=M.FREE
	var stars:=1+int(s.lesson>0)+int(s.disabled==0) if won else 0
	var title:="蓝队获胜" if won else ("平分秋色" if tie else "再试一次")
	return {"won":won,"stars":stars,"title":"练习完成" if a.mode==M.FREE else title}

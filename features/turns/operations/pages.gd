extends RefCounted
const Outlook=preload("res://features/turns/operations/outlook.gd")
const Twin=preload("res://features/turns/operations/comparison_map.gd")
const W=preload("res://features/turns/widgets.gd")
const Report=preload("res://features/turns/operations/report.gd")
const Catalog=preload("res://features/turns/pages.gd")
const Records=Catalog.Records
const Crest=Catalog.Crest
const UI=W.UI
const Game=Report.Game
const Arena=Game.Arena
const Goals=Game.Goals
const Squad=Game.Squad
const Plan=Game.Plan
var catalog:=Catalog.new()
var p

func setup(page):
	p=page
	catalog.p=page

func choose():
	catalog.choose(true)

func page(title:String,width:=728)->VBoxContainer:
	var col:VBoxContainer=p.host.popup(title,width)
	col.add_theme_constant_override("separation",12)
	return col

func done(col:VBoxContainer):
	W.button(col,"回到沙盘",p.host.close_dialog,"primary",54,20)

func help():
	var col:=page("怎样指挥车队",758)
	for tip in [
		["1    选车，再选地点","直接点蓝车或底部车名，再点地面、据点或「回营」。金色实线是这轮的预计路线，虚线是以后要走的路。点「途经点」能指定中途绕去哪。"],
		["2    先侦察，再行动","暗处看不清红车，问号是最近两轮的旧线索。飞轮车看得远。树木、墙和山坡会遮挡视线。橙色是预计射程。红色是已发现红车的当前射程，没算它们移动。"],
		["3    给伙伴留出路","两队一起行动。桥上有车就要等。警戒会拦住第一辆进入射程的对方车辆。装货的车走得慢，点另一辆蓝车，再点「护送」。"],
		["4    尝试两种安排","不需要倒计时。按返回可以暂存。确认后点车名查看得失。点「换个打法」试改一轮。在上局回放里还可推演到终局，原记录保留。"]]:
		W.text(col,tip[0],20,W.BLUE,true)
		W.wrap(col,tip[1],18)
	W.wrap(col,"点「展开」放宽地图。两指缩放，长按看地形。拉近后拖小地图换战线，点底部车名找回伙伴。",17,W.SEA,true)
	done(col)

func mission():
	var a:Arena=p.area
	var col:=page(a.name+"   ·   "+p.mission_name(),790)
	W.wrap(col,Goals.goal(a),22,W.BLUE,true)
	var rule:="到达据点圈里就能争夺。双方都到时，要站到中心，并有一辆同伴在圈里接应。两队都做到就继续对峙。"
	if a.mode==Arena.M.DEFENSE:rule="箭头是本轮路线，红箭头会碰到防线。「下轮新云」只数下一轮出发的云。车要看得见、够得着。每车每轮只能拦一朵，拦云后不再发射。"
	elif a.transport():rule+=" 每处每轮只能装一辆。运输车装两份，其他车一份。停在蓝营青色卸货区才算送达。"
	W.wrap(col,rule,18)
	var extra:="北侧据点能照亮附近，南侧据点能修车。双方争夺时效果暂停。"
	if a.mode in [Arena.M.CAPTURE,Arena.M.CRYSTAL]:extra+=" 到回合上限时，领先的队伍获胜。"
	W.wrap(col,extra,17)
	if a.tab=="campaign":
		var l:Dictionary=Catalog.Lessons.BOOK[a.index]
		var lesson:=W.column(W.block(col,"fff6e0",14),6)
		W.wrap(lesson,"《孙子兵法 · %s篇》    %s"%[l.chapter,l.quote],20,W.GOLD,true)
		W.wrap(lesson,l.plain,17,"634621")
		W.wrap(lesson,"《三十六计》   "+l.name+"    "+l.meaning,17,"634621",true)
		W.wrap(lesson,Goals.REFLECT[a.index],18,W.GOLD,true)
	elif a.tab=="armor":
		var study:=W.column(W.block(col,"fff6e0",14),6)
		W.wrap(study,"《孙子兵法 · 虚实篇》    兵之形，避实而击虚。",20,W.GOLD,true)
		W.wrap(study,"哪座信标旁的红车最少？看不见的地方先派飞轮车去看，或用侦察气球。",17,"634621")
		W.wrap(study,"《三十六计》   声东击西",17,"634621",true)
		W.wrap(study,"试着让盾卫车去中路。下一轮再看，两翼的红车移走了吗？",18,W.GOLD,true)
	if a.mode!=Arena.M.FREE:
		W.wrap(col,"加星任务    "+Goals.lesson(a),20,W.SEA,true)
		W.wrap(col,"获胜得一星。做到加星任务、全程没有车停驶，各得一星。",17)
	done(col)

func captains():
	var col:=page("选军师")
	W.wrap(col,"每轮最多用一计，全队共用 5 点上限。回合结束恢复 1 点。特殊计策花 3 点。")
	for j in 3:
		var row:=W.row(col,16)
		row.add_child(Crest.new(j,0))
		var b:=W.button_text(row,Squad.CAPTAINS[j]+"   ·   "+Plan.TALENT[j],Plan.SPECIALS[j],p.change.bind("captain",j),p.options.captain==j,84)
		W.caption(b,Squad.CAPTAINS[j])

func gear():
	var col:=page("选择一件配件",770)
	W.wrap(col,"经典战役在沙盘或三路练习里首次获胜，都会解锁对应的配件。两个玩法的星星分别保留。",17)
	for j in Arena.KITS.size():
		var open:=Records.unlocked(p.book,j)
		var suffix:String="   ·   "+Arena.MODULES[j] if open else "   ·   先完成"+Arena.Field.names("campaign")[j-1]
		var b:=W.button(col,Arena.KITS[j]+suffix,p.change.bind("kit",j),"primary" if p.options.kit==j else "soft",61,18)
		W.caption(b,Arena.KITS[j])
		b.disabled=not open

func shapes():
	var preparing:bool=p.phase==p.Phase.READY
	var col:=page("开局部署" if preparing else "调整全队路线",780)
	W.wrap(col,"这些是五辆车要去的地方。每辆车都要沿实际道路行进。选好后，还能单独改车、指定途经点。",18)
	for j in 4:
		var plan:=Game.Staff.suggest(p.sim,0,j)
		var parts:=[]
		for role in 5:
			var op:Dictionary=plan.orders[role]
			var label:="途中"
			if p.sim.state.load[role]:label="回营"
			elif op.stance in [Plan.Stance.REST,Plan.Stance.ESCORT]:label=Plan.ACTIONS[op.stance]
			elif not p.sim.state.life[role]:label="维修"
			else:
				var near:=Game.Staff._nearest(p.area,op.to)
				label=str(p.area.posts.find(near)+1)+"号"
			parts.append(Squad.SHORT[role]+" "+label)
		var action:Callable=p.change.bind("pattern",j) if preparing else p.command.bind("form",j)
		var active:bool=p.options.pattern==j if preparing else p.orders.draft.orders==plan.orders
		var b:=W.button_text(col,Game.Staff.SHAPES[j],"    ".join(parts),action,active,89)
		W.caption(b,Game.Staff.SHAPES[j])
	var names:Array=p.area.labels()
	W.text(col,"1  %s       2  %s       3  %s"%names,18,W.SEA,true)
	if not preparing:W.wrap(col,"这会替换车队各自的路线和行动。确认前可撤销。")

func tactics():
	var col:=page("军师用计    ·    还剩 %d 点"%p.sim.state.stock[0])
	var captain:int=p.sim.captains[0]
	W.wrap(col,"每轮选一计。气球和烟幕要回到地图上选位置。确认回合前可改，不扣点。")
	for j in [1,2,3]:
		var title:=Plan.skill(j,captain)
		var note:String=Plan.SPECIALS[captain]+"   目标为"+Squad.NAMES[p.orders.selected] if j==3 else Plan.DESCRIPTION[j]
		var b:=W.button_text(col,title+"    ·    %d 点"%Plan.COST[j],note,p.command.bind("art",j),p.orders.draft.art==j,95)
		W.caption(b,title)
		b.disabled=p.sim.state.stock[0]<Plan.COST[j] or (j==3 and not p.sim.state.life[p.orders.selected])
	W.button(col,"取消计策",p.command.bind("art",0),"dark").disabled=p.orders.draft.art==0

func _locate(id:int):
	p.host.close_dialog()
	p.map.locate(id)

func _focus_buttons(col:VBoxContainer,id:int):
	var row:=W.row(col)
	if id in p.map.lens.active:W.button(row,"定位车辆",_locate.bind(id),"soft",54,19,"search")
	W.button(row,"回到沙盘",p.host.close_dialog,"primary",54,19)

func vehicle(id:int):
	if p.phase==p.Phase.REVIEW and id<5:
		detail(id)
		return
	var a:Arena=p.area
	var s:Dictionary=p.shown()
	if id>=5 and id not in s.seen[0]:return
	var role:=id%5
	var at:int=s.cells[id]
	var col:=page(("蓝队" if id<5 else "红队")+"   ·   "+Squad.NAMES[role])
	W.wrap(col,Arena.ROLES[role],20,W.BLUE,true)
	W.text(col,"%s   %s      耐久  %d / %d      载货  %d"%[a.title(at),a.coord(at),s.life[id],Squad.HEALTH[role],s.load[id]],18,W.NAVY,true)
	W.wrap(col,"所在位置能看约 %.1f 格，射程约 %d 格。每轮最多发射一次，基础冲击 %d。掩体、坡度和天气还会影响交锋。"%[a.sight(id,at,p.map.weather),floori(a.reach(id,at,p.sim.kit)),Arena.HITS[role]])
	if p.phase==p.Phase.PLAN:
		if id>=5:
			var active:bool=p.orders.draft.orders[p.orders.selected].aim==id
			var action:Callable=p.command.bind("target",-1 if active else id)
			var b:=W.button(col,"取消瞄准" if active else "让"+Squad.NAMES[p.orders.selected]+"优先瞄准",action,"orange",54,19)
			W.caption(b,"取消瞄准" if active else "优先瞄准")
			b.disabled=not s.life[p.orders.selected]
		else:
			for j in 5:
				W.wrap(col,Plan.ACTIONS[j]+"    "+Plan.EXPLAIN[j],17)
	_focus_buttons(col,id)

func ground(at:int):
	var a:Arena=p.area
	if at<0 or at>=a.n*a.n:return
	var col:=page(a.title(at)+"    ·    "+a.coord(at),675)
	var current:int=p.map.weather
	if a.reachable(at):
		W.wrap(col,"进入这格要花 %d 点路程。走一格路面花 10 点，爬上一级坡还要多花 6 点。"%a.cost(at,current),20,W.BLUE,true)
		if at in a.bays[0]:W.wrap(col,"蓝营卸货区。载货的车停在这里就能交货，休整时暂停。",18,W.SEA,true)
		var h:=int(a.board.tiles[at])/20
		W.wrap(col,"高度 %d 级。高处能看得远，达到 2 级还能多一格射程。由高处向低处发射，冲击多 1 点。"%h)
		W.wrap(col,"靠近树丛、岩石或墙体，可挡 1 点冲击。" if a.cover(at) else "这里没有天然掩体。给前面的伙伴安排掩护，或选一处有遮挡的地方。")
		var turn:int=p.report.no if p.phase==p.Phase.REVIEW else p.sim.number()
		if turn<a.ceiling and a.weather(turn+1)!=current:W.wrap(col,"下轮天气变化，这格要花 %d 点路程。"%a.cost(at,a.weather(turn+1)),18,W.GOLD)
	else:W.wrap(col,"车辆无法从这格通过。试试绕过障碍，或在浅滩、桥面上通行。",19,W.CORAL,true)
	if p.phase==p.Phase.PLAN and (a.reachable(at) or p.orders.tool in ["smoke","scan"]):
		var label:String={"via":"设为途经点","smoke":"放置烟幕","scan":"放置侦察气球"}.get(p.orders.tool,"设为目的地")
		W.button(col,label,p.command.bind("tap",at),"primary",52)
	done(col)

func detail(id:int):
	var t:Dictionary=p.report
	var col:=page("第 %d 回合   ·   %s"%[t.no,Squad.NAMES[id]],695)
	W.text(col,"耐久  %d → %d     ·     %s"%[t.before.life[id],t.after.life[id],Report.traffic(t,id)],21,W.BLUE,true)
	for fact in Report.facts(p.area,t,id):W.wrap(col,fact,18)
	_focus_buttons(col,id)

func timeline(offset:=0):
	var col:=page("回合记录",815)
	var list:=W.column(col)
	var limit:int=p.sim.history.size() if p.replay else p.report.no
	for i in range(limit-offset-1,maxi(-1,limit-offset-8),-1):
		var t:Dictionary=p.sim.history[i]
		var btn:=W.button(list,"第 %d 回合     %s     %s     ›"%[i+1,Arena.World.WEATHER[t.weather],Goals.score(p.area,t.after)],overview.bind(i),"soft",59,18)
		W.caption(btn,"第 %d 回合"%(i+1))
	if limit>7:
		var nav:=W.row(col)
		W.button(nav,"更早的回合",timeline.bind(offset+7),"soft").disabled=offset+7>=limit
		W.button(nav,"更近的回合",timeline.bind(offset-7),"soft").disabled=offset==0
	done(col)

func overview(index:int):
	var t:Dictionary=p.sim.history[index]
	var col:=page("第 %d 回合    ·    局势"%t.no)
	var limit:int=p.sim.history.size() if p.replay else p.report.no
	var offset:int=(limit-1-index)/7*7
	p.host.dialog_back=timeline.bind(offset)
	W.wrap(col,Report.situation(p.area,t),20,W.BLUE,true)
	var names:Array=p.area.labels()
	for j in 3:
		var status:String={-2:"双方对峙",-1:"无人驻守",0:"蓝队控制",1:"红队控制"}[t.held[j]]
		W.wrap(col,names[j]+"    "+status+("，在中心得到同伴接应" if j in t.secured else ""),18)
	for j in 5:W.wrap(col,Squad.NAMES[j]+"     "+Report.traffic(t,j)+"       耐久 %d → %d"%[t.before.life[j],t.after.life[j]],17)
	if p.replay:
		var actions:=W.row(col)
		W.button(actions,"回放这一轮",p.play_record.bind(index),"primary")
		W.button(actions,"从这轮试排",p.try_record.bind(index),"orange")
	W.button(col,"返回记录",timeline.bind(offset),"soft")

func compare(actual:Dictionary,trial:Dictionary):
	var col:=page("第 %d 回合   ·   两种安排"%actual.no,880)
	W.wrap(col,"天气、起点和红队下令时的安排相同。只比较这一轮，原来的存档不变。")
	var changes:=[]
	for id in 5:
		if Report.track(actual.paths[id])!=Report.track(trial.paths[id]) or actual.after.life[id]!=trial.after.life[id] or actual.after.cells[id]!=trial.after.cells[id] or actual.after.load[id]!=trial.after.load[id]:changes.append(id)
	var terrain:=Twin.chart(p.area)
	var row:=W.row(col,15)
	for k in 2:
		var t:Dictionary=trial if k else actual
		var group:=W.block(row,"e6f8f0" if k else "eaf2ff",17)
		group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var card:=W.column(group,7)
		var change:=Report.decision(p.area,t.plans[0],actual.plans[0] if k else trial.plans[0])
		W.text(card,("这次的安排" if k else "原来的安排")+change,21,W.SEA if k else W.BLUE,true)
		W.wrap(card,Goals.score(p.area,t.after),18,W.NAVY,true)
		card.add_child(Twin.new(p.area,terrain,t,changes,k==1))
		for id in 5:
			var changed:bool=id in changes
			var line:="%s   %s   耐久 %d"%[Squad.SHORT[id],p.area.coord(t.after.cells[id]),t.after.life[id]]
			if p.area.transport():line+="   货 %d"%t.after.load[id]
			W.wrap(card,line,17,W.SEA if changed else W.FAINT,changed)
		W.wrap(card,"还剩 %d 点计策，发现 %d 辆红车。"%[t.after.stock[0],t.after.seen[0].size()],17)
	W.wrap(col,Report.contrast(p.area,actual,trial,changes),18,W.GOLD,true)
	var actions:=W.row(col)
	W.button(actions,"返回小结" if p.testing_live else "返回回放",p.return_to_record,"soft")
	W.button(actions,"继续试排",p.host.close_dialog,"primary")
	if not p.testing_live and p.area.mode!=Arena.M.FREE and actual.no<p.area.ceiling:
		W.button(actions,"推演到终局",p.project,"orange",53,18,"play")

extends RefCounted
## A report explains changes visible to the blue team. No red destination,
## unobserved HP or future order is used in advice or comparison.
const W=preload("res://features/turns/widgets.gd")
const Orders=preload("res://core/turns/operations/orders.gd")
const Game=Orders.Game
const Goals=Game.Goals
const Squad=Game.Squad
const Arena=Game.Arena
const Field=Arena.Field
const UI=W.UI
const PLAN=["点蓝车，再点地面。试着让一辆车赶到旗心，另一辆留在圈内。","先找粮仓。派车同行，装好粮后再一起返回蓝营。","桥面窄，别让车堵在桥头。让泡泡炮能照顾两条路。","占旗后留下伙伴接应。山顶看得远，爬坡也花时间。","让两辆车分头去取水。留意下雨时变慢的浅滩。","雾里视野短。靠近渡口，或用气球找出红队的动向。"]

static func next_wave(game:Game)->String:
	var a:=game.area
	var next:=Goals.waves(a,game.number()+1,game.level)
	if next.is_empty():return "下轮没有新云，留意还在路上的云团。"
	var parts:=[]
	for j in 3:
		var amount:=next.count(j)
		if amount:parts.append("%s %d"%[a.labels()[j],amount])
	return "下轮新云    "+"    ".join(parts)

static func advice(p)->String:
	var a:Arena=p.area
	var s:Dictionary=p.sim.state
	var o:Orders=p.orders
	var id:=o.selected
	if p.trial:return "红队安排和天气都不变。只改一条指令，看看这一轮哪里会不同。"
	if o.tool!="":return "点地图选位置。按返回可取消，确认回合才会扣计策点。"
	if p.map.highlight==3:
		if not s.life[id]:return "等这辆车修好，再给它规划路线。"
		if s.seen[0].is_empty():return "还没发现红车。用气球观察，或让飞轮车先去探路。"
		var threats:=o.exposure()
		if threats:return "红车若原地不动，停车点在 %d 辆红车射程内。要换路还是掩护？"%threats.size()
		return "停车点避开了已知射程。红车也会移动，记得留条回营路。"
	if a.mode==Arena.M.DEFENSE:
		var risk:int=p.map.fronts.filter(func(w):return w.arrives).size()
		if risk:return "%d 朵云这轮会碰到防线。看红箭头，把车派到路旁拦截。"%risk
		var gates:=[]
		for j in Goals.waves(a,p.sim.number(),p.sim.level):
			if a.labels()[j] not in gates:gates.append(a.labels()[j])
		if not gates.is_empty():return "云团将从"+"、".join(gates)+"过来。每辆车一轮只能拦一朵。"
		return "云团还在路上。查看橙色射程，能覆盖它的下一段路吗？"
	if s.load[3]>0:
		var queue:=Game.Plan.blockers(s,0,o.walks)
		if not queue.is_empty():
			return "%s可能挡住运输车。让它先靠边，%s能早点送到吗？"%[Squad.NAMES[queue.front()],a.goods()]
	if s.load[3]>0 and not s.escorted[0]:
		for role in 5:
			if o.draft.orders[role].stance==Game.Plan.Stance.ESCORT:
				return "%s已接到护送令。让它靠近运输车，中间别隔着山或墙。"%Squad.NAMES[role]
		return "运输车已经装好货。选一辆伙伴车，点「护送」让它跟上。"
	if id<5 and s.life[id] and o.walks[id].path.size()>1:
		for at in o.walks[id].path:
			if at in s.cells.slice(0,5) and at!=s.cells[id] and s.life[s.cells.find(at)]:return "路上有伙伴。能绕开就会让路，窄桥上可能得等等。"
			if int(a.board.tiles[at])%20 in [5,Arena.World.SHALLOW] and p.sim.weather()==3:return "雨天泥地和浅滩更难走。试试经过桥面，停车点会变吗？"
	if a.tab=="campaign":return PLAN[a.index]
	if a.tab=="armor":
		if p.sim.level and s.owners[0]==0:
			return "中央信标变蓝了。看看南北两边，红队会从哪边调车支援？"
		return "集中守住两座信标。双方都在时，站上中心还要有伙伴在圈内。"
	if a.transport():return "运输车一次运两份，其他车运一份。装好货要再走回蓝营。"
	return "点蓝车，再点地图。长按能看地形，拖动移动视角，两指缩放。"

static func beacons(t:Dictionary)->String:
	for side in 2:
		if t.held.count(side)<2:continue
		var sites:="南北两座信标"
		if t.held.count(side)==3:sites="全部三座信标"
		elif t.held[0]==side:sites="中央信标和"+("北信标" if t.held[1]==side else "南信标")
		return "%s同时守住%s，得 1 分。"%["蓝队" if side==0 else "红队",sites]
	return "蓝队守住 %d 座，红队守住 %d 座。这轮都没得分。"%[t.held.count(0),t.held.count(1)]

static func situation(a:Arena,t:Dictionary)->String:
	var s:Dictionary=t.after
	if s.lesson==t.no:return "完成加星任务！"+Goals.lesson(a)
	if a.tab=="armor":return beacons(t)
	if t.delivery:
		for id in t.delivery:
			if id<5:return "%s把 %d 份%s送到了蓝营。"%[Squad.NAMES[id],t.delivery[id],a.goods()]
	if t.pickups:
		for id in t.pickups:
			if id<5:return "%s已装好 %d 份%s，下轮要接应它回营。"%[Squad.NAMES[id],t.pickups[id],a.goods()]
	if a.mode==Arena.M.DEFENSE:
		var missed:int=t.after.score[1]-t.before.score[1]
		if missed:return "漏过 %d 朵云。试试用「换个打法」，把车派到防线外。"%missed
		return "拦下 %d 朵，还有 %d 朵在路上。"%[t.interceptors.size(),s.clouds.size()]
	if not t.secured.is_empty():return a.labels()[t.secured[0]]+"有人站在中心，还有伙伴在圈里接应。"
	for j in 5:
		if t.halts[j]!="":return Squad.NAMES[j]+t.halts[j]+"。"
	if t.held[0]==-2:return a.labels()[0]+"双方还在争夺。试让一辆车到正中，再派一辆接应。"
	var spotted:=0
	for id in s.seen[0]:
		if id not in t.before.seen[0]:spotted+=1
	if spotted:return "新发现 %d 辆红车，留意它们下一轮能到哪儿。"%spotted
	return "沿箭头看走过的路线，黄色表示绕行或被拦停。"

static func _destination(area:Arena,cell:int)->String:
	if cell==area.board.marks[0]:return "回营"
	for j in 3:
		var target:=area.anchor(j,0)
		if area.distance(cell,target)<=area.vicinity[j] and area.direct(cell,target):return area.labels()[j]
	return area.coord(cell)

static func decision(area:Arena,a:Dictionary,b:Dictionary)->String:
	var role:=-1
	for j in 5:
		if a.orders[j]!=b.orders[j]:
			if role>=0:return ""
			role=j
	if role<0:
		if a.art!=b.art:return " · "+Game.Plan.ARTS[a.art]
		return ""
	var own:Dictionary=a.orders[role]
	var other:Dictionary=b.orders[role]
	var name:String=" · "+Squad.SHORT[role]
	if own.stance!=other.stance:return name+Game.Plan.ACTIONS[own.stance]
	if own.to!=other.to:
		var target:=_destination(area,own.to)
		if target==_destination(area,other.to):target=area.coord(own.to)
		return name+"→"+target
	if own.via!=other.via:return name+("直达" if own.via<0 else "经"+area.coord(own.via))
	if own.aim!=other.aim:return name+("自选目标" if own.aim<0 else "盯"+Squad.SHORT[own.aim%5])
	return ""

static func contrast(a:Arena,old:Dictionary,fresh:Dictionary,changed:Array)->String:
	var prior:Dictionary=old.after
	var now:Dictionary=fresh.after
	if old.plans[0]==fresh.plans[0]:return "两次下令一样。回到试排，改一辆车的行动或目的地。"
	if prior.lesson!=now.lesson:
		return ("新办法完成了加星任务，" if now.lesson else "原来的安排能完成加星任务，")+Goals.lesson(a)+"。"
	if a.mode==Arena.M.DEFENSE and prior.score[1]!=now.score[1]:
		return "这轮漏过的云从 %d 朵变成 %d 朵。哪条路的防守变了？"%[prior.score[1]-old.before.score[1],now.score[1]-old.before.score[1]]
	if a.transport() and prior.score[0]!=now.score[0]:
		return "这轮送到的%s从 %d 份变成 %d 份。哪辆车改变了回营路线？"%[a.goods(),prior.score[0]-old.before.score[0],now.score[0]-old.before.score[0]]
	for j in 3:
		if old.held[j]!=fresh.held[j]:
			var labels:={-2:"双方争夺",-1:"无人驻守",0:"蓝队守住",1:"红队守住"}
			return "%s从%s变成%s。看圈里站了哪几辆车。"%[a.labels()[j],labels[old.held[j]],labels[fresh.held[j]]]
	for id in changed:
		var name:String=Squad.NAMES[id]
		if prior.life[id]!=now.life[id]:
			return "%s的耐久从 %d 变成 %d。想想它身边的掩护和对方的射程。" % [name,prior.life[id],now.life[id]]
		if prior.load[id]!=now.load[id]:
			return "%s的载货量从 %d 变成 %d。下一轮，哪辆车能接应它？"%[name,prior.load[id],now.load[id]]
	if prior.seen[0].size()!=now.seen[0].size():
		return "看到的红车从 %d 辆变成 %d 辆。哪处山坡或树林还挡着视线？"%[prior.seen[0].size(),now.seen[0].size()]
	if a.transport() and prior.escorted[0]!=now.escorted[0]:
		return "这轮得分一样，只有%s的运输车得到护送。它们能同时到家吗？"%("新安排" if now.escorted[0] else "原安排") if prior.score==now.score else "一边的运输车得到护送。它们能同时到家吗？"
	if changed:return "看两幅图中加粗的路线。%s换了走法，下轮还能照顾到同伴吗？"%Squad.NAMES[changed.front()]
	if prior.stock[0]!=now.stock[0]:return "位置、耐久和得分一样，剩下的计策点却不同。哪一种更划算？"
	return "这轮的结果相近。试试只改途经点，看看队友会不会互相挡路。"

static func track(path:Array)->Array:
	var cells:=[]
	for cell in path:
		if cells.is_empty() or cells.back()!=cell:cells.append(cell)
	return cells

static func traffic(t:Dictionary,id:int)->String:
	var stops:int=track(t.paths[id]).size()-1
	var task:String=Game.Plan.ACTIONS[t.orders[id].stance]
	var what:="%s   %d 格"%[task,stops]
	if id in t.pickups:what="装货 ×%d"%t.pickups[id]
	elif id in t.delivery:what="送达 ×%d"%t.delivery[id]
	elif id in t.interceptors:what="拦住云团"
	elif t.halts[id]!="":what="途中停下"
	if not t.before.life[id]:what="归队"
	return what

static func panel(p,rail:VBoxContainer):
	var a:Arena=p.area
	var t:Dictionary=p.report
	var finish:bool=p.final_turn()
	var result:Dictionary=p.sim.result()
	var row:=W.row(rail)
	W.text(row,result.title if finish else "回合小结",25,W.NAVY,true)
	row.add_child(UI.spacer())
	W.button(row,"再看一遍",p.rewatch,"soft",46,16,"reset",137)
	if finish and result.won:
		var prizes:=W.row(rail,15)
		W.text(prizes,"★".repeat(result.stars)+"☆".repeat(3-result.stars),25,"db8605",true)
		if p.reward:W.text(prizes,"新配件   ·   "+Arena.KITS[a.index+1],17,W.SEA,true)
	var note:=W.column(W.block(rail,"ecf5ff",10),4)
	W.text(note,Goals.score(a,t.after),19,W.BLUE,true)
	W.wrap(note,situation(a,t),17,W.NAVY,true)
	for id in 5:
		var delta:int=t.after.life[id]-t.before.life[id]
		var change:="耐久 %d"%t.after.life[id] if delta==0 else "耐久 %+d"%delta
		var b:=W.button(rail,"%s    %s     %s  ›"%[Squad.SHORT[id],traffic(t,id),change],p.pages.detail.bind(id),"soft",46,17)
		W.caption(b,Squad.NAMES[id]+"战报")
	W.gap(rail)
	var hint:=W.column(W.block(rail,"fff5df",10),4)
	if finish:
		var pass_:bool=t.after.lesson>0
		W.text(hint,"第 %d 回合完成加星任务"%t.after.lesson if pass_ else "复盘想一想",17,W.GOLD,true)
		W.wrap(hint,Goals.REFLECT[a.index] if a.tab=="campaign" else Goals.lesson(a),17,"765128")
	else:
		W.text(hint,"下轮"+Field.World.WEATHER[a.weather(t.no+1)]+"   ·   计策 %d 点"%t.after.stock[0],17,W.GOLD,true)
		W.wrap(hint,"观察到 %d 辆红车。点上面的车名看它经历了什么。"%t.after.seen[0].size(),16,"775028")
	W.gap(rail)
	row=W.row(rail)
	W.button(row,"回合记录",p.pages.timeline,"soft",49,17,"layers")
	W.button(row,"换个打法",p.experiment,"dark",49,17,"reset")
	if p.replay:
		row=W.row(rail)
		W.button(row,"上一回合",p.play_record.bind(t.no-2),"soft",49,17).disabled=t.no<=1
		if finish:W.button(row,"重新回放",p.play_record,"primary",49,17)
		else:W.button(row,"下一回合",p.advance,"primary",49,17)
		W.button(rail,"退出回放",p.prepare,"dark",51,18)
	elif finish:
		if result.won and p.tab!="battle" and a.index+1<Field.names(p.tab).size():
			W.button(rail,"下一关   "+Field.names(p.tab)[a.index+1],p.next_stage,"orange",53,18,"next")
		row=W.row(rail)
		W.button(row,"再试一次",p.retry,"primary",53,18)
		W.button(row,"回到准备",p.prepare,"soft",53,18)
	else:W.button(rail,"下一回合",p.advance,"orange",58,20,"next")

static func facts(a:Arena,t:Dictionary,id:int)->Array:
	var before:int=t.before.cells[id]
	var after:int=t.after.cells[id]
	var list:=["%s   %s   →   %s   %s"%[a.title(before),a.coord(before),a.title(after),a.coord(after)]]
	if id in t.detours:list.append("前方的队友没走开，沿通路绕行。")
	if t.halts[id]!="":list.append(t.halts[id]+"。")
	if id in t.interceptors:list.append("拦下了一朵云，本轮没有再向红车发射。")
	for shot in t.shots:
		if shot.from!=id:continue
		list.append("警戒成功，拦停一辆红车。" if shot.watch else "视野、射程和道路都合适，发射一次。")
		for hit in t.hits:
			if hit.id==shot.to and hit.cross:list.append("和同伴从两个方向发射，夹角至少 90°，合计多了 2 点冲击。")
	for hit in t.hits:
		if hit.id!=id:continue
		list.append("冲击 %d，登高 +%d，两面夹击 +%d。地形挡 %d，可用护盾 %d，实际损失 %d。"%[hit.power,hit.high,hit.cross,hit.cover,hit.shield,hit.loss])
	if id in t.lost:list.append("耐久用完，回营修理一轮。"+("这批货没能运回。" if t.lost[id] else ""))
	for heal in t.fixes:
		if heal.id==id:list.append("%s，耐久 +%d。"%[heal.why,heal.gain])
	if id in t.delivery:list.append("已经送回 %d 份%s。"%[t.delivery[id],a.goods()])
	if id in t.pickups:list.append("装上 %d 份%s。送回营地才能得分。"%[t.pickups[id],a.goods()])
	if list.size()==1:list.append("没有发生交锋或维修。看看停下的位置和目标还隔多远。")
	return list

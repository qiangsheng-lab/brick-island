extends Control
## Compare two continuations on an identical time and score scale. The
## cursor can be stepped back to the first visible consequence of an order.
const W=preload("res://features/turns/widgets.gd")
const Twin=preload("res://features/turns/operations/comparison_map.gd")
const Report=preload("res://features/turns/operations/report.gd")
const Game=Report.Game
const Goals=Game.Goals
const M=Game.Arena.M
const INK=[Color("1a63c8"),Color("d04732")]
var game:Game
var first:int
var last:int
var focus:int
var peak:int

func _init(run:Game,start:int,end:int,cursor:int,maximum:int):
	game=run
	first=start
	last=end
	focus=mini(cursor,game.history.size()-1)
	peak=maximum
	custom_minimum_size.y=107
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE

func _write(pt:Vector2,title:String):
	draw_string(W.UI.BOLD,pt,title,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("3e5678"))

func _draw():
	var x:=29.
	var dx:=(size.x-x-15.)/maxi(1,last-first)
	var bottom:=size.y-24.
	var dy:=(bottom-11.)/peak
	for v in [0,peak]:
		var y:float=bottom-dy*v
		draw_line(Vector2(x,y),Vector2(size.x-8,y),Color("b6c8d9"),1.)
		_write(Vector2(4,y+5),str(v))
	var mark:=x+dx*(focus-first)
	draw_rect(Rect2(mark-8,4,16,bottom),Color("ffca4995"))
	for r in range(first,last+1):
		var px:=x+dx*(r-first)
		if dx>29 or r in [first,last] or ((r-first)%2==0 and last-r>1):_write(Vector2(px-(9 if r+1>9 else 4),size.y-4),str(r+1))
	for side in [1,0]:
		if side==1 and game.area.mode==M.TRANSPORT:continue
		var line:=PackedVector2Array()
		for r in range(first,game.history.size()):
			var score:int=game.history[r].after.score[side]
			var offset:=-1.8 if side==0 else 1.8
			line.append(Vector2(x+dx*(r-first),bottom-dy*score+offset))
		if line.size()>1:draw_polyline(line,INK[side],3,true)
		for j in line.size():
			draw_circle(line[j],6 if j+first==focus else 3.5,INK[side])
			if j+first==focus:draw_circle(line[j],2.8,Color.WHITE)

static func _description(g:Game,t:Dictionary)->String:
	if g.area.tab=="armor":return Report.beacons(t)
	if g.area.mode==M.DEFENSE:return "蓝线是拦下的云，红线是漏过的云。"
	if g.area.mode==M.TRANSPORT:return "蓝线是修好的桥面段数。"
	if g.area.transport() and t.after.load[3]:
		return "运输车载货 %d 份，%s。"%[t.after.load[3],"本趟得到过护送" if t.after.escorted[0] else "本趟还没有同伴护送"]
	if t.after.lesson==t.no:return "达成加星任务，"+Goals.lesson(g.area)+"。"
	if g.area.transport() and t.after.score[0]>t.before.score[0]:
		var count:=0
		for id in t.delivery:
			if id<5:count+=1
		return "本轮有 %d 辆车送回 %d 份%s。"%[count,t.after.score[0]-t.before.score[0],g.area.goods()]
	return Report.situation(g.area,t)

static func _first_change(cases:Array,start:int,end:int)->int:
	for i in range(start,end+1):
		var a:Dictionary=cases[0].history[mini(i,cases[0].history.size()-1)].after
		var b:Dictionary=cases[1].history[mini(i,cases[1].history.size()-1)].after
		if a.score!=b.score:return i
	return -1

static func show_pair(p,cases:Array,start:int,cursor:=-1):
	var end:=maxi(cases[0].history.size(),cases[1].history.size())-1
	if cursor<0:cursor=end
	var first_change:=_first_change(cases,start,end)
	var col:VBoxContainer=p.pages.page("从第 %d 回合推演到终局"%(start+1),944)
	p.host.dialog_back=p.compare
	var cargo:="、装货后回营" if p.area.transport() else ""
	W.wrap(col,"只在第 %d 回合换指令。之后两边都沿用路线%s，不再手动调车或用计。红队会按各自看到的情况行动。演练不计成绩。"%[start+1,cargo],17)
	var row:=W.row(col,15)
	var terrain:=Twin.chart(p.area)
	var turns:=[]
	var peak:=1
	for g in cases:
		peak=maxi(peak,g.state.score.max())
		turns.append(g.history[mini(cursor,g.history.size()-1)])
	var changes:=[]
	for id in 5:
		if turns[0].after.cells[id]!=turns[1].after.cells[id] or turns[0].after.life[id]!=turns[1].after.life[id] or turns[0].after.load[id]!=turns[1].after.load[id]:changes.append(id)
	for k in 2:
		var g:Game=cases[k]
		var t:Dictionary=turns[k]
		var group:=W.block(row,"e6f8f0" if k else "eaf2ff",14)
		group.size_flags_horizontal=SIZE_EXPAND_FILL
		var card:=W.column(group,5)
		var score:=W.row(card)
		var change:=Report.decision(g.area,g.history[start].plans[0],cases[1-k].history[start].plans[0])
		W.text(score,("新指令" if k else "原指令")+change,19,W.SEA if k else W.BLUE,true)
		score.add_child(W.UI.spacer())
		var done:bool=t.no==g.history.size()
		var result:String=g.result().title if done else "进行中"
		W.text(score,"第 %d 回合   %s"%[t.no,result],18,W.NAVY,true)
		var line:=W.row(card)
		W.text(line,Goals.score(g.area,t.after),19,W.NAVY,true)
		if done and g.result().won:
			line.add_child(W.UI.spacer())
			W.text(line,"★".repeat(g.result().stars),20,W.GOLD,true)
		var map:=Twin.new(g.area,terrain,t,changes,k==1)
		map.custom_minimum_size.y=119
		card.add_child(map)
		card.add_child(new(g,start,end,cursor,peak))
		W.wrap(card,_description(g,t),17,W.FAINT).custom_minimum_size.y=49
	var note:="两种安排每轮得分都相同。比较两边的耐久和行车路线。"
	if first_change>=0:note="第 %d 回合，两个方案的得分第一次不同。哪辆车的路线改变了结果？"%(first_change+1)
	var gap:int=cases[0].history.size()-cases[1].history.size()
	var bonus:int=cases[0].result().stars-cases[1].result().stars
	if gap*bonus>0 and first_change>=0 and cases[0].result().won and cases[1].result().won:
		note="第 %d 回合比分开始不同。%s快 %d 轮，%s多拿 %d 颗星。你想先完成哪个目标？"%[first_change+1,"新安排" if gap>0 else "原安排",absi(gap),"原安排" if gap>0 else "新安排",absi(bonus)]
	elif first_change<0 and bonus:
		note="每轮比分都一样，%s多拿 %d 颗星。找一找是加星任务还是车辆停驶造成的差别。"%["原安排" if bonus>0 else "新安排",absi(bonus)]
	W.wrap(col,note,18,W.GOLD,true)
	var nav:=W.row(col)
	W.button(nav,"上一回合",show_pair.bind(p,cases,start,cursor-1),"soft",50,18).disabled=cursor<=start
	W.button(nav,"第 %d 回合"% (start+1),show_pair.bind(p,cases,start,start),"soft",50,18).disabled=cursor==start
	W.button(nav,"下一回合",show_pair.bind(p,cases,start,cursor+1),"soft",50,18).disabled=cursor>=end
	if end-start>=6 and start<first_change and first_change<end:
		W.button(nav,"首次分差",show_pair.bind(p,cases,start,first_change),"soft",50,18).disabled=cursor==first_change
	W.button(nav,"看终局",show_pair.bind(p,cases,start,end),"soft",50,18).disabled=cursor==end
	var actions:=W.row(col)
	W.button(actions,"回到对比",p.compare,"soft",52,18)
	W.button(actions,"继续试排",p.host.close_dialog,"primary",52,18)

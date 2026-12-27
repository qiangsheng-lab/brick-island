extends RefCounted
## The order dialog pauses the same simulation. Pending orders reserve
## bricks and queue slots but are still reversible until the next tick.
const S=preload("res://core/strategy/strategy_sim.gd")
const R=S.R
const UI=preload("res://shared/ui/ui.gd")
const NOTES={"factory":"生产战车、运输车和自制车辆","tower":"自动拦截射程内的目标","station":"自动修理周围五格内的单位",
	"worker":"采集、建造、抢修","bot":"灵活占点与运货","truck":"自动往返运货","scout":"快速占领补给站",
	"light":"轻巧灵活","medium":"耐久与射程均衡","heavy":"重甲远射，需三格通道"}
var p

func _balance(col):
	var s=p.sim
	var available:int=s.economy.available(s,0,s.logbook.pending)
	var n:=S.Economy.count(s,0,false,true)
	var sites:=S.Economy.count(s,0,true)
	for c in s.logbook.pending:
		if c.team!=0:continue
		if c.action=="train":n+=1
		if c.action=="build":sites+=1
	p._label(col,"可用积木  %d      人口  %d / 16      附属建筑  %d / 8"%[available,n,sites],18,UI.BLUE,true)

func build():
	p.orders.cancel()
	var col=p.pause_dialog("选择建筑")
	_balance(col)
	for name in R.SITES:
		var row=p._strip(col)
		var b=p._button(row,"%s    %d 积木     %d 秒"%[R.NAMES[name],R.COST[name],R.TIME[name]/10],p.orders.build.bind(name),"primary",301,65)
		b.tooltip_text=R.NAMES[name]
		p._label(row,NOTES[name],17)
		if name=="tower" and p.sim.mode==S.Modes.Id.TRANSPORT:b.disabled=true
	p._label(col,"施工需要一名工程队员，优先使用选中的队员。",18)
	p._label(col,"在蓝营附近建造，也能占领补给站，把基地向外延伸。",18)

func produce():
	p.orders.cancel()
	var sources:=[]
	for u in p.sim.units:
		if u.active and u.team==0 and u.design in ["hq","factory"]:sources.append(u)
	if sources.size()==1:
		line(sources[0].id)
		return
	var col=p.pause_dialog("选择生产建筑")
	_balance(col)
	var grid=p._grid(col,2)
	for u in sources:
		var name:String=R.NAMES[u.design]
		if u.design!="hq":name+=" %d"%u.serial
		var status:="施工中" if u.left>0 else "队列 %d / 5"%u.queue.size()
		p._button(grid,name+"  ·  "+status,line.bind(u.id),"soft",267,65).disabled=u.left>0

func line(id:int):
	var u:Dictionary=p.sim.units[id]
	p.orders.choose([id])
	var col=p.pause_dialog(R.NAMES[u.design]+"    ·    生产队列")
	_balance(col)
	var catalogue:Dictionary=p.sim.snap.rosters[0]
	var grid=p._grid(col,2)
	for key in R.options(u.design,catalogue):
		var src:Dictionary=catalogue[key]
		var name:String=src.title.left(11) if key=="custom" else R.NAMES[key]
		var stats:String=NOTES.get(key,"我的作品")
		if R.GUN.has(key):stats+="  ·  射程 %.1f"%R.GUN[key][0]
		var btn=p._button(grid,"%s    %d 积木   %d 秒\n%s"%[name,src.cost,R.TIME[key]/10,stats],_order.bind("train",id,-1,key),"soft",302,75,17)
		btn.tooltip_text="生产"+R.NAMES[key]
	if u.design=="hq":p._label(col,"想要坦克或自制车？先让工程队建一座车辆工厂。",17)
	var waiting=p._strip(col)
	p._label(waiting,"排队中",18,UI.NAVY,true)
	for j in u.queue.size():
		var job:Dictionary=u.queue[j]
		var remove=p._button(waiting,"%s\n%d 秒 ×"%[R.NAMES[job.design],ceili(job.left/10.0)],_order.bind("cancel",id,j,""),"soft",95,64,16)
		remove.tooltip_text="取消第 %d 项并退回积木"%(j+1)
	if u.queue.is_empty():p._label(waiting,"空闲",17,"587592")
	var plans:=[]
	for c in p.sim.logbook.pending:
		if c.ids==[id] and c.action in ["train","cancel"]:
			plans.append(R.NAMES[c.item] if c.action=="train" else "取消第 %d 项"%(c.target+1))
	if not plans.is_empty():p._label(col,"待执行    "+"  ·  ".join(plans),17,UI.BLUE)
	var row=p._strip(col)
	p._button(row,"撤销上条",_undo.bind(id),"soft").disabled=p.sim.logbook.pending.is_empty()
	p._button(row,"设置集结点",_rally)
	p._button(row,"完成安排",p._close_popup,"primary")

func _rally():
	p._close_popup()
	p.orders.target("rally")

func _undo(id:int):
	p.orders.undo()
	line(id)

func _order(verb:String,id:int,index:int,key:String):
	if p.orders.send(verb,index,key,[id]):line(id)

func continue_work(id:int):
	var worker:int=p.orders.builder()
	if worker<0:p.host.toast("暂时没有空闲工程队员")
	else:p.orders.send("repair",id,"",[worker])

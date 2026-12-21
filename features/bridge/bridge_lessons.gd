extends Control
## A separate, stationary load case for the engineering lab. Never edits or
## awards a crossing to the player's actual bridge.
const Session=preload("res://features/bridge/bridge_session.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Diagram=preload("res://features/bridge/bridge_diagram.gd")
const UI=preload("res://shared/ui/ui.gd")
const TABS=["平衡","跨度","桁架","余量","我的桥"]
const TITLES=["谁在托住卡车？","哪里弯得最厉害？","横梁为什么有用？","要留多少余量？"]
const QUESTIONS=[
	"这座桥只有两岸支撑。从桥中央把卡车开向左岸，哪一边要托得更用力？",
	"平直的桥面只靠两岸托住。车停在哪里时，桥面下弯最多？猜完再试试加桥墩。",
	"现在两组 V 形斜撑之间还差一块横梁。补齐后，车压在中央时，底下这排横梁会怎样？",
	"这座桥最高通过载重 13。如果还要临时加装 3，平时装多少才能走完全程？"
]
const CHOICES=[["左岸","右岸"],["靠近桥头","桥中央"],["被压短","被拉长"],["平时装 10","平时装 13"]]
const ANSWER=[0,1,1,0]
const MODES=[0,2,1,2,0]
const VIEWS=["支撑力","拉与压","看弯曲"]
const WHY=[
	"车越靠近左岸，左岸托得越多。就像两人抬箱子，重物靠近谁，谁就更费力。",
	"没有桥墩时，车停在中央最容易压弯桥。加一根桥墩，把 4 格的跨度分成两段，每段只悬空 2 格。",
	"三角形不容易变形。接通底部横梁后，它受拉，桥面受压。它们一起抵抗弯曲，这种结构叫桁架。",
	"刚好能通过，遇到额外重量就可能超载。工程师会给意料之外的情况留出余量。"
]
var page
var lesson:=0
var view:=Session.new()
var diagram:Diagram
var col:VBoxContainer
var tabs:HBoxContainer
var switches:HBoxContainer
var readout:Label
var explain:Label
var detail:Label
var verdict:Label
var answered:=-1
var after:=false
var load_value:int
var own:Array
var ready_deck:=false
var _position:=2.0
var _states:Array
var _comparison:String
var _captions:Array
var _learned:Array
var _probe_x:=0.0

func setup(controller,initial:int):
	page=controller
	var saved=page._notebook.get("learned",[])
	_learned=Session.clean(saved,4,4,[])
	var original=page.run
	ready_deck=original.gap()<0
	own=original.parts.duplicate() if ready_deck else range(original.level.n)
	load_value=original.selected if original.phase=="build" else original.tested
	_probe_x=original.level.n*.5 if original.phase=="build" else clampf(original.frame.x,.5,original.level.n-.5)
	_open(initial)

func _open(index:int):
	lesson=index
	answered=-1
	after=lesson==4 and ready_deck
	var id:int=page.run.index if lesson==4 else (1 if lesson==2 else 0)
	view=Session.new()
	view.setup(id)
	view.phase="inspect"
	var n:int=view.level.n
	var deck:=range(n)
	var strong:=Rules.solution(view.level)
	match lesson:
		0:
			_states=[[deck,3,n*.5],[deck,3,1.0]]
			_captions=["停在中央","移向左岸"]
		1:
			_states=[[deck,5,n*.5],[strong,5,n*.5]]
			_captions=["只有桥面","加桥墩"]
		2:
			var loose:=strong.duplicate()
			loose.erase(3*n+2)
			_states=[[loose,4,n*.5],[strong,4,n*.5]]
			_captions=["横梁断开","连成桁架"]
		3:
			_states=[[strong,13,1.0],[strong,16,1.0]]
			_captions=["10 加 3","13 加 3"]
		4:
			_states=[[deck,load_value,_probe_x],[own,load_value,_probe_x]]
			_captions=["纯桥面","我的桥" if ready_deck else "临时桥面"]
	if lesson<4:_comparison=_compare()
	_select_state()
	rebuild()

func _select_state():
	var state:Array=_states[int(after)]
	view.parts=state[0]
	view.tested=load_value if lesson==4 else state[1]
	_position=state[2]
	_analyze()

func _analyze():
	view.frame=Rules.analyze(view.level,view.parts,view.tested,_position)

func _sag(f:Dictionary)->float:
	var limit:=0.0
	for i in view.level.n+1:limit=maxf(limit,absf(f.dy[i]))
	return limit

func _scale_range()->float:
	# Compare both designs with the same vertical magnification, even when
	# the load moves. Every wheel crossing is included in the envelope.
	var peak:=0.0
	for state in _states:
		var weight:int=load_value if lesson==4 else state[1]
		var frames:Array=Rules.scan(view.level,state[0],weight).frames
		for f in frames:
			for d in f.dy:peak=maxf(peak,absf(d))
	return peak

func _compare()->String:
	# The comparison stays tied to the two controlled cases while the
	# child moves the real-time probe to explore other positions.
	var pairs:=[]
	for s in _states:
		if lesson==3:
			pairs.append(Rules.scan(view.level,s[0],s[1]))
		else:
			pairs.append(Rules.analyze(view.level,s[0],s[1],s[2]))
	var a:Dictionary=pairs[0]
	var b:Dictionary=pairs[1]
	match lesson:
		0:return "左岸托力    中央 %.2f   移左后 %.2f"%[a.reactions[0],b.reactions[0]]
		1:return "车在中央，最大弯曲减少了 %.0f%%"%[(1.0-_sag(b)/_sag(a))*100]
		2:return "接好后，有效积木从 %d 块增至 %d 块"%[a.effective,b.effective]
		_:return "全程峰值    载重 13 为 %.0f%%，16 为 %.0f%%"%[a.peak*100,b.peak*100]

func rebuild():
	var mode:int=diagram.mode if is_instance_valid(diagram) and diagram.run==view else MODES[lesson]
	page.host._clear(self)
	var area:Vector2=page.area
	position=(page.size-area)*.5
	size=area
	var top:HBoxContainer=page._row(self,14)
	UI.place(top,22,15,area.x-44,62)
	var back:Button=page._btn(top,"返回造桥",page._close_lab,"white","back",55)
	back.custom_minimum_size.x=146
	back.size_flags_horizontal=SIZE_SHRINK_CENTER
	top.add_child(UI.label("工程实验室",30,UI.NAVY,true))
	var notes:Button=page._btn(top,"工程笔记",_notes,"white","help",55,18)
	notes.size_flags_horizontal=SIZE_SHRINK_CENTER
	notes.custom_minimum_size.x=134
	top.add_child(UI.spacer())
	tabs=UI.hbox(8)
	top.add_child(tabs)
	_tabs()
	var box:=UI.panel("ffffff",5,15)
	add_child(box)
	UI.place(box,22,93,area.x-470,area.y-214)
	diagram=Diagram.new()
	box.add_child(diagram)
	diagram.mode=mode
	diagram.range_dy=_scale_range()
	diagram.setup(view)
	diagram.moved.connect(_move)
	var right:=UI.panel("ffffff",19,25)
	add_child(right)
	UI.place(right,area.x-427,93,405,area.y-115)
	col=UI.vbox(10)
	right.add_child(col)
	var footer:=UI.panel("ffffff",13,20)
	add_child(footer)
	UI.place(footer,22,area.y-104,area.x-470,82)
	switches=UI.hbox(9)
	footer.add_child(switches)
	_switch(mode)
	_panel()

func _tabs():
	page.host._clear(tabs)
	for i in TABS.size():
		var text:String=("%d   "%(i+1) if i<4 else "")+TABS[i]
		var icon:="star" if i in _learned else ("build" if i==4 else "")
		var b:Button=page._btn(tabs,text,_open.bind(i),"primary" if lesson==i else "white",icon,55)
		b.custom_minimum_size.x=140

func _switch(mode:int):
	diagram.mode=mode
	diagram.refresh()
	page.host._clear(switches)
	switches.add_child(UI.label("  拖动卡车做实验   ",19,UI.NAVY,true))
	for i in VIEWS.size():
		page._btn(switches,VIEWS[i],_switch.bind(i),"primary" if i==mode else "soft")
	page._btn(switches,"移到中央",_move.bind(view.level.n*.5),"white","reset")
	if is_instance_valid(readout) and readout.is_inside_tree():_live()

func _move(x:float):
	_position=clampf(x,.5,view.level.n-.5)
	_analyze()
	diagram.refresh()
	_live()

func _answer(i:int):
	answered=i
	if lesson not in _learned:
		_learned.append(lesson)
		page._notebook.learned=_learned.duplicate()
		page._save()
		_tabs()
	page.host.click(1.38 if i==ANSWER[lesson] else 1.05)
	_show(true)

func _show(value:bool):
	var previous:=_position
	after=value
	_select_state()
	if lesson==4:
		_position=previous
		_analyze()
	if lesson<4:_switch(MODES[lesson])
	diagram.refresh()
	_panel()

func _panel():
	page.host._clear(col)
	if lesson==4:_own_panel()
	else:_lesson_panel()
	_live()

func _lesson_panel():
	col.add_child(UI.label(TITLES[lesson],25,UI.NAVY,true))
	var card:VBoxContainer=page._card(col,"eaf3ff")
	if answered<0:
		page._text(card,"先猜一猜",20,"245da7",true)
		page._text(card,QUESTIONS[lesson],19,"384f6e")
		var row:HBoxContainer=page._row(col)
		for i in 2:page._btn(row,CHOICES[lesson][i],_answer.bind(i),"primary","",60,20)
	else:
		var first:bool=answered==ANSWER[lesson]
		var feedback:String="猜对了！" if first else "一起验证"
		page._text(card,feedback+"    "+CHOICES[lesson][ANSWER[lesson]],20,"136f61",true)
		page._text(card,WHY[lesson],18,"334d6a")
		page._text(col,_comparison,18,"1c538b",true)
		var row:HBoxContainer=page._row(col)
		page._btn(row,"看原来",_show.bind(false),"soft" if after else "primary")
		page._btn(row,"看变化",_show.bind(true),"primary" if after else "soft")
	page._gap(col)
	_meter()
	page._gap(col)
	if answered<0:
		page._text(col,"选一个答案就能看对比。可以反复尝试，实验不会改变造桥成绩。",17,"5d718d")
	else:
		page._btn(col,"下个实验" if lesson<3 else "研究我的桥",_open.bind(lesson+1),"orange","next",57,20)

func _own_panel():
	col.add_child(UI.label("研究我的桥",25,UI.NAVY,true))
	var msg:="在相同车重和车位下，对比你的设计和纯桥面的弯曲。"
	if not ready_deck:msg="草稿里还有缺口。这里先用完整的临时桥面做实验，原稿保持不变。"
	elif own.size()==view.level.n:msg="现在只有桥面。回去加好支撑，再来对比同样载重下的弯曲。"
	page._text(col,msg,18)
	var row:HBoxContainer=page._row(col)
	page._btn(row,"纯桥面",_show.bind(false),"soft" if after else "primary")
	var b:Button=page._btn(row,"我的设计",_show.bind(true),"primary" if after and ready_deck else "soft")
	b.disabled=not ready_deck
	var mass:HBoxContainer=page._row(col)
	var lower:Button=page._btn(mass,"",_load.bind(-1),"soft","minus")
	lower.disabled=load_value==1
	mass.add_child(UI.label("    载重 %d    "%load_value,22,UI.NAVY,true))
	var upper:Button=page._btn(mass,"",_load.bind(1),"soft","plus")
	upper.disabled=load_value==Session.MAX_LOAD
	verdict=page._text(col,"",18,"1d5094",true)
	page._gap(col)
	_meter()
	page._gap(col)
	page._btn(col,"继续造桥",page._close_lab,"primary","back",55)

func _load(delta:int):
	load_value=clampi(load_value+delta,1,Session.MAX_LOAD)
	view.tested=load_value
	_analyze()
	diagram.range_dy=_scale_range()
	diagram.refresh()
	_panel()

func _meter():
	var box:VBoxContainer=page._card(col,"e8f8f3")
	detail=page._text(box,"",18,"117267",true)
	readout=page._text(box,"",20,"193c57",true)
	explain=page._text(box,"",17,"355965")

func _live():
	var f:Dictionary=view.frame
	var label:String=_captions[int(after)]
	if lesson==0:label="移动试验"
	detail.text="%s    ·    车在第 %.2f 格"%[label,_position]
	if lesson==4:
		var a:=Rules.analyze(view.level,_states[0][0],load_value,_position)
		var b:=Rules.analyze(view.level,own,load_value,_position)
		verdict.text="最大弯曲    纯桥面 %.4f 格"%_sag(a)
		if ready_deck:verdict.text+="\n我的设计 %.4f 格    ·    有效 %d 块"%[_sag(b),b.effective]
	match diagram.mode:
		0:
			var total:=0.0
			var anchor:=false
			for v in f.reactions:
				total+=v
				if v<-.005:anchor=true
			readout.text="支撑力合计 %.2f  =  总重 %.2f"%[total,f.weights.reduce(func(a,b):return a+b,0.0)]
			explain.text="支点有固定扣。负值表示扣子往下拉住桥，防止翘起。向上和向下的力仍然平衡。" if anchor else "总重包含车重和桥的自重。支点向上托住桥，让它保持平衡。试着把车开到另一边。"
		1:
			var stretch:=maxf(0,f.axial.max())
			var squeeze:=absf(minf(0,f.axial.min()))
			readout.text="最大拉力 %.2f    最大压力 %.2f"%[stretch,squeeze]
			if maxf(stretch,squeeze)<.005:explain.text="现在几乎没有沿积木方向的拉压。桥面还会弯曲，点「看弯曲」观察它。"
			else:explain.text="沿着积木方向，两头向外拉会使它变长，向内挤会使它变短。轻点别处，看看颜色怎么变。"
		2:
			var moment:=maxf(f.moments.max(),-f.moments.min())
			readout.text="最大弯矩 %.2f    已用 %.0f%%"%[moment,f.peak*100]
			explain.text="弯矩越大，力让桥弯曲的作用越强。百分比表示最吃力的部位离极限有多近，超过 100% 就超限。"

func _notes():
	var box:VBoxContainer=page.host.popup("工程笔记    ·    用眼前这座桥算一算",825)
	var f:Dictionary=view.frame
	var down:=0.0
	var up:=0.0
	var bridge:=0.0
	for i in view.level.n+1:
		down+=i*f.weights[i]
		up+=i*f.reactions[i]
		bridge+=f.weights[i]
	bridge-=view.tested
	for item in [
		["为什么桥没有往下掉？","卡车重 %d，桥上积木自重约 %.2f。各个支点合起来提供 %.2f 的支撑力。上托算正，下拉算负，合力刚好和重量抵消。"%[view.tested,bridge,bridge+view.tested]],
		["为什么桥没有像跷跷板一样翻转？","力矩 = 力 × 力臂。力臂是支点到力的作用线的垂直距离。以左岸为支点，车和桥向下压的总力矩为 %.2f，各支撑力合起来反向转动的力矩也是 %.2f。试着移动车再来算。"%[down,up]],
		["积木怎样把重量传到岸上？","车轮压桥面，桥面把力传给支点。接成三角形的杆件可以靠拉伸和压缩分担载荷。弯矩让桥面发生弯曲，桥面偏离原位的距离叫挠度。"],
		["工程师为什么要反复试车？","车位一变，最吃力的位置也会变。要检查整条路线，还要留出余量。这里使用游戏单位，按车停稳时计算，省略冲击和磨损，不能用于真实造桥。"]
	]:
		var c:VBoxContainer=page._card(box,"eef5ff",12)
		page._text(c,item[0],20,UI.NAVY,true)
		page._text(c,item[1],17)
	page._btn(box,"回去做实验",page.host.close_dialog,"primary")

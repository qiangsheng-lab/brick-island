extends RefCounted
## A first look at the four lab topics. These small, controlled examples
## never access the player's draft, history, scores or notebook.
const UI=preload("res://shared/ui/ui.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Session=preload("res://features/bridge/bridge_session.gd")
const TOPICS=["谁在托车","桥面弯曲","拉力和压力","承重余量"]
const QUESTIONS=["车靠左时，谁更费力？","桥墩怎样帮忙？","为什么要连上横梁？","刚好能过就够了吗？"]
const PAIRS=[["车停中央","车靠左岸"],["只有桥面","加一根桥墩"],["横梁断开","接好横梁"],["载重 10","再加 4"]]

static func example(topic:int,changed:bool)->Session:
	var view:=Session.new()
	view.setup(1 if topic==2 else 0)
	view.phase="inspect"
	view.tested=view.level.target
	view.parts=range(view.level.n)
	if topic>1 or (topic==1 and changed):view.parts=Rules.solution(view.level)
	# Leave just the centre tie out of the six-panel truss.
	if topic==2 and not changed:view.parts.erase(3*view.level.n+2)
	if topic==3:
		view.tested=14 if changed else 10
		view.frame=Rules.scan(view.level,view.parts,view.tested)
	else:
		var x:float=1.0 if topic==0 and changed else view.level.n*.5
		view.frame=Rules.analyze(view.level,view.parts,view.tested,x)
	return view

static func _words(topic:int,changed:bool,view:Session)->Array:
	var f:=view.frame
	match topic:
		0:
			var total:float=f.reactions[0]+f.reactions[view.level.n]
			return [
				"车轮往下压桥面，桥面把力传到两岸。两岸像两只手，合力往上托。",
				"车重 %d  ＋  桥重 %.2f"%[view.tested,f.dead_load],
				"两岸一共托住 %.2f"%total,
				"车移到左边，左岸托得更多。就像两人抬箱子，重物靠近谁，谁就更费力。" if changed else "两边托得一样多。点「车靠左岸」，看哪边的绿色箭头变长。"]
		1:
			var sag:float=f.dy.slice(0,view.level.n+1).max()
			return [
				"托住桥的地方叫支点。相邻支点之间的距离叫跨度。桥面弯曲后，离原来位置的距离叫挠度。",
				"两段跨度各 2 格" if changed else "一段跨度有 4 格",
				"最大挠度 %.4f 格"%sag,
				"车还是一样重。桥墩在中间托了一把，每段悬空的距离短了，桥面就不容易弯。" if changed else "蓝色虚线是原来的桥面。试试加一根桥墩，看看桥面离虚线还有多远。"]
		2:
			return [
				"三角形的三条边长度不变，形状就固定了。用横梁把斜撑和桥面围成的三角形连起来，就组成了桁架。",
				"有效积木 %d / %d 块"%[f.effective,view.parts.size()],
				"底部横梁拉力 %.2f"%absf(f.axial[3*view.level.n+1]),
				"接通了！蓝色积木两头向外拉，橙色积木两头向内挤。它们一起出力，桥面就不容易弯。" if changed else "两个三角形之间缺了一块。现在只有桥面在撑着车。接上横梁，看哪些积木开始出力。"]
		_:
			return [
				"卡车开过桥时，积木出力的大小也在变。图里是全程最吃力的一刻，箭头指着最吃力的那块。",
				"全程最高用到 %.1f%%"%(100*f.peak),
				("还剩 %.1f%% 的余量" if f.ok else "超出上限 %.1f%%")%absf(100-100*f.peak),
				"超过 100% 就不能通过。工程师会留出一些余量，给意外增加的重量做准备。" if changed else "游戏里，100% 是承重上限。离上限还差的那一段就叫余量。再加 4 试试看。"]

static func open(page,topic:=0,changed:=false):
	var root:VBoxContainer=page.host.popup("造桥原理",1056)
	var tabs:=UI.hbox(10)
	root.add_child(tabs)
	for i in TOPICS.size():
		page._btn(tabs,"%d   %s"%[i+1,TOPICS[i]],open.bind(page,i),"primary" if i==topic else "soft")
	var body:=UI.hbox(22)
	root.add_child(body)
	var left:=UI.vbox(12)
	body.add_child(left)
	var pic:=Picture.new()
	pic.topic=topic
	pic.custom_minimum_size=Vector2(612,360)
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	left.add_child(pic)
	var view:=example(topic,changed)
	pic.setup(view)
	var choices:=UI.hbox(10)
	left.add_child(choices)
	for i in 2:
		page._btn(choices,PAIRS[topic][i],open.bind(page,topic,bool(i)),"dark" if i==int(changed) else "soft")
	var right:=UI.vbox(12)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var words:=_words(topic,changed,view)
	page._text(right,QUESTIONS[topic],25,UI.NAVY,true)
	page._text(right,words[0],20)
	var result:VBoxContainer=page._card(right,"e6f8f2" if view.frame.ok else "fff2e3",16)
	var ink:="0c7265" if view.frame.ok else "af4a0a"
	page._text(result,words[1],20,ink)
	page._text(result,words[2],23,ink,true)
	page._text(right,words[3],20,"24446e")
	var foot:=UI.hbox(12)
	root.add_child(foot)
	var note:="上下的力平衡了，桥面也可能被压坏。" if topic==0 else "点图下的按钮做对比。"
	foot.add_child(UI.label(note+"图中读数使用游戏单位。",17,"5a718a"))
	foot.add_child(UI.spacer())
	if topic<3:
		var next:Button=page._btn(foot,"下一页",open.bind(page,topic+1),"soft","next")
		next.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		next.custom_minimum_size.x=146
	var experiment:Button=page._btn(foot,"动手实验",Callable(page,"_open_lesson").bind(topic),"orange","lab")
	experiment.custom_minimum_size.x=174
	experiment.size_flags_horizontal=Control.SIZE_SHRINK_CENTER

class Picture extends "res://features/bridge/bridge_board.gd":
	const PULL:="126cd1"
	const PUSH:="d9550a"
	var topic:int

	func _paint(i:int)->Color:
		if topic==2:
			var force:float=run.frame.axial[i]
			return Color("98adbf" if absf(force)<.0001 else (PULL if force>0 else PUSH))
		if topic==3 and i==run.frame.weak:return Color("14a67f" if run.frame.ok else "e63a4c")
		return Color(TINT[run.slots[i].kind])

	func _deflection(i:int)->float:
		# Only the span page illustrates displacement, at the same 7:1
		# magnification relative to a horizontal grid cell in both states.
		return run.frame.dy[i]*7*size.x*.74/run.level.n/(.225*size.y) if topic==1 and size.y>0 else 0.0

	func _tag(p:Vector2,s:String,ink:=UI.NAVY,px:=18):
		var width:=UI.BOLD.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		_card(p,width+24,36)
		_label(s,p,px,ink)

	func _weight():
		for i in [0,run.level.n]:
			var value:float=run.frame.reactions[i]
			var edge:=_world(Vector2(i,0))+Vector2.DOWN*19
			var start:=edge+Vector2.DOWN*value*23
			_arrow(start+Vector2.DOWN*2,edge-Vector2.DOWN*4,Color.WHITE,14)
			_arrow(start,edge,Color(UP),10)
			_tag(Vector2(edge.x,size.y-42),("左岸 " if i==0 else "右岸 ")+"%.2f"%value,UP)
		for dx in [-Rules.AXLE_OFFSET,Rules.AXLE_OFFSET]:
			var start:=_world(Vector2(run.frame.x+dx,0))+Vector2.DOWN*17
			_arrow(start,start+Vector2.DOWN*run.tested*.5*23,Color(PRESS),10)
		_tag(Vector2(truck.position.x,size.y*.71),"前后轮各压 %.2f"%(run.tested*.5),PRESS)
		_tag(Vector2(size.x-217,32),"紫色向下压",PRESS)
		_tag(Vector2(size.x-87,32),"绿色向上托",UP)

	func _span():
		var a:=_world(Vector2.ZERO)
		var b:=_world(Vector2(4,0))
		draw_dashed_line(a,b,Color.WHITE,6,8)
		draw_dashed_line(a,b,Color("225aaa"),3,8)
		var count:=2 if run.parts.size()>4 else 1
		for i in count:
			var left:=a.lerp(b,float(i)/count)
			var right:=a.lerp(b,float(i+1)/count)
			var y:=size.y-42.0
			for p in [left,right]:
				draw_dashed_line(p+Vector2.DOWN*22,Vector2(p.x,y+13),Color.WHITE,3,7)
			var center:=Vector2((left.x+right.x)*.5,y)
			_arrow(center,Vector2(left.x+2,y),Color(UI.NAVY),6)
			_arrow(center,Vector2(right.x-2,y),Color(UI.NAVY),6)
			_tag(center,"%d 格"%(4/count))
		_tag(Vector2(size.x-95,32),"弯曲放大 7 倍","4059ac")

	func _rods():
		var connected:=false
		for i in run.parts:
			var force:float=run.frame.axial[i]
			if absf(force)<.0001:continue
			connected=true
			var s:Dictionary=run.slots[i]
			var a:=_world(s.a)
			var b:=_world(s.b)
			for sign_ in [-1,1]:
				var axis:Vector2=a.direction_to(b)*sign_
				var start:=a.lerp(b,.5)+axis*4+Vector2.DOWN*(5 if s.kind=="deck" else 0)
				var end:=start+axis*20
				_arrow(start if force>0 else end,end if force>0 else start,Color.WHITE,5)
		if not connected:
			_guide(3*run.level.n+2)
			_tag(Vector2(size.x*.5,size.y-51),"横梁还没接通")
		else:
			_tag(size*Vector2(.31,.86),"向外拉长",PULL)
			_tag(size*Vector2(.69,.86),"向内压短",PUSH)

	func _reserve():
		var color:="078359" if run.frame.ok else "c9233a"
		var peak:float=run.frame.peak
		var at:=slot_center(run.frame.weak)
		_arrow(at+Vector2.DOWN*59,at+Vector2.DOWN*17,Color(color),9)
		var bar:=Rect2(30,size.y-47,size.x-60,19)
		var limit:=bar.size.x/1.2
		draw_style_box(UI.box("ffffff",9),bar.grow(4))
		draw_style_box(UI.box("e1e8ef",8),bar)
		draw_style_box(UI.box(color,8),Rect2(bar.position,Vector2(peak*limit,bar.size.y)))
		var p:=bar.position+Vector2.RIGHT*limit
		draw_line(p-Vector2.DOWN*8,p+Vector2.DOWN*29,Color(UI.NAVY),4)
		_tag(p-Vector2.DOWN*34,"上限 100%")
		_tag(bar.position+Vector2(79,-34),"峰值 %.1f%%"%(peak*100),color)

	func _draw():
		if not run or size.y<=0:return
		super._draw()
		_tag(Vector2(67,32),"车重 %d"%run.tested)
		if not run.frame.ok:_tag(Vector2(184,32),"此处超载","ad450a")
		match topic:
			0:_weight()
			1:_span()
			2:_rods()
			3:_reserve()

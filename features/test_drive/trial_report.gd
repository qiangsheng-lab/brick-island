extends RefCounted
## A short notebook that always draws the actual course under the car.
const UI=preload("res://shared/ui/ui.gd")
const Track=preload("res://features/test_drive/lab_track.gd")
const Book=preload("res://core/physics/trial_book.gd")
const Result=Book.Outcome
const TITLES=["到达终点","打滑","电机吃力","偏离跑道","到达时限"]
const FACTORS={"scene":"场景","lane":"路面","grade":"坡度","payload":"载荷"}

static func show(host,book:Book,retry:Callable):
	var page:VBoxContainer=host.popup("试车小实验",944)
	var cards:=UI.hbox(14)
	page.add_child(cards)
	for i in book.samples.size():
		_card(cards,book.samples[i],i==book.samples.size()-1)
	page.add_child(UI.label(_outcome(book),20,UI.NAVY,true))
	var sample:Dictionary=book.samples.back()
	_meters(page,sample)
	var next:=book.experiment()
	var row:=UI.hbox(16)
	page.add_child(row)
	var back:=UI.btn("返回试车场",host.close_dialog,"soft")
	back.custom_minimum_size=Vector2(181,58)
	row.add_child(back)
	row.add_child(UI.spacer())
	var question:="能顺利到达终点吗？" if sample.result!=Result.FINISH else "这次会更快吗？"
	row.add_child(UI.label("猜一猜，"+question,18,"4e6683"))
	var go:=UI.action("play",retry.bind(next),_action(next),"primary",20,19)
	go.custom_minimum_size=Vector2(263,58)
	row.add_child(go)

static func _action(change:Dictionary)->String:
	if change.has("lane"):return "只换成"+Track.LANES[change.lane]+"再试"
	if change.has("grade"):return "只把坡调平再试"
	if change.has("payload"):return "只卸下货物再试" if not change.payload else "只加 5 kg 再试"
	return "保持直行再试"

static func _outcome(book:Book)->String:
	var diff:=book.comparison()
	match diff.kind:
		"first":return "先记下这次结果。下一次只改一个条件，看看有什么不同。"
		"steered":return "转向会改变行驶路线。连续两次不转弯，才容易比出差别。"
		"mixed":return "有好几个条件变了，没法判断是哪一项起了作用。试着只改一个。"
	var intro:String="条件一样，" if diff.kind=="repeat" else "只改了"+FACTORS[diff.key]+"，"
	if diff.has("seconds"):
		var delta:float=diff.seconds
		if absf(delta)<.05:return intro+"两次到达终点的时间差不多。"
		return intro+("这次快了 %.1f 秒。" % delta if delta>0 else "这次慢了 %.1f 秒。" % -delta)
	if book.samples[1].result==Result.FINISH:return intro+"上次没到终点，这次成功了！"
	return intro+"先看看车停在了哪里。两次都跑完全程才能比用时。"

static func _card(row:HBoxContainer,s:Dictionary,current:bool):
	var card:=UI.panel("eaf4ff" if current else "f2f5f9",17,19)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var box:=UI.vbox(7)
	card.add_child(box)
	row.add_child(card)
	var line:=UI.hbox(14)
	box.add_child(line)
	line.add_child(UI.label("这一次" if current else "上一次",20,UI.BLUE if current else "506989",true))
	line.add_child(UI.spacer())
	var done:bool=s.result==Result.FINISH
	var label:="到达终点   %.1f 秒"%s.elapsed if done else "%s   ·   %.0f 格"%[TITLES[s.result],clampf(s.distance,0,Track.END)]
	line.add_child(UI.label(label,20,"08765e" if done else "a74612",true))
	var route:=Control.new()
	route.custom_minimum_size.y=83
	route.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(route)
	route.draw.connect(_route.bind(route,s))
	var conditions:="%s   ·   %s   ·   %d°   ·   载荷 %d kg"%[Track.SCENES[s.scene],Track.LANES[s.lane],s.grade,s.payload]
	box.add_child(UI.label(conditions,17,"324e6a"))

static func _route(canvas:Control,s:Dictionary):
	var path:=PackedVector2Array()
	var end:=clampf(s.distance,0,Track.END)
	var width:=canvas.size.x-28
	for i in Track.END+1:
		path.append(Vector2(12+width*i/Track.END,canvas.size.y-15-Track.height_at(i,s.grade,s.scene)*1.95))
	var fill:=path.duplicate()
	for x in [path[-1].x,path[0].x]:fill.append(Vector2(x,canvas.size.y-4))
	canvas.draw_colored_polygon(fill,Color("cde2fa"))
	canvas.draw_polyline(path,Color("94afd1"),4,true)
	var finish:=path[-1]
	canvas.draw_line(finish,finish-Vector2(0,32),Color("405b80"),2,true)
	canvas.draw_colored_polygon(PackedVector2Array([finish-Vector2(0,32),finish+Vector2(14,-26),finish-Vector2(0,20)]),Color("ff8437"))
	var color:=Color("108770" if s.result==Result.FINISH else "db5b17")
	var part:=path.slice(0,floori(end)+1)
	var at:=path[floori(end)].lerp(path[ceili(end)],end-floorf(end))
	if end>floorf(end):part.append(at)
	if part.size()>1:canvas.draw_polyline(part,color,5,true)
	canvas.draw_circle(at,10,Color.WHITE,true,-1,true)
	canvas.draw_circle(at,7,color,true,-1,true)

static func _meters(page:VBoxContainer,s:Dictionary):
	var panel:=UI.panel("f2f7fc",17,17)
	page.add_child(panel)
	var box:=UI.vbox(9)
	panel.add_child(box)
	var row:=UI.hbox(15)
	box.add_child(row)
	row.add_child(UI.label("这次爬坡靠什么？",20,UI.NAVY,true))
	row.add_child(UI.spacer())
	row.add_child(UI.label("驱动和抓地力都要够用    ·    游戏中的相对大小",16,"506989"))
	var top:=maxf(.01,maxf(s.power,maxf(s.grip,s.need)))
	for spec in [["驱动能力",s.power,"2867f6"],["路面抓地力",s.grip,"0a9f82"],["途中最大阻力",s.need,"f39129"]]:
		var line:=UI.hbox(12)
		box.add_child(line)
		var text:=UI.label(spec[0],17,UI.NAVY,true)
		text.custom_minimum_size.x=122
		line.add_child(text)
		var bar:=ProgressBar.new()
		bar.custom_minimum_size.y=17
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.show_percentage=false
		bar.max_value=1.
		bar.step=0
		bar.value=spec[1]/top
		bar.accessibility_name=spec[0]
		bar.add_theme_stylebox_override("background",UI.box("dce6f3",9))
		bar.add_theme_stylebox_override("fill",UI.box(spec[2],9))
		line.add_child(bar)
		var status:="参照" if spec[0]=="途中最大阻力" else ("够用" if spec[1]>=s.need else "偏低")
		line.add_child(UI.label(status,17,"a74612" if status=="偏低" else "425c7a",true))
	box.add_child(UI.label(_reason(s),18,"2b4c70"))

static func _reason(s:Dictionary)->String:
	match s.result:
		Result.SLIP:return "车轮在转，车却停住了。抓地力不够，试着换路面或把坡调平。"
		Result.STALL:return "车轮推不动了。卸货或把坡调平，都能让电机轻松一些。"
		Result.OUTSIDE:return "车开出了跑道。先不按转向键，看看它能直行多远。"
		Result.TIME_LIMIT:return "试车时间用完了。先在平路上试试，再去工坊检查传动。"
	if s.need>minf(s.grip,s.power):return "有一小段阻力很大，车靠之前的速度冲了过去。"
	return "上坡越陡，阻力越大。同一辆车装得越重，爬坡就越吃力。"

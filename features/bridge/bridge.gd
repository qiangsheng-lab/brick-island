extends Control
## A profile owns its practice notebook. Both contestants get fresh, private
## copies of the starter design. Only practice play writes to the notebook.
const UI=preload("res://shared/ui/ui.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Session=preload("res://features/bridge/bridge_session.gd")
const Board=preload("res://features/bridge/bridge_board.gd")
const Forces=preload("res://features/bridge/bridge_forces.gd")
const Primer=preload("res://features/bridge/bridge_primer.gd")
const CONCEPTS={
	"deck":"桥面接住车轮的压力，再把力传给桥墩和两岸。跨得越远，通常越容易弯。",
	"pier":"桥墩从下面托住桥面，把长跨度分成几段短跨度，桥面就不容易弯。",
	"brace":"两根斜撑组成 V 形。把两组 V 的底端连好，斜撑就能靠拉和压分担力。",
	"beam":"横梁要连续接通两组 V 的底端。中间缺一块，这条传力路线就断了。"
}
const LABELS={"":"全部","deck":"桥面","brace":"斜撑","beam":"横梁","pier":"桥墩"}
var host
var run:=Session.new()
var sounds:=preload("res://shared/audio/vehicle_audio.gd").new()
var board:Board
var lab:Control
var stage:Control
var area:=Vector2(1440,812)
var side:VBoxContainer
var tools:HBoxContainer
var filters:HBoxContainer
var banner:Label
var status:Label
var capacity:Label
var _primer_button:Button
var _analysis_button:Button
var _level_button:Button
var _practice_buttons:Array[Button]=[]
var _in_round:=false
var force_reading:Label
var critical:Label
var trial_label:Label
var trial_text:Label
var gauge:ProgressBar
var handoff:=false
var duel:=0
var scores:=[]
var winner:=0
var _notebook:Dictionary
var _undo:Button
var _redo:Button
var _clear:Button

func setup(controller):
	host=controller
	add_child(sounds)
	var count:=Rules.levels().size()
	if count==0:
		_text(self,"造桥关卡数据无法读取，请返回主页。")
		return
	_notebook=host.progress("bridges")
	resized.connect(_resize)
	area=size.clamp(Vector2(1440,812),Vector2(1730,1000))
	_level(Session.number(_notebook.get("last"),0,count-1,0))

func _save():
	if duel!=0:return
	_notebook.last=run.index
	_notebook[str(run.index)]=run.save_data()
	host.save_progress("bridges",_notebook)

func _stored(idx:int)->Dictionary:
	var entry=_notebook.get(str(idx))
	return entry if entry is Dictionary else {}

func _level(idx:int):
	host.close_dialog()
	run=Session.new()
	run.setup(idx,_stored(idx))
	_save()
	_layout()

func _resize():
	var target:=size.clamp(Vector2(1440,812),Vector2(1730,1000))
	if area!=target:
		area=target
		_layout()
		if is_instance_valid(lab):lab.rebuild()
	if is_instance_valid(stage):stage.position=(size-area)*.5
	if is_instance_valid(lab):lab.position=(size-area)*.5

func _btn(parent:Control,label:String,callback:Callable,style:="soft",icon:="",height:=54,font_size:=19)->Button:
	var b:=UI.btn(label,callback,style,font_size) if icon=="" else UI.action(icon,callback,label,style,22,font_size)
	b.custom_minimum_size.y=height
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

func _gap(parent:Control):
	var node:=Control.new()
	node.size_flags_vertical=SIZE_EXPAND_FILL
	node.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(node)

func _text(parent:Control,txt:String,px:=18,color:="4e6680",bold:=false)->Label:
	var label:=UI.label(txt,px,color,bold)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=278
	parent.add_child(label)
	return label

func _card(parent:Control,bg:="eef5ff",p:=14)->VBoxContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UI.pad(UI.box(bg,17),p))
	parent.add_child(panel)
	var col:=UI.vbox(6)
	panel.add_child(col)
	return col

func _row(parent:Control,gap:=9)->HBoxContainer:
	var line:=UI.hbox(gap)
	parent.add_child(line)
	return line

func _layout():
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	stage=Control.new()
	add_child(stage)
	stage.size=area
	stage.visible=not is_instance_valid(lab)
	stage.position=(size-area)*.5
	if handoff:
		_pass_tablet()
		return
	_top()
	var frame:=UI.panel("ffffff",5,13)
	stage.add_child(frame)
	UI.place(frame,22,93,area.x-425,area.y-214)
	board=Board.new()
	frame.add_child(board)
	board.setup(run)
	board.picked.connect(_pick)
	var badge:=UI.panel("183858ed",11,13)
	board.add_child(badge)
	badge.mouse_filter=MOUSE_FILTER_IGNORE
	banner=UI.label("",18,"ffffff",true)
	badge.add_child(banner)
	UI.place(badge,17,15,200,50)
	var column:=UI.panel("ffffff",19,25)
	stage.add_child(column)
	UI.place(column,area.x-382,93,360,area.y-115)
	side=UI.vbox(10)
	column.add_child(side)
	var footer:=UI.panel("ffffff",13,20)
	stage.add_child(footer)
	UI.place(footer,22,area.y-104,area.x-425,82)
	filters=UI.hbox(8)
	footer.add_child(filters)
	_update_panel()

func _top():
	var top:=_row(stage,12)
	UI.place(top,26,15,area.x-52,62)
	_practice_buttons.clear()
	_level_button=_btn(top,"第 %d 关   %s"%[run.index+1,run.level.title],_choose_level,"white","down",56,20)
	_level_button.custom_minimum_size.x=240
	_level_button.size_flags_horizontal=SIZE_SHRINK_CENTER
	_level_button.size_flags_vertical=SIZE_SHRINK_CENTER
	if duel:
		top.add_child(UI.label("亲子赛   /   第 %d 位工程师"%duel,22,"1759bc",true))
	top.add_child(UI.spacer())
	if duel:
		var exit_btn:=_btn(top,"退出比赛",_quit_duel,"white","close",55)
		exit_btn.size_flags_horizontal=SIZE_SHRINK_CENTER
	else:
		for spec in [["造桥原理","layers",_primer],["受力分析","search",_open_analysis],["工程实验室","lab",_open_lab],["亲子赛","people",_invite],["我的记录","star",_records]]:
			var b:=_btn(top,spec[0],spec[2],"white",spec[1],55)
			if spec[0]=="造桥原理":_primer_button=b
			if spec[0]=="受力分析":_analysis_button=b
			if spec[0] in ["亲子赛","我的记录"]:_practice_buttons.append(b)
			b.size_flags_horizontal=SIZE_SHRINK_CENTER
			b.custom_minimum_size.x=141 if spec[0]=="我的记录" else 129
	var help:=_btn(top,"玩法",_help,"white","help",55)
	help.size_flags_horizontal=SIZE_SHRINK_CENTER
	help.custom_minimum_size.x=112

func _primer():
	if duel or is_instance_valid(lab):return
	sounds.stop_drive()
	Primer.open(self)

func _open_analysis():
	if duel or is_instance_valid(lab):return
	sounds.stop_drive()
	lab=load("res://features/bridge/bridge_inspector.gd").new()
	add_child(lab)
	stage.hide()
	lab.setup(self)

func _open_lab():
	_open_lesson(0 if run.phase=="build" else 4)

func _open_lesson(topic:int):
	if duel or is_instance_valid(lab):return
	host.close_dialog()
	sounds.stop_drive()
	lab=load("res://features/bridge/bridge_lessons.gd").new()
	add_child(lab)
	stage.hide()
	lab.setup(self,topic)

func _close_lab():
	if not is_instance_valid(lab):return
	remove_child(lab)
	lab.queue_free()
	lab=null
	stage.show()

func _level_list(parent:VBoxContainer,count:int)->VBoxContainer:
	if count<=5:return parent
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.custom_minimum_size.y=400
	parent.add_child(scroll)
	var list:=UI.vbox(12)
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list

func _choose_level():
	if duel:return
	var box:VBoxContainer=host.popup("选一条河来挑战",806)
	box.add_child(UI.label("每关独立保存桥梁草稿。换一关，随时可以回来接着搭。",18,"526d88"))
	var levels:=Rules.levels()
	var list:=_level_list(box,levels.size())
	for i in levels.size():
		var lv:Dictionary=levels[i]
		var stars:=Session.stars(_stored(i),lv)
		var label:="%02d    %s    ·    %d 格    ·    %d 块积木    ·    目标 %d    ·    %d 星"%[i+1,lv.title,lv.n,lv.budget,lv.target,stars]
		_btn(list,label,_level.bind(i),"primary" if run.index==i else "soft","",68,20)
	_text(box,"一星过桥，二星达到目标载重，三星同时完成省料目标。")

func _records():
	var v:VBoxContainer=host.popup("我的造桥记录",770)
	v.add_child(UI.label("选择一项记录，可以把当时的桥放回施工区继续改造。",18,"536d88"))
	var levels:=Rules.levels()
	var list:=_level_list(v,levels.size())
	for i in levels.size():
		var lv:Dictionary=levels[i]
		var r:=Session.new()
		r.setup(i,_stored(i))
		var row:=_row(list)
		var txt:=UI.label("%d  %s  ·  %d 星"%[i+1,lv.title,Session.stars(r.record,lv)],19,UI.NAVY,true)
		txt.custom_minimum_size.x=235
		row.add_child(txt)
		for key in ["strongest","lightest"]:
			var best:bool=key=="strongest"
			var count:int=r.record.peak if best else r.record.fewest
			var title:="载重 %d"%count if best else "达标用 %d 块"%count
			var b:=_btn(row,title if count else ("还没试车" if best else "尚未达标"),_restore.bind(i,key),"soft","",57,18)
			b.disabled=count==0 or r.record[key].is_empty()

func _restore(i:int,key:String):
	_level(i)
	run.replace(run.record[key])
	run.selected=run.record.peak if key=="strongest" else run.level.target
	_save()
	_update_panel()
	host.toast("已恢复记录里的桥，可以撤销这次更改")

func _update_panel():
	if run.phase!="run":sounds.stop_drive()
	# Loading a level, a personal record or a duel would discard the crossing.
	var active:=round_active()
	_level_button.disabled=active
	for b in _practice_buttons:b.visible=not active
	if _in_round!=active:
		_in_round=active
		host.refresh_header()
	host._clear(side)
	host._clear(filters)
	board.marked=-1
	board.hover=-1
	board.filter=""
	board.show_forces=run.phase!="build"
	if not duel:
		UI.skin(_primer_button,"primary" if run.phase=="build" else "white")
		UI.skin(_analysis_button,"white" if run.phase=="build" else "primary")
	match run.phase:
		"build":
			_build_panel()
			_materials("")
		"run":
			_running_panel()
			_legend()
			_live()
		"result":
			_legend()
			if duel:_comparison()
			else:_results()
	board.refresh()

func _build_panel():
	var head:=_row(side)
	head.add_child(UI.label("积木预算",24,UI.NAVY,true))
	head.add_child(UI.spacer())
	var used:=UI.label("%d / %d 块"%[run.parts.size(),run.level.budget],23,"2365da",true)
	if run.parts.size()==run.level.budget:used.add_theme_color_override("font_color",Color("ce5b15"))
	head.add_child(used)
	var meter:=ProgressBar.new()
	meter.max_value=run.level.budget
	meter.value=run.parts.size()
	meter.show_percentage=false
	meter.custom_minimum_size.y=13
	meter.add_theme_stylebox_override("background",UI.box("e9eff7",7))
	meter.add_theme_stylebox_override("fill",UI.box("3982f4",7))
	side.add_child(meter)
	var remain:int=run.level.budget-run.parts.size()
	banner.text="  跨度 %d 格   ·   还剩 %d 块  "%[run.level.n,remain]
	var support:="桥面还缺 %d 段" % (run.level.n-_road_count()) if run.gap()>=0 else "已连通两岸"
	side.add_child(UI.label("有效 %d 块    ·    %s"%[run.frame.effective,support],18,"186f66",true))
	var card:=_card(side,"edf5ff")
	_text(card,"目标载重 %d   ·   省料 %d 块内"%[run.level.target,run.level.par],19,"1e559b",true)
	status=_text(card,_advice(),17,"3b5976")
	status.custom_minimum_size.y=81
	_gap(side)
	tools=_row(side,7)
	_undo=_btn(tools,"撤销",_history.bind(false),"soft","undo",48,17)
	_redo=_btn(tools,"重做",_history.bind(true),"soft","redo",48,17)
	_clear=_btn(tools,"清空",_remove_all,"soft","delete",48,17)
	_undo.disabled=run.undo_stack.is_empty()
	_redo.disabled=run.redo_stack.is_empty()
	_clear.disabled=run.parts.is_empty()
	if duel:
		_text(side,"两位工程师的预算相同，载重高的一方获胜。载重相同就比谁更省料。",18)
		_gap(side)
		_text(side,"交卷后自动从 1 开始加重，每次加 1，直到桥梁超载或达到 40。",18)
		_btn(side,"交卷试车",_start.bind(true),"orange","play",66,22)
		return
	_btn(side,"下一步提示",_hint,"soft","help",48,18)
	_gap(side)
	var title:=_row(side)
	title.add_child(UI.label("试车载重",19,UI.NAVY,true))
	title.add_child(UI.spacer())
	title.add_child(UI.label("最高通过  %d"%run.record.peak,17,"54728f"))
	var mass:=_row(side)
	var minus:=_btn(mass,"",_change_load.bind(-1),"soft","minus",52)
	minus.disabled=run.selected==1
	var amount:=UI.label(str(run.selected),28,UI.NAVY,true)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	amount.custom_minimum_size.x=114
	mass.add_child(amount)
	var plus:=_btn(mass,"",_change_load.bind(1),"soft","plus",52)
	plus.disabled=run.selected==Session.MAX_LOAD
	_gap(side)
	_btn(side,"开始试车",_start.bind(false),"orange","play",63,22)
	_btn(side,"逐级加重    1 到 40",_start.bind(true),"primary","layers",52,19)
	if run.gap()>=0:board.marked=run.gap()

func _materials(kind:String):
	board.filter=kind
	status.text=_advice() if kind=="" else CONCEPTS[kind]
	host._clear(filters)
	for k in LABELS:
		if k=="pier" and run.level.piers.is_empty():continue
		var n:=0
		for i in run.parts:
			if run.slots[i].kind==k:n+=1
		var text:String=LABELS[k] if k=="" else "%s   %d"%[LABELS[k],n]
		var b:=_btn(filters,text,_materials.bind(k),"primary" if k==kind else "soft","grid" if k=="" else "",54,19)
		if k!="":
			var dot:=Panel.new()
			dot.add_theme_stylebox_override("panel",UI.box(Board.TINT[k],6,"ffffff",1))
			dot.mouse_filter=MOUSE_FILTER_IGNORE
			b.add_child(dot)
			UI.place(dot,12,16,17,22)
	board.queue_redraw()

func _road_count()->int:
	var count:=0
	for i in run.level.n:
		if i in run.parts:count+=1
	return count

func _advice()->String:
	if run.gap()>=0:return "点亮圈补齐桥面，让车轮的压力传到两岸。点「造桥原理」看图，点下方材料了解它的作用。"
	if run.frame.effective<run.parts.size():
		return "有 %d 块还没参与承重。把斜撑拼成 V，再用横梁把两个 V 的底端连起来。"%(run.parts.size()-run.frame.effective)
	if run.index==0:
		return "两岸托住桥面，中间悬空 4 格。试车后再加中央桥墩，看看哪里最吃力。" if 15 not in run.parts else "桥墩把 4 格跨度分成两段，每段只悬空 2 格。用相同载重再试一次。"
	if run.level.piers.size()>0 and run.parts.size()<=run.level.n+1:return "在河中的紫色底座上立桥墩，缩短桥面悬空的长度。"
	if run.frame.effective>run.level.n+run.level.piers.size():
		return "斜撑和横梁已经接通。点「受力分析」里的「拉与压」，找找哪些积木被拉长，哪些被挤短。"
	return "悬空的桥面容易弯。用斜撑搭两个 V，再用一排横梁接通底端，试试三角形怎样帮忙。"

func _pick(i:int):
	if run.phase!="build":return
	if not run.toggle(i):
		host.toast("积木用完了。点已装好的积木，拆一块再试。")
		return
	host.click(1.23 if i in run.parts else .8)
	_changed()

func _changed():
	var kind:String=board.filter
	_save()
	_update_panel()
	if kind!="":_materials(kind)

func _history(redo:bool):
	run.undo(redo)
	_changed()

func _remove_all():
	if run.replace([]):_changed()

func _change_load(by:int):
	run.selected=clampi(run.selected+by,1,Session.MAX_LOAD)
	_changed()

func _hint():
	var id:=run.recommendation()
	if id<0:
		status.text="这座桥已符合参考搭法，试一试目标载重吧！"
		return
	_materials("")
	board.marked=id
	board.queue_redraw()
	var kind:String=LABELS[run.slots[id].kind]
	if id in run.parts:status.text="试试拆下亮圈里的"+kind+"，把积木留给更需要的地方。"
	else:status.text="在亮圈处装一块"+kind+"。接好后可以再看提示。"

func _start(auto_load:bool):
	if run.gap()>=0:
		_materials("")
		board.marked=run.gap()
		board.queue_redraw()
		status.text="桥面还没连通。先补上亮圈里的缺口，再让卡车过桥。"
		host.toast("还缺 %d 段桥面"%(run.level.n-_road_count()))
		return
	if not run.start(auto_load):
		host.toast("桥梁结构无法试车，请调整后重试。")
		return
	if duel:run.speed=4
	_update_panel()

func _legend():
	filters.add_child(UI.label("  受力图",20,UI.NAVY,true))
	for item in [["18b491","安全"],["ff9328","接近上限"],["f14646","临界或超载"],["97a7bd","几乎不受力"]]:
		filters.add_child(UI.spacer())
		var dot:=Panel.new()
		dot.custom_minimum_size=Vector2(22,22)
		dot.size_flags_vertical=SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel",UI.box(item[0],7))
		filters.add_child(dot)
		filters.add_child(UI.label(item[1]+"  ",18,"425e7d"))

func _running_panel():
	side.add_child(UI.label("逐级加重" if run.progressive else "承重试车",26,UI.NAVY,true))
	var col:=_card(side,"e9f3ff")
	trial_label=UI.label("载重",23,UI.BLUE,true)
	col.add_child(trial_label)
	trial_text=_text(col,"")
	_gap(side)
	side.add_child(UI.label("当前用到的承重能力",19,UI.NAVY,true))
	capacity=UI.label("",31,UI.NAVY,true)
	side.add_child(capacity)
	gauge=ProgressBar.new()
	gauge.max_value=1.0
	gauge.step=.001
	gauge.show_percentage=false
	gauge.custom_minimum_size.y=20
	gauge.add_theme_stylebox_override("background",UI.box("e6edf5",10))
	gauge.add_theme_stylebox_override("fill",UI.box("ffffff",10))
	side.add_child(gauge)
	critical=_text(side,"",18,UI.NAVY,true)
	force_reading=_text(side,"",17,"206d60")
	_text(side,"超过 100% 就停。弯曲放大显示。"+("" if duel else "点「受力分析」可暂停查看每块积木。"),16)
	_gap(side)
	var row:=_row(side)
	var pause_button:=_btn(row,"继续" if run.paused else "暂停",Callable(),"soft","",54)
	var speed_button:=_btn(row,"%d 倍速"%run.speed,Callable(),"soft","",54)
	pause_button.pressed.connect(func():
		run.paused=not run.paused
		if run.paused:sounds.stop_drive()
		pause_button.text="继续" if run.paused else "暂停")
	speed_button.pressed.connect(func():
		run.speed=1 if run.speed==4 else run.speed*2
		speed_button.text="%d 倍速"%run.speed)
	if not duel:_btn(side,"停止试车，继续改造",_edit,"primary","pencil",58,19)

func _live():
	var ratio:float=run.frame.peak
	capacity.text=Forces.percent(ratio)
	var d:=Forces.info(run,run.frame.weak)
	critical.text=d.name+"最吃力。"+Forces.reason(d)
	force_reading.text=Forces.support_text(run.frame)
	var tint:="13966c" if ratio<.72 else ("e98221" if ratio<.98 else "e53c45")
	capacity.add_theme_color_override("font_color",Color(tint))
	gauge.get_theme_stylebox("fill").bg_color=Color(tint)
	gauge.value=ratio
	trial_label.text="本次载重  %d"%run.tested
	trial_text.text="已通过 %d    ·    目标 %d"%[run.passed,run.level.target] if run.progressive else "用料 %d 块    ·    目标 %d"%[run.parts.size(),run.level.target]
	banner.text="  试车进度   %d%%  "%roundi(run.progress*100)

func _process(dt:float):
	if run.phase!="run":return
	if is_instance_valid(lab) or is_instance_valid(host.dialog):
		sounds.stop_drive()
		return
	_advance(minf(dt,.1))

func _advance(dt:float):
	if run.phase!="run" or run.paused or handoff or is_instance_valid(lab) or is_instance_valid(host.dialog):return
	var previous:int=run.passed
	var progress:=run.progress
	run.advance(dt)
	# Progressive tests stop at the bank while the next load is fitted.
	if run.phase=="run" and progress<run.progress and run.progress<1.0 and host.sound_enabled():
		sounds.drive(false,"wood",3.0,float(run.tested)/Session.MAX_LOAD,pow(run.speed,.2))
	else:sounds.stop_drive()
	if run.passed>previous:
		if duel==0 and previous<run.level.target and run.passed>=run.level.target and host.has_method("earn"):
			host.earn("bridge")
		_save()
		host.click(1.45)
	if run.phase=="run":
		board.refresh()
		_live()
	elif run.phase=="result":
		if duel:
			scores.append({"load":run.passed,"count":run.parts.size()})
			if duel==1:
				duel=2
				handoff=true
				run=Session.new()
				run.setup(_notebook.last)
				_layout()
				return
			winner=_winner()
		if not run.report.ok:host.click(.52)
		_update_panel()
	else:_update_panel()

func _edit():
	host.close_dialog()
	run.edit()
	_save()
	_update_panel()

func _reason()->String:
	if run.report.ok:
		if run.tested<run.level.target:return "试着把载重加到 %d，通过就能拿到第二颗星。"%run.level.target
		if run.parts.size()>run.level.par:return "再少用 %d 块积木通过目标载重，就能拿到三星。"%(run.parts.size()-run.level.par)
		return "用料和承重都达标了！可以挑战下一条河。"
	var kind:String=run.slots[run.report.weak].kind
	var hint:String="桥面弯曲超过上限。" if run.report.reason=="deflection" else LABELS[kind]+"受力过大。"
	if run.frame.effective<run.parts.size():return hint+"还有积木没发挥作用。用横梁把两个 V 的底端连起来。"
	for j in run.level.piers.size():
		if 4*run.level.n-1+j not in run.parts:return hint+"在紫色底座上加一根桥墩，缩短悬空的距离。"
	if run.tested>run.level.target and run.parts.size()>=run.level.par:
		return hint+"点「受力分析」查看全程峰值。试着减轻车重，看看能留下多少余量。"
	if kind=="pier":return hint+"增加斜撑和横梁，和桥墩一起分担重量。"
	return hint+"在红色标记附近试试三角支撑。两个 V 的底端要用横梁连起来。"

func _results():
	var cleared:bool=run.passed>=run.level.target
	banner.text="  回看全程最吃力的位置  "
	var title:="挑战达标！" if cleared else ("顺利过桥" if run.report.ok else "再加固试试")
	if run.progressive:title="最高通过  %d"%run.passed
	side.add_child(UI.label(title,27,"0c8063" if run.passed else "ae541b",true))
	var grade:=Session.stars({"peak":run.passed,"fewest":run.parts.size()},run.level)
	var row:=_row(side,7)
	for i in 3:
		var star:=TextureRect.new()
		star.texture=UI.icon("star",36)
		star.modulate=Color("ff9821" if i<grade else "bed1e4")
		row.add_child(star)
	row.add_child(UI.spacer())
	row.add_child(UI.label("用料 %d / %d 块"%[run.parts.size(),run.level.budget],18,UI.NAVY,true))
	_gap(side)
	var card:=_card(side,"e0f6eb" if run.report.ok else "fff0de")
	_text(card,"载重 %d · %s"%[run.tested,"通过" if run.report.ok else "未通过"],21,UI.NAVY,true)
	var d:=Forces.info(run,run.report.weak)
	_text(card,"峰值 %s  ·  有效 %d 块"%[Forces.percent(run.report.peak),run.report.effective],17)
	_text(card,Forces.position_text(run.report.x,run.level.n)+"时，"+d.name+"最吃力。"+Forces.reason(d),17,UI.NAVY)
	_text(side,_reason(),17,"365374")
	var other:=range(run.level.n) if run.parts.size()>run.level.n else Rules.solution(run.level)
	var comparison:=Rules.scan(run.level,other,run.tested)
	var alternative:="纯桥面" if run.parts.size()>run.level.n else ("加中央桥墩" if run.index==0 else "参考桥")
	_text(side,"同载重的全程峰值    %s %s"%[alternative,Forces.percent(comparison.peak)],16,"195aa4",true)
	_gap(side)
	var prev:="达标最少 %d 块"%run.record.fewest if run.record.fewest else "目标 %d"%run.level.target
	side.add_child(UI.label("本关最高 %d   ·   %s"%[run.record.peak,prev],18,"587391"))
	_btn(side,"继续改造",_edit,"primary","pencil",57,21)
	if cleared:
		if run.index+1<Rules.levels().size():_btn(side,"下一关",_level.bind(run.index+1),"orange","next",57,21)
		else:_btn(side,"挑选关卡",_choose_level,"orange","map",57,21)
	var actions:=_row(side)
	_btn(actions,"看原理",_open_lab,"soft","lab",50,18)
	if not run.progressive:
		_btn(actions,"逐级加重",func():run.edit();_start(true),"soft","layers",50,18)

func _invite():
	var v:VBoxContainer=host.popup("亲子造桥赛",650)
	_text(v,"在「%s」比一场，每人最多使用 %d 块积木。"%[run.level.title,run.level.budget],21,UI.NAVY,true)
	_text(v,"第一位工程师先搭桥，另一位先别看。点「交卷试车」逐级加重，等交接页出现再传平板。两人从同样的桥面开始，个人草稿和记录都会保留。")
	_text(v,"能承受更大载重的一方获胜。同样重时，用积木少的一方获胜。")
	_btn(v,"开始比赛",_begin_duel,"orange","people",62,22)

func _begin_duel():
	host.close_dialog()
	duel=1
	handoff=false
	scores=[]
	winner=0
	run=Session.new()
	run.setup(_notebook.last)
	_layout()

func _pass_tablet():
	var center:=CenterContainer.new()
	stage.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card:=UI.panel("ffffff",34,26)
	center.add_child(card)
	var col:=UI.vbox(21)
	card.add_child(col)
	col.add_child(UI.label("轮到第二位工程师了！",33,UI.NAVY,true))
	col.add_child(UI.label("请交出平板。两个人都试完车，再一起看成绩。",21))
	_btn(col,"我准备好了",func():handoff=false;_layout(),"orange","ok",65,22)
	_btn(col,"退出比赛",_quit_duel,"soft","",48)

func _winner()->int:
	var a:Dictionary=scores[0]
	var b:Dictionary=scores[1]
	if a.load!=b.load:return 1 if a.load>b.load else 2
	if a.count!=b.count:return 1 if a.count<b.count else 2
	return 0

func _comparison():
	banner.text="  第二座桥 · 受力回看  "
	side.add_child(UI.label(["两座桥打平了！","第一位获胜！","第二位获胜！"][winner],26,"0b7c6c",true))
	for i in 2:
		var col:=_card(side,"fff1d8" if winner==i+1 else "eef5ff")
		col.add_child(UI.label("第 %d 位工程师"%(i+1),19,UI.NAVY,true))
		col.add_child(UI.label("载重 %d   ·   用了 %d 块"%[scores[i].load,scores[i].count],20,UI.BLUE,true))
	_gap(side)
	_text(side,"同样的预算，哪座桥把重量分散得更好？可以试试交换思路，再比一场。")
	_btn(side,"再比一场",_begin_duel,"orange","rotate",55)
	_btn(side,"结束比赛",_end_duel,"soft","ok",55)

func _end_duel():
	duel=0
	handoff=false
	scores=[]
	_level(_notebook.last)

func _quit_duel():
	if scores.size()==2:_end_duel();return
	sounds.stop_drive()
	var v:VBoxContainer=host.popup("退出亲子赛？",535)
	_text(v,"两位工程师本场的桥和成绩会清空。原来的个人草稿和记录会保留。",19)
	var row:=_row(v)
	_btn(row,"继续比赛",host.close_dialog,"primary")
	_btn(row,"结束比赛",_end_duel)

func round_active()->bool:
	return duel>0 or run.phase=="run"

func _stop_trial():
	# _advance already waits for dialogs. Keep the user's own pause setting.
	sounds.stop_drive()
	var box:VBoxContainer=host.popup("停止试车？",540)
	_text(box,"未完成的试车不计分。桥梁草稿和已经通过的载重记录会保留。",19)
	var row:=_row(box)
	_btn(row,"返回试车" if run.paused else "继续试车",host.close_dialog,"primary")
	_btn(row,"停止试车",_edit)

func cancel_tool()->bool:
	if is_instance_valid(lab):_close_lab()
	elif duel:_quit_duel()
	elif run.phase=="run":_stop_trial()
	elif run.phase!="build":_edit()
	elif is_instance_valid(board) and board.filter!="":_materials("")
	else:return false
	return true

func _help():
	var box:VBoxContainer=host.popup("怎样造一座坚固的桥？",752)
	for item in [
		["每块积木都占预算","点加号安装，再点一次拆回。点下方的材料按钮可以单独看它的安装位置。有效积木指已参与支撑的零件。"],
		["先连通桥面，再加固","紫色底座可以立桥墩。没有底座时，用两根斜撑拼成一个 V，隔几格再搭一个 V。用横梁连起两个 V 的底端。"],
		["让卡车从左岸开到右岸","试车时看桥梁的颜色，红色表示接近或超过极限。超过 100% 就会停下。逐级加重每轮增加 1，最高到 40。"],
		["争取三颗星","成功过桥得一星，达到目标载重得二星，同时满足省料目标得三星。载重使用游戏单位，试验结果仅用于游戏。"]
	]:
		var c:=_card(box)
		c.add_child(UI.label(item[0],20,"24446e",true))
		_text(c,item[1],17)
	if not duel:
		_text(box,"点「造桥原理」看图解，点「受力分析」拖动卡车、点选积木，查看全程哪里最吃力。",17)
	_btn(box,"开始搭桥" if run.phase=="build" else "知道了",host.close_dialog,"primary")

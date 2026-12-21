extends Control
## Read-only copy. A child can scrub the whole route (even beyond the first
## overload), select a member, and compare designs at the very same truck x.
const UI=preload("res://shared/ui/ui.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Session=preload("res://features/bridge/bridge_session.gd")
const Forces=preload("res://features/bridge/bridge_forces.gd")
const Diagram=preload("res://features/bridge/bridge_diagram.gd")
const Trace=preload("res://features/bridge/bridge_trace.gd")
const MODES=["支撑力","拉与压","看弯曲"]
var page
var view:=Session.new()
var diagram:Diagram
var trace:Trace
var original:=[]
var temporary:=false
var reference:=false
var model:Dictionary
var locked:=-1
var mode:=0
var _tabs:HBoxContainer
var _location:Label
var _explanation:Label
var _name:Label
var _usage:Label
var _gauge:ProgressBar
var _why:Label
var _amounts:Label
var _focus:Button

func setup(controller):
	page=controller
	var source:Session=page.run
	view.setup(source.index)
	view.phase="inspect"
	view.tested=source.selected if source.phase=="build" else source.tested
	temporary=source.gap()>=0
	original=range(source.level.n) if temporary else source.parts.duplicate()
	_design(false,source.level.n*.5 if source.phase=="build" else source.frame.x)

func _design(example:bool,x:float):
	reference=example
	view.parts=Rules.solution(view.level) if reference else original
	model=Rules.prepare(view.level,view.parts,view.tested)
	view.report=Rules.sweep(model)
	view.frame=Rules.at(model,x)
	locked=-1
	rebuild()

func rebuild():
	page.host._clear(self)
	size=page.area
	position=(page.size-size)*.5
	var top:HBoxContainer=page._row(self,14)
	UI.place(top,22,15,size.x-44,62)
	var back:Button=page._btn(top,"返回造桥",page._close_lab,"white","back",55)
	back.size_flags_horizontal=SIZE_SHRINK_CENTER
	top.add_child(UI.label("受力分析",30,UI.NAVY,true))
	var title:="参考桥" if reference else ("示例桥面" if temporary else "我搭的桥")
	top.add_child(UI.label(title+"   ·   "+view.level.title,20,"426488",true))
	top.add_child(UI.spacer())
	_tabs=UI.hbox(9)
	top.add_child(_tabs)
	var w:=size.x-478
	var frame:=UI.panel("ffffff",5,16)
	add_child(frame)
	UI.place(frame,22,93,w,size.y-302)
	diagram=Diagram.new()
	frame.add_child(diagram)
	diagram.inspect_parts=true
	for f in view.report.frames:
		for d in f.dy:diagram.range_dy=maxf(diagram.range_dy,absf(d))
	diagram.setup(view)
	diagram.moved.connect(_move)
	diagram.inspected.connect(_inspect)
	var graph:=UI.panel("ffffff",9,18)
	add_child(graph)
	UI.place(graph,22,size.y-193,w,171)
	trace=Trace.new()
	trace.setup(view.report,model)
	trace.mouse_default_cursor_shape=CURSOR_HSIZE
	trace.moved.connect(_move)
	graph.add_child(trace)
	var panel:=UI.panel("ffffff",18,22)
	add_child(panel)
	UI.place(panel,size.x-439,93,417,size.y-115)
	var col:=UI.vbox(9)
	panel.add_child(col)
	var forces:VBoxContainer=page._card(col,"eaf3ff",13)
	_location=page._text(forces,"",19,"1858bc",true)
	_explanation=page._text(forces,"",17,UI.NAVY)
	_explanation.custom_minimum_size.y=55
	var choose:HBoxContainer=page._row(col)
	page._btn(choose,"移到中央",_move.bind(view.level.n*.5),"soft","reset",48,17)
	page._btn(choose,"定位全程峰值",_peak,"primary","search",48,17)
	page._gap(col)
	page._text(col,"这块积木的承重用量    ·    100% 是上限",16,"527092")
	var title_row:HBoxContainer=page._row(col)
	_name=UI.label("",22,UI.NAVY,true)
	title_row.add_child(_name)
	title_row.add_child(UI.spacer())
	_usage=UI.label("",24,"107b68",true)
	title_row.add_child(_usage)
	_gauge=ProgressBar.new()
	_gauge.custom_minimum_size.y=12
	_gauge.show_percentage=false
	_gauge.step=.01
	_gauge.add_theme_stylebox_override("background",UI.box("e4eef7",6))
	_gauge.add_theme_stylebox_override("fill",UI.box("18b491",6))
	col.add_child(_gauge)
	_amounts=page._text(col,"",18,"204d80",true)
	_why=page._text(col,"",18,"3d566d")
	_why.custom_minimum_size.y=88
	page._gap(col)
	_focus=page._btn(col,"锁定这块积木",_toggle_lock,"soft","hand",49,18)
	if temporary and not reference:
		page._text(col,"草稿有缺口。这里用完整桥面演示，不会填补缺口或记分。",16,"a84f15")
	else:
		page._text(col,"点图中的积木看它受什么力。拖动卡车，看受力怎样变化。",16,"527092")
	var tools:HBoxContainer=page._row(col)
	page._btn(tools,"怎么算的",_math,"soft","help",52,18)
	page._btn(tools,"对比搭法",_compare,"orange","layers",52,18)
	_switch(mode)

func _switch(value:int):
	mode=value
	diagram.mode=value
	page.host._clear(_tabs)
	for i in MODES.size():
		var b:Button=page._btn(_tabs,MODES[i],_switch.bind(i),"primary" if mode==i else "white","",54,19)
		b.custom_minimum_size.x=137
	_live()

func _move(x:float):
	view.frame=Rules.at(model,clampf(x,-Rules.AXLE_OFFSET,view.level.n+Rules.AXLE_OFFSET))
	diagram.refresh()
	_live()

func _peak():
	locked=-1
	_move(view.report.x)

func _inspect(id:int):
	locked=id
	_switch(2 if view.slots[id].kind=="deck" else 1)

func _toggle_lock():
	locked=view.frame.weak if locked<0 else -1
	_live()

func _live():
	var f:=view.frame
	var id:int=locked if locked>=0 else f.weak
	var d:=Forces.info(view,id)
	diagram.selected_part=id
	trace.current=f
	trace.queue_redraw()
	_location.text=Forces.position_text(f.x,view.level.n)
	match mode:
		0:_explanation.text=Forces.support_text(f)
		1:_explanation.text="蓝色向外拉，橙色向里挤。\n灰色表示此刻几乎没有轴力。"
		2:_explanation.text="虚线是原来的桥面。紫点离虚线越远，桥面偏离原位越多。"
	_name.text=d.name+("  ·  最吃力" if locked<0 else "  ·  已选")
	_usage.text=Forces.percent(d.ratio)
	var tint:=Color("12836b" if d.ratio<.72 else ("be6114" if d.ratio<.98 else "cd3441"))
	_usage.add_theme_color_override("font_color",tint)
	_gauge.get_theme_stylebox("fill").bg_color=tint
	_gauge.value=d.ratio*100
	_amounts.text=Forces.reason(d)
	_why.text=Forces.why(d)
	_focus.text="跟随最吃力的积木" if locked>=0 else "锁定这块积木"

func _math():
	var f:=view.frame
	var d:=Forces.info(view,diagram.selected_part)
	var b:=Forces.balance(f)
	var col:VBoxContainer=page.host.popup("怎么算的    ·    "+d.name,916)
	var card:VBoxContainer=page._card(col)
	page._text(card,"第一步    算桥上有多重",20,"1c579f",true)
	page._text(card,"整车重 %d，前后两排轮子各分一半。只有压在桥上的轮子才算进来。车轮下压 %.2f，加上桥自重 %.2f，合计 %.2f。"%[view.tested,b.truck,f.dead_load,b.total])
	card=page._card(col,"e7f8f2")
	page._text(card,"第二步    看支点怎样保持平衡",20,"10705e",true)
	page._text(card,"支点向上托 %.2f，固定扣向下拉 %.2f，合起来向上 %.2f。把左岸当成跷跷板的转轴。每个力乘以它到左岸的水平距离，就是它的力矩。重力使桥顺时针转的力矩共 %.2f，支点合起来反向抵消了 %.2f。"%[b.up,b.hold,b.up-b.hold,b.clockwise,b.counter])
	card=page._card(col,"fff4e5")
	page._text(card,"第三步    算这块积木用了多少承重能力",20,"99480b",true)
	if not d.active:
		page._text(card,"这块没有接通承重路径，所以不提供额外支撑。斜撑即使悬着，本身的重量仍会压在桥上。")
	elif d.kind=="deck":
		page._text(card,"取这段两端较大的弯矩和挠度，都按大小算。拉力或压力沿积木方向作用，叫轴力。")
		page._text(card,"强度用量    弯矩 %.3f ÷ %.2f  ＋  轴力 %.3f ÷ %.0f  ≈  %s"%[d.moment,Rules.MOMENT_LIMIT,d.axial,d.limit,Forces.percent(d.strength)],18,UI.NAVY,true)
		page._text(card,"挠度用量    %.4f 格 ÷ %.2f 格  ≈  %s"%[d.sag,Rules.DEFLECTION_LIMIT,Forces.percent(d.sag_ratio)],18,UI.NAVY,true)
		page._text(card,"两项取较大值，这段桥面用到了 %s。超过 100%% 就超限。"%Forces.percent(d.ratio))
	else:
		page._text(card,"沿积木方向的力叫轴力。用力的大小除以这块积木的上限，超过 100% 就超限。")
		page._text(card,"%s %.3f ÷ %.0f  ≈  %s"%[d.direction,d.axial,d.limit,Forces.percent(d.ratio)],19,UI.NAVY,true)
	page._text(col,"按车停稳时计算，读数经过取整或四舍五入。游戏单位只用于学习，不能用来设计真实桥梁。",16)
	page._btn(col,"返回受力分析",page.host.close_dialog,"primary")

func _compare():
	var box:VBoxContainer=page.host.popup("同一辆车，换种搭法",856)
	page._text(box,"载重 %d，%s。先看这个车位，再比较各座桥全程的最高用量。"%[view.tested,Forces.position_text(view.frame.x,view.level.n)])
	var designs:=[["只有桥面",range(view.level.n)]]
	if not temporary:designs.append(["我搭的桥",original])
	designs.append(["参考桥",Rules.solution(view.level)])
	for entry in designs:
		var parts:Array=entry[1]
		var plan:=Rules.prepare(view.level,parts,view.tested)
		var local:=Rules.at(plan,view.frame.x)
		var peak:=Rules.sweep(plan)
		var card:VBoxContainer=page._card(box,"e5f7f0" if peak.ok else "fff1e4",13)
		page._text(card,"%s   ·   用了 %d 块，%d 块有效"%[entry[0],parts.size(),local.effective],19,UI.NAVY,true)
		page._text(card,"此刻用量 %s     全程峰值 %s     %s"%[Forces.percent(local.peak),Forces.percent(peak.peak),"可以通过" if peak.ok else "会超限"],19,"126854" if peak.ok else "a74717",true)
	var tip:String=["中央桥墩把 4 格跨度分成两段，每段只悬空 2 格。","斜撑组成两个 V，再用连续的横梁连接两个底端。","两根桥墩缩短跨度，中间还有一组桁架分担载荷。","深谷中不能立墩。连接多组 V 形斜撑，让横梁和桥面一起抵抗弯曲。"][view.index]
	page._text(box,"参考桥的做法    "+tip,18)
	page._text(box,"这里只做模拟。查看参考桥不会改变草稿或成绩。",16)
	var row:HBoxContainer=page._row(box)
	page._btn(row,"返回分析",page.host.close_dialog)
	page._btn(row,("看示例桥面" if temporary else "看我的桥") if reference else "看参考桥",_swap,"primary")

func _swap():
	page.host.close_dialog()
	_design(not reference,view.frame.x)

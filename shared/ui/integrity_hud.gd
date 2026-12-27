extends Control
## One pass over the projected models. Bars are paint-only, so dragging and
## tapping the map work through them. Only the service card owns any input.
const Modes = preload("res://core/simulation/game_modes.gd")
const UI=preload("res://shared/ui/ui.gd")
const Integrity=preload("res://core/simulation/integrity.gd")
const Bricks=preload("res://shared/rendering/bricks.gd")
const TEAM=[Color("2777f2"),Color("f85b54")]
const GOOD=Color("15bb84")
const LOW=Color("ffb823")
const CRITICAL=Color("ff644c")
const SERVICE=Color("20bade")
const INK=Color("193657")
const NAMES=["运输车","小队员","泡泡塔","机器人","云团"]
const HEIGHT=[1.7,1.86,2.8,2.03,1.61]
const RADIUS=[1.25,.56,.63,.6,.85]
var page
var card:PanelContainer
var title:Label
var amount:Label
var gauge:ProgressBar
var detail:Label
var report:Button
var action:Button
var _armor:=false
var _blue_only:=false
var _gun:Label
var _reload:ProgressBar
var _attention:=-1
var _last_view:=Transform3D.IDENTITY
var _last_size:=0.0
var _fill:=UI.box("15bb84",6)
var _placed:Array[Rect2]=[]
var _owners:Array[int]=[]

func setup(controller):
	page=controller
	_armor=page.tab=="armor" or page.sim.board.get("armor",false)
	_blue_only=_armor or page.tab=="campaign"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card=UI.panel("fffffffa",13,18)
	add_child(card)
	card.anchor_left=1
	card.anchor_right=1
	card.custom_minimum_size.x=280
	card.minimum_size_changed.connect(card.reset_size)
	card.offset_left=-390
	card.offset_right=-96
	card.offset_top=17
	var col:=UI.vbox(6)
	card.add_child(col)
	var line:=UI.hbox(5)
	col.add_child(line)
	title=UI.label("",19,UI.NAVY,true)
	line.add_child(title)
	line.add_child(UI.spacer())
	report=UI.action("search",_report,"详情","soft",18,16)
	report.tooltip_text="损伤详情"
	line.add_child(report)
	var help:=UI.action("help",_explain,"","soft",24)
	help.custom_minimum_size=Vector2(44,44)
	help.tooltip_text="钢铁洪流玩法" if _armor else "维修与体力说明"
	help.accessibility_name=help.tooltip_text
	line.add_child(help)
	amount=UI.label("",17,UI.NAVY,true)
	col.add_child(amount)
	gauge=ProgressBar.new()
	gauge.show_percentage=false
	gauge.custom_minimum_size.y=12
	gauge.add_theme_stylebox_override("background",UI.box("dfeaf5",6))
	gauge.add_theme_stylebox_override("fill",_fill)
	col.add_child(gauge)
	detail=UI.label("",16,"496581")
	detail.custom_minimum_size.x=254
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(detail)
	if _armor:
		_gun=UI.label("",16,UI.NAVY,true)
		col.add_child(_gun)
		_reload=ProgressBar.new()
		_reload.show_percentage=false
		_reload.custom_minimum_size.y=8
		_reload.add_theme_stylebox_override("background",UI.box("dfeaf5",4))
		_reload.add_theme_stylebox_override("fill",UI.box(UI.BLUE,4))
		col.add_child(_reload)
	action=UI.btn("",_act,"primary",18)
	action.custom_minimum_size.y=50
	col.add_child(action)

func _explain():
	var col:VBoxContainer=page._popup("钢铁洪流  ·  坦克对抗" if _armor else "维修与体力")
	var tips:Array=_tank_tips() if _armor else _standard_tips()
	for tip in tips:
		var box:=UI.vbox(3)
		col.add_child(box)
		page._label(box,tip[0],19,UI.BLUE,true)
		var words:Label=page._label(box,tip[1],18,"395778")
		words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x=570 if _armor else 490
	page._button(col,"知道了",page._close_popup,"primary",0,52)

func _tank_tips()->Array:
	return [
		["抢占三处信标","哪队在信标附近能作战的坦克更多，占领进度就向哪队推进。每占一处，每秒得 1 分。击退对手也得 1 分。"],
		["争取胜利","先到 %d 分获胜。%d 秒后比总分，同分则平局。"%[page.sim.goal,page.sim.time_limit]],
		["指挥突击","选择一路，让蓝队坦克加快行驶和装填 5 秒。发令 12 秒后可再次指挥，红队也会发动突击。"],
		["主炮与护甲","点红车可标记集火。主炮射程 8.5 格，侧击威力加 4 点。护甲每点抵消 1 点伤害。主炮脱落后，连续 3 秒未受伤就会自动维修。"],
		["点选蓝队坦克维修","原地停 2 秒可恢复耐久并装回零件，期间暂停射击和争夺，也会挡住后车。被击退后回营重组 4 秒，再从起点出发。"]]

func _standard_tips()->Array:
	var defense:bool=page.sim.mode==Modes.Id.DEFENSE
	var tips:Array=[
		["看状态条","蓝点和红点标明队伍。绿条表示状态良好，黄条或红条提醒你需要恢复，蓝条表示修复进度。"],
		["塔防" if defense else "命中与护甲",
		"第 2 波起，首只加强云有 36 点生命。它会对 6.5 格内最近的塔反击一次。塔维修时暂停射击。漏过 5 只就要重试。" if defense else
		"护盾可挡一次命中。护甲每点可抵消 1 点伤害。车壳脱落会减弱护甲，轮履损坏会让车减速或停驶。"],
		["原地维修","点选受损的单位，停下 2 秒就能恢复并装回零件。耐久耗尽要自动维修 4 秒。工坊里的作品不会改变。"]]
	if page.sim.mode in [Modes.Id.CRYSTAL, Modes.Id.FREE]:
		tips.append(["碰撞实验","两车迎面相撞时，车越重、相对速度越快，碰撞能量就越大。试试减速，再观察损伤。"])
	if not defense:
		tips.append(["恢复体力","小队员能主动休息。连续 3 秒没被击中后，每秒恢复 5 点体力。体力耗尽会回营休息 4 秒。"])
	return tips

func _report():
	if page.sim==null or page.focus_i<0:return
	var u:Dictionary=page.sim.units[page.focus_i]
	var col:VBoxContainer=page._popup(title.text+"  ·  损伤详情")
	page._label(col,amount.text,20,UI.BLUE,true)
	var hit:Dictionary=u.last_hit
	if hit.is_empty():
		page._label(col,"尚未受到伤害")
	else:
		var source:String=hit.cause
		if _armor and hit.has("source"):
			source="%s坦克 %d  ·  %s"%["红队" if u.team==0 else "蓝队",hit.source,source]
		page._label(col,"最近一次命中   ·   第 %.1f 秒   ·   %s"%[hit.tick*.1,source],18,UI.NAVY,true)
		if _armor and hit.cause=="主炮侧击":
			page._label(col,"从侧面命中，主炮威力增加 4 点（已计入）",17,UI.BLUE,true)
		page._label(col,"威力 %d     抵消 %d     实际损失 %d 点"%[hit.power,hit.absorbed,hit.damage],19,"b34327",true)
		if hit.energy>0:
			page._label(col,"碰撞能量 %.1f（模拟值）"%hit.energy,18,UI.BLUE,true)
			page._label(col,"两车质量不变时，相对速度翻倍，碰撞能量会变成 4 倍。",17)
	if u.kind==0:
		page._label(col,"当前脱落 %d 件   ·   本局累计脱落 %d 件"%[u.broken.size(),u.drops],18,UI.NAVY,true)
		var snap:Dictionary=page.sim.snap
		var parts:Array=snap.teams[u.team].parts if snap.has("teams") else snap.parts
		var list:=UI.vbox(2)
		col.add_child(list)
		for index in u.broken.slice(0,5):
			var key:String=parts[index].kind
			var row:=UI.hbox(10)
			list.add_child(row)
			var icon:=TextureRect.new()
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size=Vector2(55,38)
			icon.texture=Bricks.thumb(key)
			row.add_child(icon)
			var name_:String="坦克主炮" if _armor and key=="pulse_cannon" else Bricks.catalog()[key].name
			page._label(row,"第 %d 块   ·   %s"%[index+1,name_],17)
	if u.kind!=4:
		page._label(col,"本局已%s %d 次"%["休息" if u.kind==1 else "维修",u.restores],18,"456080")
	page._button(col,"返回推演",page._close_popup,"primary",0,52)

func _act():
	if page.sim==null:return
	if page.focus_i<0:
		if _attention>=0:page._focus(_attention)
		return
	if page.replaying or page.sim.finished():return
	if _armor and page.sim.units[page.focus_i].team==1:
		if page.sim.designate(page.focus_i):refresh()
		return
	if page.sim.service(page.focus_i):
		# The live world snapshot already belongs to the work. Missions
		# keep their own in-memory replay and must never save over it.
		if not _blue_only:page.host.save()
		refresh()

static func _hue(u:Dictionary)->Color:
	if u.repair>0:return SERVICE
	if u.hp*4<=u.max_hp:return CRITICAL
	if u.hp*2<=u.max_hp:return LOW
	return GOOD

static func _ratio(u:Dictionary)->float:
	if u.repair>0:return 1.0-u.repair/float(maxi(1,u.repair_total))
	return float(u.hp)/u.max_hp

func _next_patient()->int:
	var lowest:=1.0
	var found:=-1
	for u in page.sim.units:
		if not u.active or u.kind==4 or u.max_hp<=0:continue
		if _blue_only and u.team!=0:continue
		var ratio:float=float(u.hp)/u.max_hp
		# Offer a fresh repair ahead of an already stopped unit.
		if u.repair>0:continue
		if ratio<lowest:
			found=u.id
			lowest=ratio
	return found

func _condition(u:Dictionary)->String:
	if not u.active:return "已离场"
	if u.repair>0:
		var reason:String=u.fault+"\n" if u.fault else ""
		if _armor and u.respawn:
			if u.repair==1:return reason+"回营重组  ·  等待出发"
			return reason+"被击退，回营重组  ·  %.1f 秒"%(u.repair*.1)
		return reason+"%s中  ·  还需 %.1f 秒"%["休息" if u.kind==1 else "维修",u.repair*.1]
	if u.kind==4:
		if u.max_hp<=Integrity.CLOUD:return "阻止云团进入城堡"
		return "靠近泡泡塔时能反击一次" if u.charged else "已经反击过了"
	if u.protected_until>page.sim.ticks:return "恢复完毕  ·  正在保护"
	if u.kind==1:
		if u.hp>=u.max_hp:return "体力充足"
		var left:int=Integrity.REST_DELAY-(page.sim.ticks-u.damage_tick)
		if left>0:return "再坚持 %.1f 秒不被击中就能恢复体力"%(left*.1)
		return "体力恢复中  ·  每秒恢复 %d 点"%Integrity.REST_GAIN
	if u.kind==0 and not u.broken.is_empty():
		var note:String=u.fault+"  ·  共 %d 件"%u.broken.size()
		if u.move_factor<1.0:note+="\n驱动能力降至 %d%%"%roundi(u.move_factor*100)
		if _armor and not u.disabled_weapons.is_empty():
			var quiet_left:int=maxi(0,30-page.sim.ticks+u.damage_tick)
			note+="\n再过 %.1f 秒未受伤就自动维修"%(quiet_left*.1)
		return note
	return "状态良好" if u.hp>=u.max_hp else "耐久降低，仍能工作"

func _update_gun(u:Dictionary):
	var left:int=u.weapon_cool.pulse_cannon
	var status:="就绪"
	var detached:bool=not u.disabled_weapons.is_empty()
	if detached:status="已脱落"
	elif u.repair>0:status="停机"
	elif left>0:
		# A charge shortens reload on even ticks only, up to its expiry.
		# Use the actual remaining count, including per-shot variation.
		var end:int=page.sim.boost_until[u.team] if page.sim.active_lane[u.team]==u.lane else 0
		var tick:int=page.sim.ticks
		var remaining:=left
		while remaining>0:
			tick+=1
			remaining-=2 if tick<end and tick%2==0 else 1
		status=("加速装填" if end>page.sim.ticks else "装填")+" %.1f 秒"%((tick-page.sim.ticks)*.1)
	_gun.text="主炮%s  ·  已发射 %d 次"%[status,u.shots]
	_gun.add_theme_color_override("font_color",Color("b34327" if detached else UI.NAVY))
	_reload.max_value=u.reload_ticks
	_reload.value=0 if detached or u.repair>0 else maxi(0,u.reload_ticks-left)

func refresh():
	queue_redraw()
	var focus:int=page.focus_i
	var selected:=focus>=0
	gauge.visible=selected
	amount.visible=selected
	report.visible=selected
	if _armor:
		_gun.visible=selected
		_reload.visible=selected
	if not selected:
		title.text="维修站"
		title.add_theme_color_override("font_color",Color(UI.NAVY))
		_attention=_next_patient()
		detail.text="点选单位查看耐久与体力" if page.sim.mode!=Modes.Id.DEFENSE else "点选泡泡塔查看耐久"
		if _armor:detail.text="点选坦克查看耐久和主炮装填"
		action.visible=_attention>=0
		action.disabled=false
		action.text="查看受损坦克" if _armor else "查看受损单位"
	else:
		var u:Dictionary=page.sim.units[focus]
		var cloud:bool=u.kind==4
		var person:bool=u.kind==1
		title.text=("蓝队" if u.team==0 else "红队")+"  ·  "+("加强云" if cloud and u.max_hp>Integrity.CLOUD else NAMES[u.kind])
		if _armor:
			title.text="%s · 坦克 %d"%["蓝队" if u.team==0 else "红队",u.serial]
			_update_gun(u)
		title.add_theme_color_override("font_color",TEAM[u.team].darkened(.13))
		amount.text="%s  %d / %d"%["体力" if person else ("生命" if cloud else "耐久"),u.hp,u.max_hp]
		if u.armor>0 or u.kind==0:amount.text+="    护甲 %d"%u.armor
		gauge.value=100.0*_ratio(u)
		_fill.bg_color=_hue(u)
		detail.text=_condition(u)
		action.visible=not cloud and u.active and not page.replaying and not page.sim.finished() and (not _blue_only or u.team==0)
		if _armor and u.team==1 and not page.replaying and not page.sim.finished() and u.repair==0:
			action.visible=true
			action.disabled=not page.sim.can_mark(focus)
			action.text="解除集火" if page.sim.marked==focus else "优先集火"
			if action.disabled:action.text="已下令"
		elif action.visible:
			action.disabled=not page.sim.can_service(focus)
			action.text="原地休息  ·  2 秒" if person else "原地维修  ·  2 秒"
			if _armor and u.respawn:action.text="回营重组中"
			elif u.repair>0:action.text="正在休息" if person else "正在维修"
			elif u.hp==u.max_hp:action.text="体力已满" if person else "耐久已满"
			elif action.disabled:action.text="已安排休息" if person else "已安排维修"

func _process(_dt):
	if page.sim==null:return
	var cam:Camera3D=page.stage.cam
	if page.playing or cam.transform!=_last_view or cam.size!=_last_size:
		_last_view=cam.transform
		_last_size=cam.size
		queue_redraw()

func _draw():
	if page.sim==null:return
	_placed.clear()
	_owners.clear()
	var focus:int=page.focus_i
	# Reserve the selected bar first, then damaged units, then full HP.
	if _armor and page.sim.marked>=0:
		var pawn:Dictionary=page.stage.pawns[page.sim.marked]
		var cam:Camera3D=page.stage.cam
		var center:=cam.unproject_position(pawn.root.position+Vector3.UP*.63)
		var radius:=maxf(20.0,1.38*size.y/cam.size)
		for direction in [Vector2.ONE,Vector2(-1,1),Vector2(1,-1),-Vector2.ONE]:
			var corner:Vector2=center+direction*radius
			var points:=PackedVector2Array([corner-Vector2.RIGHT*direction.x*radius*.40,corner,corner-Vector2.DOWN*direction.y*radius*.40])
			draw_polyline(points,INK,7,true)
			draw_polyline(points,Color("ffe333"),4,true)
	if focus>=0:_bar(page.sim.units[focus],true)
	for injured in [true,false]:
		for u in page.sim.units:
			if u.id!=focus and u.active and (u.hp<u.max_hp)==injured:_bar(u,false)

func _bar(u:Dictionary,selected:bool):
	if not u.active or u.max_hp<=0:return
	var a:Dictionary=page.stage.pawns[u.id]
	if not a.root.visible:return
	var cam:Camera3D=page.stage.cam
	var top:float=3.6 if u.kind==2 and a.has("turrets") else HEIGHT[u.kind]
	if u.load:top=maxf(top,3.2)
	var world:Vector3=a.root.position
	var pos:=cam.unproject_position(world)
	var height:=pos.y-cam.unproject_position(world+Vector3.UP*top).y
	# Leave room for the roof in a straight-down view as well.
	var radius:float=RADIUS[u.kind]
	pos.y-=maxf(height,0.0)+radius*sin(page.stage.pitch)*size.y/cam.size+10
	var w:=76.0 if selected else (46.0 if u.hp<u.max_hp or u.repair>0 else 34.0)
	var h:=7.0 if selected else 5.0
	if selected:pos.y=clampf(pos.y,105,size.y-110)
	pos=pos.round()
	var box:=Rect2(pos-Vector2(w*.5+8,8),Vector2(w+16,16))
	if not Rect2(Vector2.ZERO,size).encloses(box):return
	var available:=false
	for trial in 3:
		var taken:=false
		for r in _placed:
			if box.intersects(r):
				taken=true
				break
		if not taken:
			available=true
			break
		box.position.y-=17
	if not available:return
	_placed.append(box)
	_owners.append(u.id)
	var l:=box.get_center()+Vector2(-w*.5+5,0)
	var r:=l+Vector2(w,0)
	_pill(l-Vector2(10,0),r,h+6,Color.WHITE)
	_pill(l-Vector2(10,0),r,h+4,INK)
	draw_circle(l-Vector2(9,0),h*.62,TEAM[u.team],true,-1,true)
	if _ratio(u)>0:_pill(l,l.lerp(r,_ratio(u)),h,_hue(u))

func overlaps_bar(box:Rect2)->bool:
	for r in _placed:
		if box.intersects(r):return true
	return false

func pick(p:Vector2)->int:
	for i in _placed.size():
		if _placed[i].grow(2).has_point(p) and page.sim.units[_owners[i]].active:return _owners[i]
	return -1

func _pill(left:Vector2,right:Vector2,h:float,tint:Color):
	draw_line(left,right,tint,h)
	draw_circle(left,h*.5,tint,true,-1,true)
	draw_circle(right,h*.5,tint,true,-1,true)

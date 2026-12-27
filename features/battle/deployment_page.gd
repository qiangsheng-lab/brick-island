@abstract
extends "res://features/battle/battle_page.gd"
## Common unit placement and scoreboard for custom and historical scenarios.
const Snapshot = preload("res://core/simulation/battle_snapshot.gd")
const WeaponHud=preload("res://shared/ui/weapon_hud.gd")
const Placement = preload("res://core/maps/world_placement.gd")
const EXTRA_GROUND = ["浅滩","碎石","冰面"]

var kind := 0
var undo_stack := []
var _warned := false
var weapon_hud:WeaponHud
var info_panel:PanelContainer

@abstract func _place(index:int)
@abstract func _deployment_error(index:int)->String
@abstract func _sim_title()->String

func _snapshot()->Dictionary:
	return Snapshot.capture(board,_art(),host.rules(),host.stats,host.rules)

func _start_stroke():
	_warned=false

func _tap_board(index:int):
	_place(index)

func _hover_board(index:int):
	stage.select(index,0,index>=0 and not _deployment_error(index).is_empty())

func _refresh():
	stage.deploy(_art())
	host.save()
	_draw_hud()

func _reject(index:int,reason:String):
	# Touchscreens have no hover. Leave the rejected cell marked until
	# the next gesture and explain only once per stroke.
	if _warned:return
	_warned=true
	stage.select(index,0,true)
	host.toast(reason)

func _camera_tools():
	var p := _make_panel(hud,-80,143,-16,413 if sim!=null else 465,6)
	var col := UI.vbox(5)
	p.add_child(col)
	_act(col,"plus",func(): _zoom(1.26))
	_act(col,"minus",func(): _zoom(1/1.26))
	_act(col,"rotate",func(): stage.yaw+=PI/4; stage.update_camera())
	_act(col,"eye",func(): stage.pitch=1.558 if stage.pitch<1.45 else 0.88; stage.update_camera())
	if sim==null:
		_act(col,"hand",func(): panning=not panning; _draw_hud(),"","primary" if panning else "flat")
	_act(col,"reset",_recenter).tooltip_text="战场全景"
	_minimap()

func _choose_unit(u:int):
	kind=u
	panning=false
	_draw_hud()

func _sim_hud():
	integrity_hud=null
	if sim.mode!=Modes.Id.TRANSPORT and int(sim.snap.get("integrity",0))>0:
		integrity_hud=IntegrityHud.new()
		hud.add_child(integrity_hud)
		integrity_hud.setup(self)
	var panel:=_make_panel(hud,0,17,0,83,8)
	panel.anchor_left=0.5
	panel.anchor_right=0.5
	panel.offset_left=-306
	panel.offset_right=306
	var top:=_strip(panel)
	blue_label=_label(top,"蓝队  0",24,"246ce2",true)
	blue_label.custom_minimum_size.x=133
	blue_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(UI.spacer())
	time_label=_label(top,"00:00",22,"213453",true)
	top.add_child(UI.spacer())
	red_label=_label(top,"0  红队",24,"f46659",true)
	red_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	red_label.custom_minimum_size.x=133
	info_panel=_make_panel(hud,18,18,262,224,15)
	var c:=UI.vbox(5)
	info_panel.add_child(c)
	_label(c,("回放 · " if replaying else "")+_sim_title(),20,"213453",true)
	hint_label=_label(c,"",17,"527092")
	hint_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size.y=58
	unit_label=_label(c,"点选单位跟随",16,"246ce2")
	unit_label.custom_minimum_size.y=66
	unit_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	weapon_hud=WeaponHud.new()
	hud.add_child(weapon_hud)
	_playback_bar()
	_update_score()

func _update_score():
	if is_instance_valid(integrity_hud):integrity_hud.refresh()
	weapon_hud.refresh(sim.units,focus_i)
	blue_label.text="蓝队   %d"%sim.score[0]
	red_label.text="%d   红队"%sim.score[1]
	time_label.text=_format_time(sim.remaining())+"   /   %d 分"%sim.goal
	if sim.mode==Modes.Id.DEFENSE:
		time_label.text="第 %d / %d 波"%[sim.waves_sent,sim.goal]
		blue_label.text="收集   %d"%sim.score[0]
		red_label.text="%d / 5  漏过"%sim.score[1]
	if sim.mode==Modes.Id.TRANSPORT:
		red_label.text="工程队"
		time_label.text=_format_time(sim.remaining())+"   /   %d 批"%sim.goal
	if sim.mode==Modes.Id.FREE: time_label.text=_format_time(floori(float(sim.ticks)/10))
	hint_label.text=sim.last_event
	unit_label.text="点选单位查看状态\n拖动地图取消跟随"
	if focus_i>=0:
		var u:Dictionary=sim.units[focus_i]
		var title:String="云团" if u.kind==4 else Sim.UNITS[u.kind]
		var pawn:Dictionary=stage.pawns[focus_i]
		var velocity:float=pawn.from.distance_to(pawn.target)/Sim.STEP if u.active else 0.0
		var state:String=u.state if u.active else "已离场"
		if u.active and u.kind in [0,1,3]:
			var tile:=int(sim.board.tiles[roundi(u.pos.z)*sim.n+roundi(u.pos.x)])%20
			var label:String=EXTRA_GROUND[tile-Sim.SHALLOW] if tile>=Sim.SHALLOW else Sim.BRUSHES[tile]
			state=label+" "+state
		unit_label.text="%s%s  ·  %s\n速度 %.1f 格/秒  ·  得分 %d"%["蓝队" if u.team==0 else "红队",title,state,velocity,u.delivered]

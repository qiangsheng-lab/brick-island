extends "res://features/battle/battle_page.gd"
## A separate board, playback and tactical controls. Only read the active
## profile's sound setting. No tank, order or battle overwrites a saved work.
const FieldSelector=preload("res://features/battle/field_selector.gd")
const Battle=preload("res://core/simulation/armor_sim.gd")
const CommandBoard=preload("res://features/armor/command_board.gd")
const INK=["1c69dc","dc4941"]
const TIPS=[
	"中线道路平坦。两翼需涉水，适合在浅滩前下达突击指令。",
	"碎石和泥地会拖慢履带。中线公路更快，留意侧面的火力。",
	"冰面上容易打滑。抢先通过两翼冰坪，支援中央信标。"]
const FORM_TIPS=[
	"速度与防护均衡，适合观察三路战况。",
	"车壳更厚，主炮更强，行驶和装填较慢。",
	"装甲较薄，抢点快，能更快装好下一发。"]
var field_size:=Sim.DEFAULT_FIELD
var field:=0
var force:=1
var formation:=0
var rival:=0
var _setup_data:Dictionary
var _replay:Dictionary={}
var _lines:=[]
var _charge:Label
var _ready_bar:ProgressBar
var _intel:Label

func setup(controller,section:String="armor"):
	host=controller
	tab=section
	_prepare()
	_setup_stage()
	_overview()

func nav_state()->Dictionary:
	return {"field_size":field_size,"field":field,"force":force,"formation":formation,"rival":rival}

func restore_nav(state:Dictionary):
	field_size=Sim.field_size(state)
	field=clampi(int(state.get("field",0)),0,Battle.Fields.NAMES.size()-1)
	formation=clampi(int(state.get("formation",0)),0,Battle.FORMS.size()-1)
	rival=clampi(int(state.get("rival",field)),0,Battle.FORMS.size()-1)
	_pick(1,clampi(int(state.get("force",1)),0,2))

func _prepare():
	_setup_data=Battle.scenario(field,force,formation,rival,field_size)
	board=_setup_data.map
	panning=true

func _art()->Dictionary:
	return _setup_data

func _resize():
	canvas.offset_left=0 if sim!=null else 402
	_viewport_changed.call_deferred()

func _viewport_changed():
	super._viewport_changed()
	if focus_i<0 and stage.n>0 and stage.is_inside_tree():_overview()

func _overview():
	# A replay can be a different size from the selected next battle.
	var n:=float(stage.n)
	var mid:=(n-1)*.5
	stage.focus=Vector3(mid,0,mid)
	var wide:=n>=Sim.DEFAULT_FIELD
	stage.yaw=.035 if sim!=null or wide else .10
	stage.pitch=.80 if sim!=null or wide else .84
	# The rear column at the southern ford needs a clear touch target
	# above the minimap, even with all 24 tanks on a 16:10 tablet.
	if sim==null and stage.n==Sim.EXPEDITION_FIELD:stage.pitch=.68
	var aspect:=canvas.size.x/maxf(1,canvas.size.y)
	var span:=maxf(.865 if wide else .825,1.125/maxf(1,aspect))
	if sim!=null:span=maxf(.825,canvas.size.y/maxf(1.0,canvas.size.x-466))
	stage.zoom=(sin(stage.pitch)*1.04+.36)/span
	stage.update_camera()

func _recenter():
	focus_i=-1
	_overview()
	if sim!=null:_update_score()

func cancel_tool()->bool:
	if super.cancel_tool():return true
	host.return_page()
	return true

func _draw_hud():
	host._clear(hud)
	stage.select(-1)
	_lines.clear()
	if sim==null:_plan()
	else:_sim_hud()
	var tools:=UI.vbox(5)
	_make_panel(hud,-80,138,-16,407,6).add_child(tools)
	_act(tools,"plus",_zoom.bind(1.26))
	_act(tools,"minus",_zoom.bind(1/1.26))
	_act(tools,"rotate",func():stage.yaw+=PI/4;stage.update_camera())
	_act(tools,"eye",func():stage.pitch=1.558 if stage.pitch<1.45 else .8;stage.update_camera())
	_act(tools,"reset",_recenter).tooltip_text="战场全景"
	_minimap()

func _choice(parent:Control,what:int,values:Array,active:int):
	var row:=_strip(parent)
	for i in values.size():
		var button:=_button(row,values[i],_pick.bind(what,i),"primary" if i==active else "soft",0,53,18)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if what==3:
			for state in ["normal","pressed","hover"]:
				var style:=button.get_theme_stylebox(state) as StyleBoxFlat
				style.bg_color=Color("e44e43" if state=="normal" else "cb3934") if i==active else Color("ffebe9" if state=="normal" else "ffdad7")
				button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color.WHITE if i==active else Color(INK[1]))

func _field_size(n:int):
	if n==field_size:return
	field_size=n
	_pick(1,force)

func _pick(what:int,value:int):
	match what:
		0:
			field=value
			rival=field
		1:force=value
		2:formation=value
		3:rival=value
	host.save()
	_prepare()
	if what in [0,1]:
		stage.load_world(board)
		stage.deploy(_art())
		_overview()
	_draw_hud()

func _words(parent:Control,words:String,width:float,sz:=17,ink:="465e7e")->Label:
	var l:=_label(parent,words,sz,ink)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x=width
	return l

func _plan():
	var col:=UI.vbox(11)
	_make_panel(hud,16,16,400,-16,18).add_child(col)
	var title:=_strip(col)
	_label(title,"坦克布阵",27,UI.NAVY,true)
	title.add_child(UI.spacer())
	_act(title,"help",_guide,"玩法","soft")
	var brief:=UI.panel("1d3757",15,15)
	col.add_child(brief)
	var intro:=UI.vbox(6)
	brief.add_child(intro)
	_label(intro,"三线争夺    /    先得 %d 分"%Battle.GOAL,21,"ffffff",true)
	_label(intro,"每占一处每秒 +1 分，击退一辆 +1 分",17,"c9e7ff")
	_label(col,"选择战场",19,UI.NAVY,true)
	_choice(col,0,Battle.Fields.NAMES,field)
	_label(col,"双方规模",19,UI.NAVY,true)
	_choice(col,1,["6 对 6","9 对 9","12 对 12"],force)
	_label(col,"蓝队编队",19,INK[0],true)
	_choice(col,2,Battle.FORMS,formation)
	var spec:Dictionary=Battle.GRADES[formation]
	var info:=UI.panel("edf5ff",12,13)
	col.add_child(info)
	var data:=UI.vbox(5)
	info.add_child(data)
	_label(data,"车速 %.2f 格/秒    威力 %d    装填 %.1f 秒"%[spec.speed,spec.power,spec.reload*.1],16,"1852ae",true)
	_words(data,FORM_TIPS[formation],300,16)
	_label(col,"红队编队   ·   电脑指挥",19,INK[1],true)
	_choice(col,3,Battle.FORMS,rival)
	_expand(col)
	var buttons:=_strip(col)
	var last:=_act(buttons,"reset",_begin.bind(true),"上局回放","soft",58)
	last.disabled=_replay.is_empty()
	_button(buttons,"开始对抗",_begin.bind(false),"orange",0,62,23)
	var top:=_strip(_make_panel(hud,424,17,1055,79,7))
	var sizes:=FieldSelector.new()
	sizes.setup(field_size,_field_size)
	top.add_child(sizes)
	top.add_child(UI.spacer())
	_label(top,board.name+"  ·  "+Sim.WEATHER[board.weather]+"  ",18,UI.NAVY,true)
	var tip:=_strip(_make_panel(hud,424,-80,1076,-18,9))
	_label(tip,"地形",18,UI.BLUE,true)
	_label(tip,TIPS[field],17,"30577c",true)

func _guide():
	var col:=_popup("钢铁洪流   ·   指挥手册")
	for pair in [
		["看信标，赢积分","你指挥蓝队。每条战线有两列车道，靠近信标的可行动坦克多的一方推动占领进度，进度满格后每秒得 1 分。击退一辆再得 1 分。先到 60 分获胜，90 秒时比分高的一队获胜。"],
		["选一路突击","点 A、B 或 C，让这一路的蓝队车速提高 30%，装填加快 50%，效果持续 5 秒。每隔 12 秒可以再下令。也可以暂停后选择。"],
		["观察炮塔和装甲","点红车再选「优先集火」，蓝队会优先攻击黄框内的目标。射程为 8.5 格，岩石和树木会挡住跨线射击。侧击威力增加 4 点。"],
		["把握维修时机","点受损蓝车可原地维修 2 秒。维修时不能开火或争夺信标，还会挡住后车。被击退的坦克回营重组 4 秒，等车道空出来再出发。"]]:
		_label(col,pair[0],20,UI.BLUE,true)
		_words(col,pair[1],510,18)
	_button(col,"知道了",_close_popup,"primary",0,53)

func _begin(replay:bool):
	if replay and _replay.is_empty():return
	_close_popup()
	var data:=_replay.duplicate(true) if replay else _setup_data.duplicate(true)
	var running:=Battle.new()
	running.start(data)
	if not replay:
		_replay=data
		host.earn("battle")
	panning=false
	painting=false
	_touches.clear()
	_multi=false
	_run_sim(running,replay)
	_overview()

func _stop():
	panning=true
	super._stop()
	_overview()

func _meter(parent:Control,h:int,tint:String)->ProgressBar:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.step=.1
	bar.custom_minimum_size.y=h
	bar.add_theme_stylebox_override("background",UI.box("dbe8f6",5))
	bar.add_theme_stylebox_override("fill",UI.box(tint,5))
	parent.add_child(bar)
	return bar

func _sim_hud():
	integrity_hud=IntegrityHud.new()
	hud.add_child(integrity_hud)
	integrity_hud.setup(self)
	var score:=_make_panel(hud,0,17,0,86,10)
	score.anchor_left=.5
	score.anchor_right=.5
	score.offset_left=-291
	score.offset_right=291
	var row:=_strip(score)
	blue_label=_label(row,"",25,INK[0],true)
	row.add_child(UI.spacer())
	time_label=_label(row,"",21,UI.NAVY,true)
	row.add_child(UI.spacer())
	red_label=_label(row,"",25,INK[1],true)
	var col:=UI.vbox(10)
	_make_panel(hud,16,17,263,441,14).add_child(col)
	var heading:=_strip(col)
	_label(heading,("回放" if replaying else "钢铁洪流"),23,UI.NAVY,true)
	heading.add_child(UI.spacer())
	_act(heading,"help",_guide,"玩法","soft",44)
	_charge=_label(col,"",17,UI.BLUE,true)
	_ready_bar=_meter(col,7,"2970ee")
	for j in 3:
		var line:=_strip(col)
		var button:=_button(line,Battle.LANES[j],_command.bind(j),"primary",92,53,17)
		var data:=UI.vbox(5)
		data.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(data)
		var owner:=_label(data,"",16,UI.NAVY,true)
		var progress:=_meter(data,9,"8c9eb2")
		_lines.append([button,owner,progress])
	_intel=_label(col,"",16,"435f7c",true)
	var council:=_act(col,"map",CommandBoard.open.bind(self),"三线态势","soft",52)
	council.accessibility_description="暂停观察三路车数、地形和信标，再决定哪一路突击"
	unit_label=_words(_make_panel(hud,16,459,263,546,14),"",209,17)
	_playback_bar()
	_update_score()

func inspect_lane(lane:int):
	if not sim or not is_instance_valid(_modal):return
	_close_popup()
	if not _prior_camera.is_empty():_leave_closeup()
	stage.zoom=maxf(stage.zoom,float(sim.n)/15.)
	var z:int=Battle.Fields.lanes(sim.n)[lane]
	locate(z*sim.n+sim.n/2)

func send_lane(lane:int):
	if not sim or not is_instance_valid(_modal) or replaying or not sim.ready():return
	_command(lane)
	_close_popup()

func _command(lane:int):
	if not replaying and sim.issue(lane):_update_score()

func _update_score():
	if sim==null or _lines.size()!=3:return
	integrity_hud.refresh()
	blue_label.text="  蓝队  %d"%sim.score[0]
	red_label.text="%d  红队  "%sim.score[1]
	time_label.text="%s     /     %d 分"%[_format_time(sim.remaining()),sim.goal]
	_intel.text="击退    蓝 %d    /    红 %d"%[sim.knockouts[0],sim.knockouts[1]]
	var can:bool=not replaying and sim.ready()
	var wait:=maxi(0,sim.ready_at[0]-1-sim.ticks)
	_ready_bar.value=100.0*(1.0-float(wait)/Battle.CHARGE)
	_charge.text="点选一路突击   ·   5 秒" if can else ("指令充能   %.1f 秒"%(wait*.1) if wait else "已下令")
	if replaying:_charge.text="指令回放   ·   "+sim.board.name
	if sim.active_lane[0]>=0:
		_charge.text=Battle.LANES[sim.active_lane[0]]+"突击   %.1f 秒"%((sim.boost_until[0]-sim.ticks)*.1)
	for j in 3:
		var seat:int=sim.owners[j]
		var amount:int=sim.control[j]
		var line:Array=_lines[j]
		line[0].disabled=not can
		var tag:String=["蓝队","红队","争夺"][2 if seat==-1 else seat]
		if seat==-1 and amount!=0:tag="蓝方" if amount>0 else "红方"
		line[1].text=tag+"  %d%%"%absi(amount)
		line[0].text=Battle.LANES[j]+(" ↑" if sim.active_lane[0]==j else "")
		var tint:=INK[0] if amount>0 else (INK[1] if amount<0 else "6a7f96")
		line[1].add_theme_color_override("font_color",Color(tint))
		line[2].value=absi(amount)
		line[2].get_theme_stylebox("fill").bg_color=Color(tint)
	if sim.active_lane[1]>=0:_intel.text+="   红攻 "+"ABC"[sim.active_lane[1]]
	unit_label.text="点蓝车维修，点红车集火\n拖动战场取消跟随"
	if focus_i>=0:
		var u:Dictionary=sim.units[focus_i]
		var state:String="回营重组" if u.respawn else ("原地维修" if u.repair>0 else u.state)
		unit_label.text="%s坦克 %d  ·  %s\n%s  ·  %s"%["蓝队" if u.team==0 else "红队",u.serial,Battle.LANES[u.lane],Battle.FORMS[int(sim.snap.teams[u.team].formation)],state]

func _round_result():
	if not replaying and sim.outcome==Battle.Outcome.BLUE_WIN:host.earn("armor")
	var col:=_popup(sim.result+"    ·    "+sim.board.name)
	_label(col,"蓝队  %d     /     %d  红队"%sim.score,26,UI.NAVY,true)
	for side in 2:
		var side_name:String="蓝队" if side==0 else "红队"
		var total:=0
		var fixed:=0
		for u in sim.units:
			if u.team==side:
				total+=u.drops
				fixed+=u.restores
		_label(col,side_name+"  ·  "+Battle.FORMS[int(sim.snap.teams[side].formation)],20,INK[side],true)
		_label(col,"占点 %d 分   ·   击退 %d 辆   ·   脱落 %d 件   ·   恢复 %d 次"%[sim.occupied[side],sim.knockouts[side],total,fixed],17)
	_words(col,"用时 %.1f 秒。回放时可以暂停或跟随单车，观察突击和维修如何改变战局。"%(sim.ticks*.1),448)
	var choices:=_strip(col)
	_button(choices,"上局回放",_begin.bind(true),"soft",0,55)
	_button(choices,"战后复盘",study.open.bind(self,2),"dark",0,55)
	_button(choices,"返回布阵",_stop,"primary",0,55)

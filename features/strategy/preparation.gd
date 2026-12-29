extends RefCounted
## Shared setup, with the source and objective owned by the entry screen.
const UI=preload("res://shared/ui/ui.gd")
const Game=preload("res://core/strategy/strategy_sim.gd")
const Records=preload("res://core/strategy/records.gd")
const Arena=preload("res://core/strategy/strategy_map.gd")
const FieldSelector=preload("res://features/battle/field_selector.gd")
const Fields=Game.Front.Missions.Fields
const M=Game.Modes
const R=Game.R
var p
var chapter:=0
var field:=0
var field_size:=Game.DEFAULT_FIELD
var mode:=0
var level:=0
var slot:=-1
var personal:={}
var error:=""
var last:={}
var preview:Game

func setup(page,state:Dictionary):
	p=page
	var prefs=p.host.progress("strategy").get(p.tab,{})
	if not prefs is Dictionary:prefs={}
	var options:Dictionary=prefs.duplicate()
	options.merge(state,true)
	level=Records.choice(options,"level",3)
	field_size=Game.field_size(options)
	chapter=Records.choice(options,"chapter",6)
	field=Records.choice(options,"field",3)
	if p.tab=="battle":
		if not p.host.data.world.has("tiles"):
			p.host.data.world=Game.create_map(Game.DEFAULT_FIELD)
			p.host.save()
		mode=Records.choice(options,"mode",M.TITLES.size(),p.host.data.world.mode)
	if state.has("slot"):slot=Records.choice(state,"slot",p.host.saved_versions().size(),-1)
	last=p.host.progress("strategy_"+p.tab)
	if not Records.valid(last,p.tab):last={}
	prepare()

func nav_state()->Dictionary:
	var settings:={"level":level,"slot":slot,"field_size":field_size}
	match p.tab:
		"campaign":settings.chapter=chapter
		"armor":settings.field=field
		_:settings.mode=mode
	return settings

func prepare():
	var source:Dictionary
	match p.tab:
		"campaign":source=Fields.create(chapter,field_size)
		"armor":source=Arena.Armor.create(field,field_size)
		_:
			source=p.host.data.world.duplicate(true)
			source.mode=mode
			source.units=[]
			for key in ["armor","armor_index","battlefield","mines","posts","spawns","flags"]:source.erase(key)
	var result:=Arena.make(source)
	error=result.error
	p.board=result.get("map",source)
	preview=null
	if personal.is_empty():_pick_work()
	if error.is_empty():
		preview=Game.new()
		preview.start(Game.snapshot(p.board,level,personal))

func _pick_work():
	var work:Dictionary=p.host.data if slot<0 else p.host.saved_versions()[slot].work
	personal=R.personal(work)

func reload(new_terrain:=true):
	p._close_popup()
	var settings:Dictionary=p.host.progress("strategy")
	var config:=nav_state()
	config.erase("slot") # Saved version positions can change after deletion.
	config.enabled=true
	settings[p.tab]=config
	p.host.save_progress("strategy",settings)
	if new_terrain:
		prepare()
		p.stage.load_world(p.board)
		p.stage.remove_pawns()
	p._draw_hud()

func change(key:String,i:int):
	set(key,i)
	if key=="slot":_pick_work()
	reload(key not in ["level","slot"])

func _choose():
	var col=p._popup({"campaign":"选择战役","armor":"选择战场","battle":"选择推演任务"}[p.tab])
	var choices:Array={"campaign":Fields.NAMES,"armor":Arena.Armor.NAMES,"battle":M.TITLES}[p.tab]
	var prop:String={"campaign":"chapter","armor":"field","battle":"mode"}[p.tab]
	for i in choices.size():
		var notes:String
		match p.tab:
			"campaign":
				var mark:=Records.best(p.host.progress("strategy"),{"battlefield":i,"mode":Fields.MODES[i],"n":field_size},level)
				notes=Game.Front.Missions.MISSIONS[i].task+"    "+p.study.practice.entry(p.host,i,true)+"    "+("★".repeat(mark)+"☆".repeat(3-mark))
			"armor":notes=["树林与浅滩","碎石与油田","冰道与港口"][i]
			_:notes=Game.Front.BRIEF[i]
		var b=p._button(col,"%s    ·    %s"%[choices[i],notes],change.bind(prop,i),"primary" if get(prop)==i else "soft",0,64)
		b.tooltip_text=choices[i]

func _roster():
	var col=p._popup("挑选一辆自己的车")
	p._label(col,"车辆工厂可以生产这件作品。动力、武器和程序沿用拼装时的设置。",18)
	var versions:Array=p.host.saved_versions()
	var list:=ScrollContainer.new()
	list.custom_minimum_size=Vector2(600,clampi(64*(versions.size()+1),90,424))
	col.add_child(list)
	var rows:=UI.vbox(7)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_child(rows)
	for i in range(-1,versions.size()):
		var title:String="当前作品 · "+p.host.data.title if i<0 else versions[i].name+"   "+versions[i].stamp
		var b=p._button(rows,title,change.bind("slot",i),"primary" if slot==i else "soft",0,54)
		b.clip_text=true
	p._button(col,"去拼装车间",p.host.go.bind("build"),"dark")

func _briefing():
	var col=p._popup("战役简报" if p.tab=="campaign" else "行动目标")
	p._label(col,Game.Front.brief(p.board),22,UI.NAVY,true)
	if p.tab=="campaign":
		var mission:=Game.Front.Missions.mission(chapter,field_size)
		p._label(col,mission.year+"    "+p.board.name,19,UI.BLUE,true)
		var story=p._label(col,mission.story,19)
		story.custom_minimum_size.x=576
		story.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		p._label(col,"本关的积木对抗和天气变化为游戏设定。",16,"597595")
		var details:=[]
		for change_at in mission.events:
			details.append("%d 秒%s"%[change_at[0]*7,{"red":"红队增援","rain":"降雨","sun":"放晴"}[change_at[1]]])
		if not details.is_empty():p._label(col,"战况预告    "+"    ·    ".join(details),18,UI.BLUE)
		p._label(col,"赢得对局获一星，每完成一个额外目标再得一星。",18)
		for target in Game.Front.challenges(p.board):p._label(col,"★   "+target,19,"a35a00",true)
	match int(p.board.mode):
		M.Id.CAPTURE:p._label(col,"让单位进入标记圈。人数占优时旗帜变色，守住才能持续得分。",18)
		M.Id.DEFENSE:p._label(col,"45 秒后出现第一波。派工程队到路边建塔，堵住云团汇合的桥头。",18)
		M.Id.TRANSPORT:p._label(col,"运输车会自动往返。派队占领两座补给站，为第二、三段桥供料。",18)
		M.Id.CRYSTAL:p._label(col,"每方每 50 秒可领取一批物资。用战车护送，避免运输车被拦下。",18)
	p._button(col,"明白了",p._close_popup,"primary",0,56)

func _size_buttons(col):
	if p.tab=="battle":
		p._button(col,"编辑地图与战略地标",p.host.go.bind("map"),"soft",0,49)
	else:
		var sizes:=FieldSelector.new()
		col.add_child(sizes)
		sizes.setup(field_size,func(n:int):change("field_size",n),true,"紧凑")

func draw():
	if preview!=null:p.stage.apply_sim(preview)
	p.stage.yaw=.15
	p.stage.pitch=.97
	p.stage.zoom=1.04
	p.stage.update_camera()
	var panel=p._make_panel(p.hud,16,16,396,-16,19)
	var col:=UI.vbox(10)
	panel.add_child(col)
	var title=p._strip(col)
	p._label(title,"战前准备",27,UI.NAVY,true)
	title.add_child(UI.spacer())
	p._button(title,"怎么玩",p.guide.help,"soft",100,48,17)
	var head:String=p.board.name
	if p.tab=="battle":head=M.TITLES[mode]
	var pick=p._button(col,head+"     ▾",_choose,"primary",0,60,23)
	pick.tooltip_text="选择战场" if p.tab!="battle" else "选择任务"
	_size_buttons(col)
	var brief=p._label(col,error if not error.is_empty() else Game.Front.brief(p.board),18,"b73932" if not error.is_empty() else UI.NAVY,true)
	brief.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	brief.custom_minimum_size.y=54
	var summary=p._strip(col)
	p._button(summary,"战役简报" if p.tab=="campaign" else "任务说明",_briefing,"soft",0,48)
	p._button(summary,"战场课堂",p.study.open.bind(p),"dark",0,48).disabled=preview==null
	if p.tab=="campaign":
		var stars:=Records.best(p.host.progress("strategy"),p.board,level)
		p._label(summary,"★".repeat(stars)+"☆".repeat(3-stars),26,"ec8d14",true)
	p._expand(col)
	p._label(col,"对局难度",18,"597595",true)
	var row=p._strip(col)
	for i in 3:p._button(row,Game.DIFFICULTY[i],change.bind("level",i),"dark" if level==i else "soft")
	p._label(col,"工厂自选车   ·   另有五款预设车",18,"597595",true)
	var work=p._button(col,personal.title.left(13)+"    ›",_roster,"soft",0,50)
	work.clip_text=true
	work.tooltip_text="挑选作品"
	if not personal.fault.is_empty():
		var reason=p._label(col,personal.fault,16,"be5020")
		reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		p._button(col,"去车间检查动力",p.host.go.bind("build"),"soft")
	else:p._label(col,"生产需要 %d 积木    ·    %d 秒"%[personal.cost,R.TIME.custom/10],16,"147e6c")
	p._expand(col)
	var start=p._button(col,"开始指挥",p._begin.bind(false),"orange",0,62,23)
	start.disabled=not error.is_empty()
	var replay=p._button(col,"上局回放" if last.is_empty() else "上局回放    ·    "+str(last.map.name).left(10),p._begin.bind(true),"soft",0,50)
	replay.disabled=last.is_empty()
	replay.tooltip_text="上局回放"
	var info=p._make_panel(p.hud,416,16,-18,72,12)
	var line=p._strip(info)
	p._label(line,"%s   /   %d × %d   ·   %s"%[p.board.name.left(13),p.board.n,p.board.n,Game.WEATHER[p.board.weather]],18,UI.NAVY,true)
	line.add_child(UI.spacer())
	p._label(line,"橙色积木堆供采集      绿色补给站可占领",17,"45698f")
	if p.tab=="campaign":
		info.offset_bottom=84
		line.add_child(UI.spacer())
		p.study.entry(p,line,chapter,true).disabled=preview==null
	p.camera_tools()

extends Control
## Local hide-and-seek. The family profile stores the construction set, never the round.
const UI=preload("res://shared/ui/ui.gd")
const Rules=preload("res://features/hide_seek/seek_rules.gd")
const Atlas=preload("res://features/hide_seek/seek_map.gd")
const Tile=preload("res://features/hide_seek/seek_tile.gd")
const CATS=[preload("res://assets/seek/cat0.png"),preload("res://assets/seek/cat1.png"),preload("res://assets/seek/cat2.png")]
const NAMES=["橘子","蓝莓","桃桃"]
const MODES=["我来找","我来藏","亲子轮流"]
const LAND=["松树林","小木屋","履带车","双塔城堡","我的图案","工坊作品"]
const ROWS=["A","B","C"]
const PICK_CAT=-2
const FREE=-1
var host
var atlas:=Atlas.new()
var sim:=Rules.new()
var plan:Dictionary
var mode:=-1
var phase:="choose"
var route:=FREE
var active:=-1
var paint:=0
var _saved_layout:Array=[]
var message:=""
var stage:Control
var side:VBoxContainer
var area:=Vector2(1440,812)

func setup(controller):
	host=controller
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas.setup(host)
	area=size.clamp(Vector2(1440,812),Vector2(1712,944))
	resized.connect(_resize)
	_render()

func _resize():
	var target:=size.clamp(Vector2(1440,812),Vector2(1712,944))
	if area!=target:
		area=target
		_render()
	stage.position=(size-area)*.5
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("c1e6fd"))
	for k in 2:
		var x:=size.x*k+(-60 if k else 20)
		var y:=size.y*(.19 if k==0 else .30)
		for item in [[0,0,34],[39,-18,53],[97,0,36]]:
			draw_circle(Vector2(x+item[0],y+item[1]),item[2],Color("e9f7ff"))
	draw_rect(Rect2(0,size.y*.73,size.x,size.y*.27),Color("81d3db"))
	draw_rect(Rect2(0,size.y*.86,size.x,size.y*.14),Color("6dd1b6"))
	var socket:=Atlas.socket()
	for y in range(int(size.y*.86)+20,int(size.y),37):
		for x in range(18,int(size.x),48):
			draw_texture_rect(socket,Rect2(x-9,y-6,18,14),false,Color("ffffffa0"))

func round_active()->bool:
	return phase not in ["choose","end"]

func _clear_round():
	host.close_dialog()
	mode=-1
	active=-1
	message=""
	route=FREE
	sim=Rules.new()
	plan={}

func _reset(m:=-1):
	_clear_round()
	mode=m
	if m<0: phase="choose"
	elif m==0:
		phase="hunt"
		plan=Rules.random_plan()
		sim.start(plan)
	else:
		phase="hide"
		plan={"spots":[null,null,null],"move":null}
	_render()
	host.refresh_header()

func _edit_map():
	_clear_round()
	atlas.begin_edit()
	_saved_layout=[atlas.tiles.duplicate(),atlas.pattern.duplicate()]
	paint=0
	phase="edit"
	_render()
	host.refresh_header()

func _discard_map():
	atlas.discard()
	_reset()

func _has_progress()->bool:
	match phase:
		"edit": return [atlas.tiles,atlas.pattern]!=_saved_layout
		"hide": return plan.spots.count(null)<3
		"hunt":
			var v:=sim.view()
			return mode==2 or not v.opened.is_empty() or v.listenRow!=null
		"bot","handoff": return true
	return false

func _leave(restart:=false):
	var editing:=phase=="edit"
	var leave:Callable=_discard_map if editing else _reset.bind(mode if restart else -1)
	if not _has_progress():
		leave.call()
		return
	var title:="退出搭地图？" if editing else ("重新开始？" if restart else "退出本局？")
	var box:VBoxContainer=host.popup(title,570)
	box.add_child(UI.label("离开后，没保存的地图修改会丢失。" if editing else "本局的藏身处和搜索进度会清空，搭好的地图会保留。"))
	var line:=UI.hbox(12)
	box.add_child(line)
	_btn(line,"继续搭地图" if editing else "继续游戏",host.close_dialog,"primary")
	_btn(line,"放弃修改" if editing else ("重新开始" if restart else "退出本局"),leave)

func cancel_tool()->bool:
	if phase=="choose": return false
	if route!=FREE: _cancel_route()
	else: _leave()
	return true

func _coord(i:int)->String:
	return ROWS[i/4]+str(i%4+1)

func _tile_pressed(i:int):
	match phase:
		"edit":
			atlas.set_tile(i,paint)
			_render(i)
		"hide":
			_place(i)
			_render(i)
		"hunt","bot":
			if i in sim.view().opened:
				active=i
				message=""
				_render()
			elif phase=="hunt": _search(i)

func _place(i:int):
	message=""
	var cat:int=plan.spots.find(i)
	if route!=FREE:
		if cat>=0:
			if Rules.neighbors(i).all(func(p):return p in plan.spots):
				message="旁边没有空格，请选另一只猫。"
				route=PICK_CAT
			else: route=cat
		elif route>=0 and i in Rules.neighbors(plan.spots[route]):
			plan.move={"cat":route,"to":i}
			route=FREE
			message="搬家指令已装好！"
		else: message="先选猫咪，再点相邻空格上的加号。"
	elif cat>=0:
		plan.spots[cat]=null
		if plan.move!=null and plan.move.cat==cat: plan.move=null
		message="给"+NAMES[cat]+"换个藏身处吧。"
	elif null in plan.spots:
		if plan.move!=null and plan.move.to==i: plan.move=null
		plan.spots[plan.spots.find(null)]=i
	else: message="三只都藏好了。点一只猫可以把它抱出来。"

func _program():
	message=""
	route=PICK_CAT
	_render()

func _cancel_route():
	message=""
	route=FREE
	_render()

func _start():
	if not sim.start(plan): return
	phase="bot" if mode==1 else "handoff"
	message=""
	_render()

func _ready_to_find():
	phase="hunt"
	_render()

func _robot():
	if phase=="bot": _search(Rules.choose(sim.view()))

func _search(i:int):
	if not sim.search(i): return
	active=i
	var v:=sim.view()
	var hit:int=v.found.find(i)
	message="找到"+NAMES[hit]+"啦！" if hit>=0 else _coord(i)+" 里没有猫。"
	if v.status!="playing":
		if mode==0 and v.status=="won" and host.has_method("earn"):host.earn("seek")
		phase="end"
		host.refresh_header()
	elif v.opened.size()==Rules.MOVE_TURN:
		if phase=="bot": sim.listen(randi_range(0,2))
		message+="搬家时间到，脚印和声音已刷新。"
	if hit>=0: _melody([1.16,1.43,1.73])
	_render(i)

func _melody(notes:Array):
	for pitch in notes:
		await get_tree().create_timer(.12,false).timeout
		if not is_inside_tree():return
		host.click(pitch)

func _listen(row:int):
	host.close_dialog()
	if not sim.listen(row):return
	var count:int=sim.view().listenCount
	var notes:Array=[.68] if not count else []
	for k in count: notes.append(1.38)
	_melody(notes)
	_render()

func _image(parent:Control,tex:Texture2D,dim:Vector2)->TextureRect:
	var t:=TextureRect.new()
	t.texture=tex
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size=dim
	t.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func _btn(parent:Control,txt:String,cb:Callable,style:="soft",ico:="",h:=55,sz:=20)->Button:
	var b:=UI.btn(txt,cb,style,sz) if ico.is_empty() else UI.action(ico,cb,txt,style,24,sz)
	b.custom_minimum_size.y=h
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

func _spread(parent:Control):
	var s:=Control.new()
	s.size_flags_vertical=SIZE_EXPAND_FILL
	s.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(s)

func _render(flash:=-1):
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	stage=Control.new()
	add_child(stage)
	stage.size=area
	stage.position=(size-area)*.5
	if phase=="choose":
		_choose_mode()
		return
	if phase=="handoff":
		_handoff()
		return
	_top()
	var v:=sim.view()
	_board(v,flash)
	var card:=UI.panel("fffefa",23,28)
	stage.add_child(card)
	UI.place(card,area.x-424,96,396,area.y-124)
	side=UI.vbox(12)
	card.add_child(side)
	match phase:
		"edit": _palette()
		"hide": _hide_side()
		"end": _result(v)
		_: _hunt_side(v)
	var hint:=UI.panel("f9fffd",15,19)
	stage.add_child(hint)
	UI.place(hint,28,area.y-99,area.x-478,70)
	var line:=UI.hbox(13)
	hint.add_child(line)
	var symbol:=_image(line,UI.icon("code" if phase in ["hide","end"] else ("map" if phase=="edit" else "search"),40),Vector2(40,40))
	symbol.modulate=Color(UI.BLUE)
	line.add_child(UI.label(_hint(v),20,"315074",true))

func _choose_mode():
	var top:=(area.y-620)*.5
	var title:=UI.label("今天怎么玩？",45,"153f6d",true)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(title)
	UI.place(title,0,top,area.x,68)
	var hints:=["跟着脚印，7 次内找齐 3 只猫","藏好小猫，看看机器人能找到几只","一个人藏，一个人找，轮流玩"]
	for m in MODES.size():
		var card:=UI.btn(MODES[m],_reset.bind(m),"white",34)
		card.add_theme_font_override("font",UI.BOLD)
		card.accessibility_description=hints[m]
		for state in ["normal","hover","pressed"]:
			var style:=UI.box("ffffff",28,["3c86ef","ef8c2e","9163da"][m] if state!="normal" else "ffffff",4,13)
			style.content_margin_top=194
			style.shadow_color=Color("1b619b32")
			card.add_theme_stylebox_override(state,style)
		stage.add_child(card)
		UI.place(card,area.x*.5-612+m*418,top+102,388,407)
		var art:=Panel.new()
		art.mouse_filter=MOUSE_FILTER_IGNORE
		art.add_theme_stylebox_override("panel",UI.box(["def2ff","fff0d2","efe4ff"][m],21))
		card.add_child(art)
		UI.place(art,14,14,360,249)
		# The illustrations are fixed scenery, independent of the private board.
		if m==0:
			UI.place(_image(art,atlas.texture(1),Vector2.ZERO),8,12,286,199)
			UI.place(_image(art,CATS[0],Vector2.ZERO),174,58,176,184)
		elif m==1:
			UI.place(_image(art,CATS[1],Vector2.ZERO),25,16,184,188)
			UI.place(_image(art,atlas.texture(0),Vector2.ZERO),82,52,264,186)
		else:
			UI.place(_image(art,CATS[0],Vector2.ZERO),12,16,202,206)
			UI.place(_image(art,CATS[2],Vector2.ZERO),166,54,178,182)
		var desc:=UI.label(hints[m],20,"456582")
		desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(desc)
		UI.place(desc,0,340,388,36)
	var actions:=UI.hbox(20)
	stage.add_child(actions)
	UI.place(actions,area.x*.5-207,top+554,414,66)
	_btn(actions,"搭地图",_edit_map,"primary","map",66,22)
	_btn(actions,"玩法说明",_help,"white","help",66,22)

func _top():
	var bar:=UI.hbox(10)
	stage.add_child(bar)
	UI.place(bar,28,12,area.x-56,68)
	_image(bar,CATS[0],Vector2(67,65))
	bar.add_child(UI.label("搭地图" if phase=="edit" else MODES[mode],31,"18497b",true))
	bar.add_child(UI.spacer())
	var help:=_btn(bar,"玩法说明",_help,"white","help")
	help.size_flags_horizontal=SIZE_SHRINK_CENTER
	help.size_flags_vertical=SIZE_SHRINK_CENTER
	help.custom_minimum_size.x=146

func _board(v:Dictionary,flash:int):
	var board:=Panel.new()
	stage.add_child(board)
	UI.place(board,28,96,area.x-478,area.y-222)
	var bg:=UI.box("63bc7b",33,"88d68d",2,8)
	bg.shadow_color=Color("268875")
	bg.shadow_offset=Vector2(0,5)
	board.add_theme_stylebox_override("panel",bg)
	var dim:=(board.size-Vector2(61,44))/Vector2(4,3)
	var shown:Array=plan.spots if phase=="hide" else (sim.reveal().spots if phase in ["bot","end"] else v.found)
	for i in 12:
		var t:=Tile.new()
		t.index=i
		t.name="Cell"+str(i)
		t.coord=_coord(i)
		var kind:int=atlas.tiles[i]
		t.tile=atlas.texture(kind)
		t.accessibility_name=t.coord+" "+LAND[mini(5,kind)]
		t.active=i==active and phase!="end"
		t.near=phase!="end" and i in Rules.neighbors(active) and i not in v.opened
		var cat:=shown.find(i)
		if cat>=0:
			t.kitty=CATS[cat]
			t.accessibility_name+=" "+NAMES[cat]
		t.answer=phase=="end"
		if phase=="hide":
			t.source=cat>=0 and (route==PICK_CAT or route==cat)
			t.goal=route>=0 and cat<0 and i in Rules.neighbors(plan.spots[route])
			t.destination=route==FREE and plan.move!=null and i==plan.move.to
		if i in v.opened:
			t.clue=v.clues[i]
			t.accessibility_name+=" 相邻还藏着 %d 只猫"%t.clue
		t.disabled=phase=="end" or (phase=="bot" and i not in v.opened)
		t.pressed.connect(_tile_pressed.bind(i))
		board.add_child(t)
		t.size=dim
		t.position=Vector2(17,16)+Vector2(i%4,i/4)*(dim+Vector2(9,6))
		if i==flash:t.pop()

func _hint(v:Dictionary)->String:
	match phase:
		"edit": return "选好积木，再点地图摆放。也可以从工坊或作品库选一件作品当藏身处。"
		"hide":
			if not message.is_empty(): return message
			if route==PICK_CAT: return "点一只要搬家的小猫。"
			if route>=0: return "点橙框里的加号，给"+NAMES[route]+"选一个新家。也可以点另一只猫。"
			if null in plan.spots: return "点一个藏身处，把"+NAMES[plan.spots.find(null)]+"藏起来。每格只能藏一只猫。"
			return "点猫咪可以换位置。点「编程搬家」给一只猫安排一次移动。"
		"end":
			if plan.move==null: return "这局没有搬家指令，三只猫一直守着自己的藏身处。"
			if v.opened.size()<4: return "还没等到搬家，三只猫就都被找到了！"
			var k:int=plan.move.cat
			if sim.reveal().moved: return "第 4 次搜索后，"+NAMES[k]+"从 "+_coord(plan.spots[k])+" 搬到了 "+_coord(plan.move.to)+"。"
			if plan.spots[k] in v.opened.slice(0,4): return NAMES[k]+"在搬家前就被找到了。"
			return "目的地 "+_coord(plan.move.to)+" 已被搜过，"+NAMES[k]+"留在原地。"
	if active<0:
		return "你可以看到自己的猫。机器人只能用搜到的线索猜位置。" if phase=="bot" else "脚印数字表示上下左右还藏着几只猫，斜角不算。"
	if message.contains("刷新"):return message
	if Rules.neighbors(active).all(func(i):return i in v.opened):return message+_coord(active)+" 周围都搜过了，换个地方看看。"
	var n:int=v.clues[active]
	return message+_coord(active)+(" 上下左右还有 %d 只，去看看蓝框！"%n if n>0 else " 上下左右没有猫，蓝框里的地方可以先跳过。")

func _heading(title:String,number:int):
	var row:=UI.hbox(5)
	side.add_child(row)
	row.add_child(UI.label(title,26,UI.NAVY,true))
	row.add_child(UI.spacer())
	row.add_child(UI.label(str(number),28,UI.BLUE,true))
	row.add_child(UI.label("/ 3",20,"5b7692",true))

func _lineup(spots:Array,v:Dictionary={}):
	var row:=UI.hbox(9)
	side.add_child(row)
	for k in 3:
		var shown:bool=spots[k]!=null
		var safe:bool=not v.is_empty() and v.found[k]==null
		var selected:bool=phase=="hide" and (route==k or (route==FREE and spots.find(null)==k))
		var bg:String=["fff0db","e8f2ff","ffe9f1"][k]
		if shown: bg="fff2d9" if safe else "ddf7ed"
		var p:=Panel.new()
		p.add_theme_stylebox_override("panel",UI.box(bg,16,"f49620" if safe or selected else ("6dd4aa" if shown else ""),3))
		p.size_flags_horizontal=SIZE_EXPAND_FILL
		p.custom_minimum_size=Vector2(100,132)
		row.add_child(p)
		var image:=_image(p,CATS[k],Vector2(78,78))
		UI.place(image,16,17,78,78)
		var tag:=UI.label(_coord(spots[k]) if shown else ("待藏" if phase=="hide" else "?"),15,"526684",true)
		tag.add_theme_stylebox_override("normal",UI.box("ffffffed",10))
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(tag)
		UI.place(tag,67,6,37,24)
		var l:=UI.label(NAMES[k],18,UI.NAVY,true)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
		UI.place(l,0,96,110,28)

func _note(parent:Control,title:String,detail:String,amber:=false):
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",UI.pad(UI.box("fff1d8" if amber else "ebf4ff",18),15))
	parent.add_child(p)
	var col:=UI.vbox(5)
	p.add_child(col)
	col.add_child(UI.label(title,20,"99510b" if amber else "214270",true))
	var desc:=UI.label(detail,18,"486480")
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x=307
	col.add_child(desc)

func _track(v:Dictionary):
	var col:=UI.vbox(11)
	side.add_child(col)
	var row:=UI.hbox()
	col.add_child(row)
	row.add_child(UI.label("剩余搜索",21,UI.NAVY,true))
	row.add_child(UI.spacer())
	row.add_child(UI.label("%d 次"%v.remaining,21,UI.BLUE,true))
	var track:=UI.hbox(6)
	col.add_child(track)
	for i in Rules.SEARCHES:
		var block:=Panel.new()
		block.custom_minimum_size.y=27
		block.size_flags_horizontal=SIZE_EXPAND_FILL
		track.add_child(block)
		var tint:="d9e4ed" if i<v.opened.size() else ("ff9631" if i==3 else "4082f6")
		var block_style:=UI.box(tint,7,Color(tint).darkened(.13).to_html(),0)
		block_style.border_width_bottom=4
		block.add_theme_stylebox_override("panel",block_style)
		for x in [6,23]:
			var cap:=_image(block,Atlas.socket(),Vector2(13,13))
			UI.place(cap,x,5,13,13)
	col.add_child(UI.label("第 4 次搜索后，小猫可能会搬家。" if v.opened.size()<4 else "搬家时间已过，脚印会随时更新。",18,"526d8c"))

func _hunt_side(v:Dictionary):
	var bot:=phase=="bot"
	_heading("机器人已找到" if bot else "已找到的小猫",3-v.found.count(null))
	_lineup(v.found)
	_spread(side)
	_track(v)
	_spread(side)
	if v.listenRow!=null:
		_note(side,"%s 排还藏着 %d 只猫"%[ROWS[v.listenRow],v.listenCount],"找到小猫或小猫搬家时，声音数字也会跟着变。",true)
	elif bot:
		_note(side,"轮到机器人搜索","它会根据脚印猜位置，第 4 步后还会听一排。")
	elif v.opened.is_empty():
		_note(side,"小猫躲在哪里？","点地图上的积木，7 次内找齐 3 只猫就赢了！")
	else:
		_note(side,"小侦探提示","点搜过的格子能再看线索，不扣次数。蓝框标出相邻的未搜格。")
	_spread(side)
	if bot:
		_btn(side,"让机器人出发" if v.opened.is_empty() else "机器人下一步",_robot,"orange","play",62,22)
	elif v.listenRow==null:
		_btn(side,"听一听    免费 1 次",_listen_picker,"orange","sound",62,22)
	else:
		var label:=UI.label("正在听 "+ROWS[v.listenRow]+" 排的声音",20,UI.BLUE,true)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.y=53
		side.add_child(label)
	_btn(side,"重新开始",_leave.bind(true),"soft","rotate",49,18)

func _hide_side():
	var n:int=3-plan.spots.count(null)
	_heading("藏好小猫" if mode==1 else "第一位来藏",n)
	_lineup(plan.spots)
	_spread(side)
	if route!=FREE:
		if route==PICK_CAT: _note(side,"第一步 · 选一只猫","点地图上想移动的小猫。",true)
		else: _note(side,"第二步 · 选目的地","点橙框里的加号，只能走到上下左右的空格。",true)
		_spread(side)
		_note(side,"第 4 次搜索后出发","如果猫已被找到，或目的地已被搜过，它就留在原地。")
		_spread(side)
		_btn(side,"取消编程",_cancel_route,"soft","close")
		return
	if plan.move==null:
		_note(side,"可选任务 · 编程搬家","三只猫藏好后，可以让一只猫在第 4 次搜索后偷偷挪一格。")
	else:
		var k:int=plan.move.cat
		_note(side,"搬家指令已装好","第 4 次搜索后\n%s    %s  →  %s"%[NAMES[k],_coord(plan.spots[k]),_coord(plan.move.to)],true)
	var line:=UI.hbox()
	side.add_child(line)
	_btn(line,"编程搬家" if plan.move==null else "修改指令",_program,"soft","code").disabled=n<3
	if plan.move!=null: _btn(line,"移除",func():plan.move=null;message="";_render(),"soft","delete")
	_spread(side)
	var guide:=UI.label("点下方按钮会盖住地图，再把平板交给下一位。" if mode==2 else "机器人有 7 次机会。剩一只猫没被找到你就赢了。",18,"526d8c")
	guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	side.add_child(guide)
	_btn(side,"藏好了，交平板" if mode==2 else "藏好了，开始挑战",_start,"orange","ok",63,22).disabled=n<3

func _result(v:Dictionary):
	var title:String=["三只都找到了！","机器人找齐了！","寻找方获胜！"][mode] if v.status=="won" else ["小猫藏得真好！","你藏得真好！","躲藏方获胜！"][mode]
	side.add_child(UI.label(title,27,"1359bc",true))
	_lineup(sim.reveal().spots,v)
	_spread(side)
	_note(side,"搜了 %d 次，找到 %d 只"%[v.opened.size(),3-v.found.count(null)],"地图上标出了每只猫的位置。" if v.status=="won" else "橙色标签标出了没被发现的小猫。",true)
	_note(side,"这一局的搜索路线"," → ".join(v.opened.map(_coord)))
	_spread(side)
	_btn(side,"交换角色再玩" if mode==2 else "再来一局",_reset.bind(mode),"orange","rotate",62)
	var actions:=UI.hbox(10)
	side.add_child(actions)
	_btn(actions,"换玩法",_reset,"soft","grid",50)
	_btn(actions,"搭地图",_edit_map,"soft","map",50)

func _handoff():
	var middle:=CenterContainer.new()
	stage.add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p:=UI.panel("ffffff",38,30)
	middle.add_child(p)
	var col:=UI.vbox(18)
	p.add_child(col)
	var row:=UI.hbox(14)
	col.add_child(row)
	for tex in CATS: _image(row,tex,Vector2(154,154))
	for text in ["藏好了，轮到你找啦！","请把平板交给寻找小猫的人。"]:
		var label:=UI.label(text,32 if text.begins_with("藏") else 21,"1857ac",true)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
	_btn(col,"我准备好了",_ready_to_find,"orange","search",68,23)

func _select(kind:int):
	paint=kind
	_render()

func _save_map():
	atlas.commit()
	host.flush()
	_reset()
	if not host.save_error: host.toast("躲猫猫地图已存到当前家庭档案")

func _palette():
	side.add_child(UI.label("搭一张新地图",26,UI.NAVY,true))
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",10)
	side.add_child(grid)
	for i in 6:
		var kind:int=paint if i==5 and paint>=5 else i
		var b:=UI.btn("",atlas.pick_work.bind(_select) if i==5 else _select.bind(i),"soft")
		b.custom_minimum_size=Vector2(167,103)
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.text=LAND[i]
		b.accessibility_name=b.text
		# Keep text and picture on separate lines for large, finger-sized targets.
		b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon=true
		b.icon=UI.icon("folder",96) if i==5 and paint<5 else atlas.texture(kind)
		b.add_theme_constant_override("icon_max_width",93)
		for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			b.add_theme_color_override(state,Color(UI.BLUE) if i==5 and paint<5 else Color.WHITE)
		if paint==kind:
			for s in ["normal","hover","pressed"]:
				b.add_theme_stylebox_override(s,UI.pad(UI.box("fff0cc",15,"ff9e26",3),5))
		grid.add_child(b)
	_btn(side,"拼图案",atlas.edit_pattern.bind(_select),"soft","pencil",50)
	_spread(side)
	_btn(side,"搭好了，保存地图",_save_map,"orange","ok",59,22)
	var row:=UI.hbox()
	side.add_child(row)
	_btn(row,"默认布局",func():atlas.reset_tiles();_select(0),"soft","",48,18)
	_btn(row,"取消",_leave,"soft","",48,18)

func _listen_picker():
	var col:VBoxContainer=host.popup("想听哪一排？",620)
	col.add_child(UI.label("选一排持续听到这局结束。听声不消耗搜索次数。",18,"536d87"))
	for i in 3:
		var b:=UI.btn(ROWS[i]+" 排",_listen.bind(i),"soft",21)
		b.custom_minimum_size.y=89
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(b)
		for j in 4:
			var image:=_image(b,atlas.texture(atlas.tiles[i*4+j]),Vector2(92,68))
			UI.place(image,80+105*j,10,92,68)
		var sound:=_image(b,UI.icon("sound",26),Vector2(30,30))
		sound.modulate=Color(UI.BLUE)
		UI.place(sound,504,28,30,30)

func _help():
	var col:VBoxContainer=host.popup("躲猫猫怎么玩？",745)
	_note(col,"我来找 · 7 次找齐 3 只猫","每次点一处。脚印只统计上下左右没找到的猫。比如 B2 出现 1，就在 A2、B1、B3、C2 中找一只。重复点搜过的格子不扣次数。")
	_note(col,"听一听 · 每局免费 1 次","选一横排，看看还藏着几只猫。脚印和声音数字会随猫咪的位置变化。")
	_note(col,"我来藏 · 编程搬家","三只猫藏好后，可以给一只安排路线。第 4 次搜索后，它会走到相邻空格。被找到或目的地已搜过就留在原地。",true)
	_note(col,"亲子轮流 · 共用一台平板","一个人藏好，盖住地图再交给另一个人找。找不齐就是躲藏方赢，下一轮互换角色。")
	_btn(col,"知道了",host.close_dialog,"primary")

extends Control
## The three doors, the tool and game galleries and the task chooser all
## use real Buttons. Their illustrations never intercept a touch.
const UI=preload("res://shared/ui/ui.gd")
const Nav=preload("res://app/navigation/navigation.gd")
const Art=preload("res://app/navigation/island_art.gd")
const DESIGN=Vector2(1440,812)
const INK="15365b"
const SUB="526d88"
const NOTES={
	"create":"选一个工具，接着做你的作品。",
	"experiments":"换个条件，看看结果有什么变化。",
	"games":"想自己定规则？在「自定义推演」里选地图和任务。",
	"custom":"选好任务再布阵。地图、队伍作品和家庭轮流模式都在布阵页。"}
const TINT={"create":0,"experiments":1,"games":2,"build":0,"people":2,"map":3,"code":1,
	"lab":1,"bridge":0,"range":2,"armor":0,"campaign":1,"seek":2,"custom":3,
	"task0":2,"task1":1,"task2":0,"task3":3,"task4":0}

var _content:=Control.new()

func setup(controller,section:String):
	add_child(_content)
	_content.mouse_filter=MOUSE_FILTER_IGNORE
	_content.size=DESIGN
	resized.connect(_fit)
	_fit()
	var home:=section=="studio"
	var tasks:=section=="custom"
	var tall:=section=="experiments"
	var tabs:Array=Nav.GROUPS[section]
	_heading("今天想玩什么？" if home else Nav.TITLES[section],106 if home else (105 if tasks else 134))
	for i in tabs.size():
		var tab:String=tabs[i]
		var rect:Rect2
		if home:rect=Rect2(96+425*i,167,398,420)
		elif tasks:rect=Rect2(254,163+i*97,932,83)
		elif tall:rect=Rect2(96+425*i,194,398,424)
		else:rect=Rect2(96+636*(i%2),194+239*(i>>1),612,215)
		var card:=_card(rect,Nav.TITLES[tab],Nav.HINTS[tab],controller.go.bind(tab),Art.LIPS[i] if home else "bbdcef",32 if home else (21 if tasks else 25))
		var tint:int=TINT[tab]
		if home:
			Art.scene(card,tint,Rect2(9,10,380,281))
			_text(card,Nav.TITLES[tab],Rect2(24,308,302,52),35,INK,true)
			_text(card,Nav.HINTS[tab],Rect2(24,359,304,32),18,SUB)
			_arrow(card,Vector2(350,351),tint,true)
		elif tasks:
			Art.picture(card,tab,tint,Rect2(22,16,51,51),true)
			_text(card,Nav.TITLES[tab],Rect2(92,20,140,43),22,INK,true)
			_text(card,Nav.HINTS[tab],Rect2(234,20,580,43),18,SUB)
			_arrow(card,Vector2(886,42),tint)
		elif tall:
			Art.picture(card,tab,tint,Rect2(12,12,374,263))
			_text(card,Nav.TITLES[tab],Rect2(25,290,288,47),29,INK,true)
			_text(card,Nav.HINTS[tab],Rect2(25,339,298,36),18,SUB)
			_arrow(card,Vector2(359,336),tint)
		else:
			Art.picture(card,tab,tint,Rect2(12,12,214,191))
			_text(card,Nav.TITLES[tab],Rect2(248,66,286,48),29,INK,true)
			_text(card,Nav.HINTS[tab],Rect2(248,115,288,35),18,SUB)
			_arrow(card,Vector2(571,108),tint)
	if home:
		_recent(controller.recent_card(),controller.open_recent)
	else:
		var y:=668 if tall else (677 if tasks else 678)
		_text(_content,NOTES[section],Rect2(70,y,1300,42),19,"315880").horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _fit():
	# On tablets Godot expands the logical viewport along the longer
	# dimension. Keep the entire grid in view, including on a 4:3 screen.
	var factor:=minf(size.x/DESIGN.x,size.y/DESIGN.y)
	_content.scale=Vector2.ONE*factor
	_content.position=((size-DESIGN*factor)*.5).round()
	queue_redraw()

func _draw():
	draw_texture_rect(Art.sky(),Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(0,0,size.x,3),Color("4382b420"))

func _text(parent:Control,caption:String,rect:Rect2,px:int,ink:String,bold:=false)->Label:
	var label:=UI.label(caption,px,ink,bold)
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	label.position=rect.position
	label.size=rect.size
	return label

func _heading(title:String,y:int):
	var label:=_text(_content,title,Rect2(0,y-44,DESIGN.x,84),47,"113e68",true)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var edge:=UI.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_CENTER,-1,47).x*.5+28
	_content.draw.connect(_sparks.bind(edge,y))

func _sparks(edge:float,y:int):
	for sign_ in [-1,1]:_spark(Vector2(720+edge*sign_,y),sign_)

func _spark(p:Vector2,dir:int):
	for ray in [[8,-12,18,-24],[13,-5,30,-15],[15,3,30,5]]:
		var a:=p+Vector2(dir*ray[0],ray[1])
		var b:=p+Vector2(dir*ray[2],ray[3])
		_content.draw_line(a,b,Color("ffad27"),5,true)
		for end in [a,b]:_content.draw_circle(end,2.5,Color("ffad27"),true,-1,true)

func _card(rect:Rect2,title:String,hint:String,callback:Callable,lip:String,radius:int)->Control:
	var b:=Button.new()
	b.tooltip_text=title
	b.accessibility_name=title
	b.accessibility_description=hint
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	for state in ["normal","hover","pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var ring:=UI.box("00000000",radius+7,"173fa1",4)
	ring.set_expand_margin_all(9)
	b.add_theme_stylebox_override("focus",ring)
	_content.add_child(b)
	b.position=rect.position
	b.size=rect.size
	var face:=Control.new()
	face.mouse_filter=MOUSE_FILTER_IGNORE
	b.add_child(face)
	face.size=rect.size
	var edge:=UI.box(lip,radius,"",1,21)
	edge.shadow_color=Color("226eb11b")
	edge.shadow_offset=Vector2(0,6)
	var sheet:=UI.box("ffffff",radius)
	face.draw.connect(_paper.bind(face,edge,sheet))
	# Lift only the drawing. The tap target stays fixed under a finger.
	b.mouse_entered.connect(func():face.position.y=-3)
	b.mouse_exited.connect(func():face.position.y=0)
	b.button_down.connect(func():face.position.y=3)
	b.button_up.connect(func():face.position.y=0)
	return face

func _paper(face:Control,edge:StyleBoxFlat,sheet:StyleBoxFlat):
	face.draw_style_box(edge,Rect2(0,6,face.size.x,face.size.y))
	face.draw_style_box(sheet,Rect2(Vector2.ZERO,face.size))

func _arrow(face:Control,p:Vector2,index:int,solid:=false):
	face.draw.connect(_draw_arrow.bind(face,p,index,solid))

func _draw_arrow(face:Control,p:Vector2,index:int,solid:bool):
	var ink:=Color.WHITE if solid else Color(Art.TONES[index])
	var fill:=Color(Art.TONES[index] if solid else Art.PALE[index])
	var d:=7.3 if solid else 6.1
	face.draw_circle(p,24 if solid else 20,fill,true,-1,true)
	face.draw_line(p-Vector2(d,0),p+Vector2(d,0),ink,2.2,true)
	face.draw_polyline(PackedVector2Array([p+Vector2(1,-d*.86),p+Vector2(d,0),p+Vector2(1,d*.86)]),ink,2.2,true)

func _recent(data:Dictionary,callback:Callable):
	var card:=_card(Rect2(310,631,820,106),data.action,data.title+"，"+data.caption,callback,"afd4ea",25)
	var tab:String=data.get("picture","custom" if data.tab=="battle" else data.tab)
	Art.picture(card,tab,TINT.get(tab,0),Rect2(14,13,122,80))
	_text(card,data.caption,Rect2(155,19,468,34),17,"506b8a",true)
	_text(card,data.title,Rect2(155,50,468,37),23,INK,true)
	card.draw.connect(_play_plate.bind(card))
	_text(card,data.action,Rect2(686,23,107,56),19,"ffffff",true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _play_plate(card:Control):
	card.draw_style_box(UI.box("1a50bf",16),Rect2(648,27,155,55))
	card.draw_style_box(UI.box("2766eb",16),Rect2(648,24,155,55))
	card.draw_polyline(PackedVector2Array([Vector2(679,46),Vector2(689,53),Vector2(679,60),Vector2(679,46)]),Color.WHITE,1.8,true)

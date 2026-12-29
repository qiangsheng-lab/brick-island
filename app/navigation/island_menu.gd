extends Control
## The three doors, the tool and game galleries and the task chooser all
## use real Buttons. Their illustrations never intercept a touch.
const UI=preload("res://shared/ui/ui.gd")
const Nav=preload("res://app/navigation/navigation.gd")
const Art=preload("res://app/navigation/island_art.gd")
const DESIGN=Vector2(1440,812)
const INK="15365b"
const SUB="526d88"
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
	var words = controller.words
	var home:=section=="studio"
	var tasks:=section=="custom"
	var tall:=section=="experiments"
	var tabs:Array=Nav.GROUPS[section]
	_heading(words.text("welcome") if home else words.title(section),106 if home else (105 if tasks else 134))
	for i in tabs.size():
		var tab:String=tabs[i]
		var rect:Rect2
		if home:rect=Rect2(96+425*i,167,398,420)
		elif tasks:rect=Rect2(254,163+i*97,932,83)
		elif tall:rect=Rect2(96+425*i,194,398,424)
		else:rect=Rect2(96+636*(i%2),194+239*(i>>1),612,215)
		var title:String=words.title(tab)
		var hint:String=words.hint(tab)
		var card:=_card(rect,title,hint,controller.go.bind(tab),Art.LIPS[i] if home else "bbdcef",32 if home else (21 if tasks else 25))
		var tint:int=TINT[tab]
		if home:
			Art.scene(card,tint,Rect2(9,10,380,281))
			_text(card,title,Rect2(24,308,302,52),35,INK,true)
			_text(card,hint,Rect2(24,359,304,32),18,SUB)
			_arrow(card,Vector2(350,351),tint,true)
		elif tasks:
			Art.picture(card,tab,tint,Rect2(22,16,51,51),true)
			_text(card,title,Rect2(92,20,140,43),22,INK,true)
			_text(card,hint,Rect2(234,20,580,43),18,SUB)
			_arrow(card,Vector2(886,42),tint)
		elif tall:
			Art.picture(card,tab,tint,Rect2(12,12,374,263))
			_text(card,title,Rect2(25,290,288,47),29,INK,true)
			_text(card,hint,Rect2(25,339,298,36),18,SUB)
			_arrow(card,Vector2(359,336),tint)
		else:
			Art.picture(card,tab,tint,Rect2(12,12,214,191))
			_text(card,title,Rect2(248,66,286,48),29,INK,true)
			_text(card,hint,Rect2(248,115,288,35),18,SUB)
			_arrow(card,Vector2(571,108),tint)
	if home:
		_footer(controller)
	else:
		var y:=668 if tall else (677 if tasks else 678)
		_text(_content,words.text("note."+section),Rect2(70,y,1300,42),19,"315880").horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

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

func _footer(controller):
	var words=controller.words
	var data:Dictionary=controller.recent_card()
	var saved:String=controller.saved_turn(data.tab)
	var title:String=words.text("accessibility.pair")%[data.title,data.caption]
	var width:=468 if not saved.is_empty() else 760
	var card:=_card(Rect2(96,628,width,114),data.action,title,controller.open_recent,"afd4ea",25)
	var tab:String=data.get("picture","custom" if data.tab=="battle" else data.tab)
	Art.picture(card,tab,TINT.get(tab,0),Rect2(14,13,128,88))
	if saved.is_empty():
		_text(card,data.caption,Rect2(163,21,413,34),17,SUB,true)
		_text(card,data.title,Rect2(163,53,413,39),24,INK,true)
		_play(card,data.action)
	else:
		_text(card,data.title,Rect2(161,20,245,36),21,INK,true)
		_text(card,data.action,Rect2(161,55,245,37),19,SUB,true)
		_arrow(card,Vector2(424,57),0)
		var action:String=words.text("recent.saved")
		var board:=_card(Rect2(582,628,274,114),action,saved,controller.open_recent.bind(true),"afd4ea",25)
		_text(board,saved,Rect2(9,5,256,35),17,SUB,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_play(board,action,17,42,240)
	_guide(controller)

func _play(card:Control,action:String,x:=586,y:=28,w:=155):
	var rect:=Rect2(x,y,w,55)
	card.draw.connect(_play_plate.bind(card,rect))
	_text(card,action,Rect2(x+35,y-1,w-43,56),19,"ffffff",true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _play_plate(card:Control,rect:Rect2):
	card.draw_style_box(UI.box("1a50bf",16),Rect2(rect.position+Vector2(0,3),rect.size))
	card.draw_style_box(UI.box("2766eb",16),rect)
	var p:=rect.position+Vector2(rect.size.x*.18,27)
	card.draw_polyline(PackedVector2Array([p+Vector2(0,-7),p+Vector2(10,0),p+Vector2(0,7),p+Vector2(0,-7)]),Color.WHITE,1.8,true)

func _guide(controller):
	var words=controller.words
	var stats:=Nav.stars(controller.vault.profile())
	var goal:String=words.text("guide.full") if stats.next.is_empty() else words.text("guide.next")%words.text("quest."+stats.next)
	var title:String=words.text("guide")
	var total:=Nav.ALL_QUESTS.size()
	var progress:String=words.text("guide.stars")%[stats.score,total]
	var book:=_card(Rect2(881,628,463,114),title,progress+"   "+goal,controller.family_center.guide.bind(false),"ffcf80",25)
	book.draw.connect(_book.bind(book))
	_text(book,title,Rect2(124,19,146,41),25,INK,true)
	_text(book,"%d / %d"%[stats.score,total],Rect2(278,22,80,35),19,"88460a",true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_text(book,goal,Rect2(124,60,266,34),18,SUB,true)
	_arrow(book,Vector2(418,57),1)

func _book(face:Control):
	face.draw_style_box(UI.box("fff1cf",16),Rect2(278,23,80,34))
	face.draw_circle(Vector2(63,57),45,Color("fff3d9"),true,-1,true)
	# A notebook with a ribbon and a raised star on its cover.
	face.draw_set_transform(Vector2(61,56),-.15)
	face.draw_style_box(UI.box("1b56b2",7),Rect2(-27,-33,57,71))
	face.draw_style_box(UI.box("fffafa",4),Rect2(-23,21,50,13))
	face.draw_style_box(UI.box("2566cc",7),Rect2(-27,-33,57,63))
	face.draw_style_box(UI.box("3989f6",6),Rect2(-20,-33,50,60))
	face.draw_colored_polygon(PackedVector2Array([Vector2(9,30),Vector2(19,30),Vector2(19,43),Vector2(14,39),Vector2(9,43)]),Color("ff7439"))
	for i in 2:
		var star:=PackedVector2Array()
		for j in 10:
			var radius:=19 if j%2==0 else 10
			star.append(Vector2(5,-1-i*3)+Vector2.UP.rotated(j*PI/5)*radius)
		var color:=Color("df7b0a" if i==0 else "ffcf36")
		face.draw_colored_polygon(star,color)
		star.append(star[0])
		face.draw_polyline(star,color,1.3,true)
	face.draw_set_transform(Vector2.ZERO)

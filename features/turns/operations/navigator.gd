extends "res://features/battle/field_minimap.gd"
## The camera owns the gesture for its full duration. A drag may leave
## the inset or cross a destination without ever passing it to Orders.
const FRAME:=Color("123450")
const SELECTED:=Color("ffeb52")
var arena
var watching:=false
var folded:=false
var tab:Button

func _ready():
	name="TacticalMinimap"
	set_process(false)
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	accessibility_name="战术小地图"
	accessibility_description="轻点或拖动切换视角。白框是当前看到的范围。"
	mouse_filter=MOUSE_FILTER_STOP
	size=Vector2.ONE*162
	hide()
	tab=UI.btn("",_toggle,"dark",16)
	tab.icon=UI.icon("map",20)
	tab.size=Vector2(size.x,44)
	tab.hide()

func _toggle():
	folded=not folded
	page.pointer.reset()
	page._layout()

func refresh(chart):
	page=chart
	var lens=page.lens
	if arena!=chart.a:
		arena=chart.a
		_terrain=null
		folded=false
	tab.visible=arena.n>=64 and lens.close>1.06
	visible=tab.visible and not folded
	if tab.visible:
		tab.text="打开小地图" if folded else "收起小地图"
		tab.position=Vector2(16,chart.size.y-16-tab.size.y)
	if not visible:
		_finger=-1
		watching=false
		return
	if not _terrain:
		_terrain=terrain(arena.board)
		stage=lens.world
	position=tab.position-Vector2(0,size.y+3)
	queue_redraw()

func window()->Rect2:
	var lens=page.lens
	var corner:Vector2=(lens.locate(Vector2.ZERO)+Vector2.ONE*.5)*size/arena.n
	var span:Vector2=page.size*size/(Vector2(1.,lens.tilt)*lens.pixel*arena.n)
	return Rect2(corner,span).intersection(Rect2(Vector2.ZERO,size))

func _draw():
	if not arena or not visible:return
	var lens=page.lens
	var snapshot:Dictionary=page.state
	if lens.motion>.80:snapshot=lens.outcome.after
	var rect:=Rect2(Vector2.ZERO,size)
	draw_texture_rect(_terrain,rect,false)
	draw_rect(rect,Color("18355255"))
	var box:=window().grow(-2.)
	draw_rect(box,Color("ffffff2e"))
	for side in 2:
		var base:=_point(arena.pos(arena.board.marks[side]))
		draw_rect(Rect2(base-Vector2.ONE*6,Vector2.ONE*12),Color.WHITE)
		draw_rect(Rect2(base-Vector2.ONE*5,Vector2.ONE*10),TEAMS[side])
	for j in 3:
		var owner:int=snapshot.owners[j]
		_objective(_point(arena.pos(arena.posts[j])),GOLD if owner<0 else TEAMS[owner])
	if page.orders:
		var walk:Dictionary=page.orders.walks[page.selected]
		var line:=PackedVector2Array()
		for cell in walk.path:line.append(_point(arena.pos(cell)))
		if line.size()>=2:
			draw_polyline(line,FRAME,3.,true)
			draw_polyline(line,SELECTED,1.6,true)
	# Animated contacts must follow the instantaneous visibility list.
	# Drawing all enemy cells here would bypass the line-of-sight rules.
	for id in lens.active:
		var spot:=_point(lens.spots[id])
		var chosen:bool=id==page.selected
		draw_circle(spot,5.7 if chosen else 4.,SELECTED if chosen else Color.WHITE,true,-1,true)
		draw_circle(spot,3.7 if chosen else 2.8,TEAMS[id/5],true,-1,true)
	draw_rect(box,FRAME,false,4.)
	draw_rect(box,Color.WHITE,false,2.)
	draw_rect(rect.grow(-2.),FRAME,false,4.)

func _jump(point:Vector2):
	var at:Vector2=(point/size*arena.n-Vector2.ONE*.5).clampf(0.,arena.n-1.)
	page.pan_to(at)

func release_input():
	super.release_input()
	watching=false

func _gui_input(event:InputEvent):
	page.pointer.reset()
	if event is InputEventScreenTouch and event.canceled:
		_finger=-1
		watching=false
		accept_event()
		return
	super._gui_input(event)
	watching=_finger>=0

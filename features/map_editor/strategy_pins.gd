extends Control
## Only explicitly placed markers live in the map. The generated positions
## are a preview, recomputed on the arena copy after any terrain edits.
const Arena=preload("res://core/strategy/strategy_map.gd")
const UI=preload("res://shared/ui/ui.gd")
var page
var anchors:=[]
var last_camera:Transform3D
var span:float

static func menu(p):
	var col=p._popup("战略地标")
	p._label(col,"仅用于即时战略。没有指定的位置，会在开局前自动选择。",17)
	var pins:=Arena.pins(p.board)
	for i in 6:
		var row=p._strip(col)
		var pos:="自动" if pins[i]<0 else "(%d, %d)"%[pins[i]%int(p.board.n),int(pins[i])/int(p.board.n)]
		p._button(row,Arena.PINS[i]+"     ·     "+pos,select.bind(p,i),"primary" if p.pin_slot==i else "soft",335,53).tooltip_text=Arena.PINS[i]
		p._button(row,"恢复自动",clear.bind(p,i),"soft",133,53).disabled=pins[i]<0
	var result:=Arena.make(p.board)
	var text:String=result.error if not result.error.is_empty() else "资源、补给站和双方营地均有通路"
	var status=p._label(col,text,17,"b63a2e" if not result.error.is_empty() else "187c6b")
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x=448

static func select(p,slot:int):
	p._close_popup()
	p.pin_slot=slot
	p.panning=false
	p._draw_hud()

static func clear(p,slot:int):
	var pins:=Arena.pins(p.board)
	p._record()
	pins[slot]=-1
	if pins.count(-1)==6:p.board.erase("strategy_pins")
	else:p.board.strategy_pins=pins
	p.pin_slot=-1
	p.host.save()
	p._draw_hud()
	menu(p)

static func set_pin(p,index:int):
	var reason:=Arena.pin_error(p.board,p.pin_slot,index)
	if not reason.is_empty():
		p._reject(index,reason)
		return
	var pins:=Arena.pins(p.board)
	if pins[p.pin_slot]!=index:
		p._start_change()
		pins[p.pin_slot]=index
		p.board.strategy_pins=pins
	p.host.toast(Arena.PINS[p.pin_slot]+"已放置")
	p.pin_slot=-1
	p._draw_hud()

static func draw_pins(p):
	var pins:=Arena.pins(p.board)
	if pins.count(-1)==6:return
	var marks=new()
	marks.page=p
	marks.anchors=pins
	p.hud.add_child(marks)
	marks.mouse_filter=Control.MOUSE_FILTER_IGNORE
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.offset_left=p.canvas.offset_left
	marks.clip_contents=true
	p.hud.move_child(marks,0)

func _process(_dt):
	if last_camera!=page.stage.cam.transform or span!=page.stage.cam.size:
		last_camera=page.stage.cam.transform
		span=page.stage.cam.size
		queue_redraw()

func _draw():
	for i in 6:
		if anchors[i]<0:continue
		var point:Vector2=page.stage.cam.unproject_position(page.stage.cell(anchors[i]))
		var tint:=Color(["ffe39c","ffe39c","4af9c5","4af9c5","7ac2ff","ff887f"][i])
		draw_circle(point,7,Color(UI.NAVY))
		draw_circle(point,5,tint)
		draw_style_box(UI.box(UI.NAVY,8),Rect2(point-Vector2(49,38),Vector2(98,28)))
		draw_string(UI.BOLD,point-Vector2(49,18),Arena.PINS[i],HORIZONTAL_ALIGNMENT_CENTER,98,15,tint)

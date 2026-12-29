extends Control
## Transparent, named hit targets stay attached to projected positions.
## Pips, durability and intentions are drawn in logical tablet pixels.
const Scene=preload("res://shared/rendering/turns/theater.gd")
const Effects=preload("res://shared/rendering/turns/effects.gd")
const Squad=preload("res://core/turns/squad.gd")
const Field=Squad.Field
const UI=preload("res://shared/ui/ui.gd")
const BLUE="185bc9"
const RED="bc4037"
const INK="192f4c"
signal picked(side:int,id:int)
signal assigned(lane:int)
var scene:=Scene.new()
var ink:=Control.new()
var units:Array[Button]=[]
var roads:Array[Button]=[]
var field:Dictionary
var turn:Dictionary
var selected:=-1
var settled:=false
var motion:=-1.0
var styles:={}
var time:=0.
var _moving:=false

func _ready():
	clip_contents=true
	for child in [scene,ink]:
		add_child(child)
		child.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		child.mouse_filter=MOUSE_FILTER_IGNORE
	ink.draw.connect(_paint)
	for i in 10:
		var tag:String=("蓝队" if i<5 else "红队")+Squad.NAMES[i%5]
		units.append(_hit(tag,picked.emit.bind(i/5,i%5)))
	for lane in 3:roads.append(_hit(Field.LANE[lane],assigned.emit.bind(lane)))
	resized.connect(_place.call_deferred)

func _hit(tag:String,action:Callable)->Button:
	var b:=Button.new()
	b.name=tag
	b.accessibility_name=tag
	b.focus_mode=Control.FOCUS_NONE
	b.flat=true
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.pressed.connect(action)
	add_child(b)
	return b

func show_turn(f:Dictionary,t:Dictionary,id:int,done:=false,instant:=false):
	field=f
	turn=t
	selected=id
	settled=done
	scene.build(f)
	scene.display(t,id,instant)
	for j in 10:
		var team:=j/5
		var member:=j%5
		var lane:int=t.plans[team].lanes[member]
		var life:int=(t.hp if done else t.before)[team][member]
		units[j].accessibility_description="%s，耐久 %d，%s"%[Field.LANE[lane],life,Squad.ACTIONS[t.plans[team].orders[member]]]
	for j in 3:
		roads[j].accessibility_description="%s，蓝方 %d，红方 %d，%s"%[Field.TERRAIN[f.land[j]],t.sides[0].lines[j].total,t.sides[1].lines[j].total,t.labels[j]]
	_place()

func _place():
	if turn.is_empty() or size.x<10:return
	var w:=minf(130,size.x*.108)
	var h:=minf(136,size.y*.27)
	for j in 10:
		var pos:=scene.focus_point(j)
		UI.place(units[j],pos.x-w/2,pos.y-h*.61,w,h)
	for j in 3:
		var wide:=minf(170,size.x*.158)
		UI.place(roads[j],(size.x-wide)*.5,Scene.lane_y(j)*size.y-61,wide,122)
	ink.queue_redraw()

func animate(fraction:float):
	motion=fraction
	for b in units+roads:b.disabled=motion>=0
	scene.animate(fraction)
	ink.queue_redraw()

func _process(dt:float):
	if turn.is_empty() or not is_visible_in_tree():return
	if scene.change<1.0 or _moving or turn.weather in [3,4,5]:
		time+=dt
		ink.queue_redraw()
	_moving=scene.change<1.0

func _panel(rect:Rect2,color:String,r:=11):
	var key:=color+str(r)
	if not styles.has(key):styles[key]=UI.box(color,r)
	ink.draw_style_box(styles[key],rect)

func _print(p:Vector2,message:String,dim:int,color:String):
	var width:=UI.BOLD.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,dim).x
	ink.draw_string(UI.BOLD,(p+Vector2(-width*.5,dim*.37)).round(),message,HORIZONTAL_ALIGNMENT_LEFT,-1,dim,Color(color))

func _vehicle(i:int):
	var at:=scene.focus_point(i)
	if scene.change<1.0:
		var start:Vector3=scene.starts[i]
		var prev:=Vector2(.5+start.x/Scene.Scene.WIDTH,.5+start.z*sin(Scene.Scene.PITCH)/Scene.Scene.HEIGHT)*size
		at=prev.lerp(at,smoothstep(0,1,scene.change))
	var side:=i/5
	var id:=i%5
	var life:int=(turn.hp if settled or motion>.56 else turn.before)[side][id]
	var action:int=turn.plans[side].orders[id]
	var title:String=Squad.SHORT[id]
	var back:=BLUE if side==0 else RED
	var center:=at+Vector2(0,minf(47,size.y*.075))
	if life<=0:
		title="回营维修"
		back="53667a"
	var w:=minf(103,size.x*.108)
	var space:=Vector2(w,37)
	var plate:=Rect2(center-space/2,space)
	_panel(plate.grow(2.1),"ffcf38" if i==selected else "fffffff2",12)
	_panel(plate,back,10)
	_print(center-Vector2(0,5),title+("  %d"%life if life>0 else ""),17,"ffffff")
	var health:=Rect2(plate.position+Vector2(8,26),Vector2(w-16,6))
	_panel(health,"102e588f",3)
	health.size.x*=float(life)/Squad.HEALTH[id]
	if health.size.x>0:_panel(health,"ffcd54" if 2*life<=Squad.HEALTH[id] else "8cffe3",3)
	if action!=0 and turn.before[side][id]>0:
		var label:=at-Vector2(0,minf(84,size.y*.132))
		_panel(Rect2(label-Vector2(29,14),Vector2(58,28)),"154e75" if action==1 else "00775f")
		_print(label,Squad.ACTIONS[action],16,"ffffff")
	if i==selected:
		var pin:=at-Vector2(0,minf(72,size.y*.122))
		if action:pin.x-=40
		ink.draw_colored_polygon(PackedVector2Array([pin,pin+Vector2(-12,-16),pin+Vector2(12,-16)]),Color("ffab1d"))

func _lane(j:int):
	var p:=Vector2(size.x*.5,Scene.lane_y(j)*size.y)
	var blue:Dictionary=turn.sides[0].lines[j]
	var red:Dictionary=turn.sides[1].lines[j]
	var won:int=turn.winners[j]
	var w:=minf(166,size.x*.158)
	var h:=105.
	var area:=Rect2(p-Vector2(w,h)*.5,Vector2(w,h))
	var focus:bool=turn.focus==j
	var here:bool=selected>=0 and turn.plans[0].lanes[selected]==j
	_panel(Rect2(area.position+Vector2(0,4),area.size).grow(3),"20385442",17)
	_panel(area.grow(3),"ffbf24" if focus else ("3c9cff" if here else "e1f2ff"),17)
	_panel(area,"fffdfa",14)
	_print(p-Vector2(0,34),"%s · %s"%[Field.LANE[j],Field.TERRAIN[field.land[j]]],18,INK)
	_print(p-Vector2(w*.255,3),str(blue.total),30,BLUE)
	_print(p+Vector2(w*.255,-3),str(red.total),30,RED)
	_print(p-Vector2(0,4),"比",15,"758a9e")
	var badge:=Rect2(area.position+Vector2(6,69),Vector2(w-12,30))
	var tint:=BLUE if won==0 else (RED if won==1 else "536982")
	if field.mode==Field.Modes.Id.DEFENSE and won<0:tint=BLUE
	_panel(badge,tint,9)
	_print(badge.get_center(),turn.labels[j],17,"ffffff")
	var load:int=(turn.cargo if settled else turn.previous)[j]
	var item:=""
	var bg:="ffcf50"
	var kind:="flag"
	if load>=0:
		kind="cargo"
		item=("蓝" if load==0 else "红")+"队有"+Field.goods(field)
		bg="b8edff" if load==0 else "ffd6ca"
	elif field.tab=="armor":
		kind="beacon"
		item="信标 "+str(j+1)
		bg="cbf4ff"
	elif focus:
		if field.mode==Field.Modes.Id.DEFENSE:kind="cloud"
		item="双云" if kind=="cloud" else "金旗"
	if not item.is_empty():
		var top:=p-Vector2(0,66)
		var half:=minf(w*.5,29+8*item.length())
		_panel(Rect2(top-Vector2(half,14),Vector2(half*2,28)),bg,12)
		Effects.marker(ink,top-Vector2(half-21,0),kind)
		_print(top+Vector2(14,0),item,16,INK)
	for s in 2:
		var plan:Dictionary=turn.plans[s]
		if plan.art and plan.target==j:
			var mark:=p+Vector2((-1 if s==0 else 1)*43,69)
			_panel(Rect2(mark-Vector2(42,14),Vector2(84,28)),BLUE if s==0 else RED,10)
			_print(mark,turn.sides[s].skill,16,"ffffff")

func _paint():
	if turn.is_empty() or size.x<=0 or size.y<=0:return
	Effects.air(ink,turn.weather,time)
	for i in 10:_vehicle(i)
	for j in 3:_lane(j)
	if motion>=0:Effects.resolve(ink,scene,turn,motion)

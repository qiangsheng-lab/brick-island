extends Control
## The profile is the maximum utilization of the whole bridge at each truck
## position, not the utilization of whichever member is being inspected.
const UI=preload("res://shared/ui/ui.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const Forces=preload("res://features/bridge/bridge_forces.gd")
signal moved(x:float)
var report:Dictionary
var current:Dictionary
var _dragging:=false
var _curve:Array=[]

func setup(result:Dictionary,model:Dictionary):
	report=result
	_curve=[result.frames[0]]
	for i in range(1,result.frames.size()):
		_segment(model,result.frames[i-1],result.frames[i])

func _segment(model:Dictionary,a:Dictionary,b:Dictionary):
	# Within an axle interval each part has a convex utilization curve.
	# Refine dips where two parts exchange the lead, only when opening.
	var mid:=Rules.at(model,(a.x+b.x)*.5)
	if b.x-a.x>.004 and (a.peak+b.peak)*.5-mid.peak>.002*maxf(1,report.peak):
		_segment(model,a,mid)
		_segment(model,mid,b)
	else:
		_curve.append(b)

func _axis()->Rect2:
	return Rect2(82,51,size.x-112,size.y-85)

func _point(f:Dictionary)->Vector2:
	var rect:=_axis()
	var t:=inverse_lerp(float(report.frames.front().x),float(report.frames.back().x),float(f.x))
	return Vector2(rect.position.x+t*rect.size.x,rect.end.y-rect.size.y*f.peak/maxf(report.peak,1.08))

func _gui_input(event:InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_dragging=event.pressed
		if not _dragging:return
	elif event is InputEventMouseMotion:
		if not _dragging or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):return
	else:return
	var rect:=_axis()
	var t:=clampf((event.position.x-rect.position.x)/rect.size.x,0,1)
	moved.emit(lerpf(report.frames.front().x,report.frames.back().x,t))
	accept_event()

func _text(s:String,x:float,y:float,px:int,color:String):
	draw_string(UI.BOLD,Vector2(x,y).round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(color))

func _draw():
	if report.is_empty() or current.is_empty() or size.y<115:return
	var rect:=_axis()
	var blue:=Color("2867f6")
	var red:=Color("e34436")
	var threshold:=_point({"x":0,"peak":1.0}).y
	_text("全桥用量随车位的变化",13,26,19,UI.NAVY)
	_text("拖动曲线移动卡车",231,26,16,"546e8c")
	_text("此刻 "+Forces.percent(current.peak),size.x-364,26,18,UI.BLUE)
	_text("全程峰值 "+Forces.percent(report.peak),size.x-189,26,18,"bf4224" if not report.ok else "0d8067")
	if report.peak>1.0:
		draw_rect(Rect2(rect.position,Vector2(rect.size.x,threshold-rect.position.y)),Color("fff0e9"))
	draw_line(Vector2(rect.position.x,rect.end.y),rect.end,Color("b7cce2"),2)
	draw_dashed_line(Vector2(rect.position.x,threshold),Vector2(rect.end.x,threshold),red,2,8)
	_text("100%",15,threshold+6,16,"bb3729")
	_text("上桥",rect.position.x-16,rect.end.y+24,16,"47627f")
	_text("桥中央",rect.get_center().x-24,rect.end.y+24,16,"47627f")
	_text("下桥",rect.end.x-16,rect.end.y+24,16,"47627f")
	var a:=_point(_curve[0])
	for i in range(1,_curve.size()):
		var b:=_point(_curve[i])
		if (a.y<threshold)!=(b.y<threshold):
			var cut:=a.lerp(b,inverse_lerp(a.y,b.y,threshold))
			draw_line(a,cut,red if a.y<threshold else blue,4,true)
			a=cut
		draw_line(a,b,red if b.y<threshold or a.y<threshold else blue,4,true)
		a=b
	var p:=_point(current)
	draw_line(Vector2(p.x,rect.position.y-7),Vector2(p.x,rect.end.y+2),Color("213453a9"),2.5,true)
	draw_circle(_point(report),6,Color("ff9e1b"),true,-1,true)
	draw_circle(p,9,Color(UI.NAVY),true,-1,true)
	draw_circle(p,5,Color.WHITE,true,-1,true)

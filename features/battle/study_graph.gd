extends Control
## Shared axes. Blue is solid and red is dashed so tied scores are visible.
const UI=preload("res://shared/ui/ui.gd")
const Mini=preload("res://features/battle/field_minimap.gd")
const Study=preload("res://core/strategy/field_study.gd")
var data:Array
var dual:=true

func setup(study:Study,s):
	name="StudyGraph"
	data=study.chart(s)
	dual=not study.labels(s)[1].is_empty()
	custom_minimum_size.y=100
	accessibility_name=study.trend(s)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _draw():
	if data.is_empty():return
	var peak:=1
	for d in data:peak=maxi(peak,maxi(d.blue,d.red if dual else 0))
	var rect:=Rect2(49,12,size.x-83,size.y-40)
	var left:int=data[0].tick
	var last:int=data.back().tick
	for i in 3:
		var y:=rect.position.y+i*rect.size.y*.5
		draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("c4d6eb"),1)
		if i!=1:draw_string(UI.BOLD,Vector2(0,y+5),str(peak if i==0 else 0),HORIZONTAL_ALIGNMENT_RIGHT,41,15,Mini.INK)
	for i in 2:
		var x:=rect.position.x+rect.size.x*i
		draw_string(UI.BOLD,Vector2(x-29,size.y-4),Study.clock(left if i==0 else last),HORIZONTAL_ALIGNMENT_CENTER,58,15,Mini.INK)
	for side in (2 if dual else 1):
		var pts:=PackedVector2Array()
		for d in data:
			var x:float=(d.tick-left)/float(maxi(1,last-left))
			var y:float=(d.blue if side==0 else d.red)/float(peak)
			pts.append(rect.position+Vector2(x,1.0-y)*rect.size)
		if pts.size()>1:
			if side==0:draw_polyline(pts,Mini.TEAMS[0],4.5,true)
			else:
				for i in range(1,pts.size()):
					draw_dashed_line(pts[i-1],pts[i],Mini.TEAMS[1],2.7,6.0,false,true)
		draw_circle(pts[-1],5-side*2,Mini.TEAMS[side],true,-1,true)

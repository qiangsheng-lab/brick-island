extends RefCounted
## These effects only consume the committed ledger. A marked contact can
## disappear behind a ridge again. Never trace the hidden end of a shot.
const FX=preload("res://shared/rendering/turns/effects.gd")
const UI=FX.UI
const SKY=Color("e1faff")
const SUN=Color("ffca3a")
const DARK=Color("16304e")
const INK=[Color("1789ff"),Color("ff7055")]

static func puff(c:Control,pt:Vector2,size:float,tint:Color):
	c.draw_circle(pt+Vector2.DOWN*4,19*size,Color("19385452"))
	for y in [3.,0.]:
		for v in [Vector3(-12,1,9),Vector3(0,-5,13),Vector3(11,0,10)]:
			var center:Vector2=pt+(Vector2(v.x,v.y)+Vector2.DOWN*y)*size
			c.draw_circle(center,v.z*size,Color("4361ba") if y else tint)
	c.draw_line(pt+Vector2(-7,1)*size,pt+Vector2(-4,1)*size,DARK,3,true)
	c.draw_line(pt+Vector2(4,1)*size,pt+Vector2(7,1)*size,DARK,3,true)

static func _bubble(c:Control,p:Vector2,q:Vector2,k:float,ink:Color):
	if k<=0 or k>1.4:return
	if k<1:
		var tail:=p
		for i in 6:
			var f:=clampf(k-(5-i)*.05,0.,1.)
			tail=p.lerp(q,f)+Vector2.UP*sin(f*PI)*minf(53,p.distance_to(q)*.38)
			c.draw_circle(tail,2+i,Color(ink,.18+i*.11))
		c.draw_circle(tail,8.6,ink)
		c.draw_arc(tail,8.6,0,TAU,20,SKY,1.9,true)
		c.draw_circle(tail-Vector2(2,2),2.8,Color.WHITE)
	else:FX._burst(c,q,(k-1.)*2.46,SUN)

static func _number(c:Control,pt:Vector2,text:String,tint:Color,k:float):
	if k<=0:return
	var start:=pt+Vector2(-16,-24-30*smoothstep(.0,.60,k))
	c.draw_string_outline(UI.BOLD,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,24,7,DARK)
	c.draw_string(UI.BOLD,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,24,tint)

static func _trail(c:Control,view,id:int,k:float):
	if k<=0 or k>=1:return
	var path:Array=view.outcome.paths[id]
	var last:=maxi(0,floori(k*(path.size()-1)))
	if last+1>=path.size() or path[last+1]==path[last]:return
	for j in 5:
		var idx:=clampf(k*(path.size()-1)-.22*j,0.,path.size()-1.)
		var pos:=floori(idx)
		var at:Vector2=view.project_cell(path[pos]).lerp(view.project_cell(path[pos+1]),idx-pos)
		var tile:=int(view.area.board.tiles[path[pos]])%20
		var ink:=Color("ffe1a2a4")
		if tile in [16,18]:ink=Color("b8fdffa6")
		elif tile in [3,6]:ink=Color("fffae255")
		if tile==16:
			for side in [-1,1]:c.draw_arc(at+Vector2(side*4,-j*2),j*1.9+2,0,TAU,16,ink,2,true)
		else:c.draw_circle(at+Vector2(sin(j+id)*5,-j),1.8+1.1*j,ink)

static func fog(c:Control,view,cell:int):
	var at:Vector2=view.project_cell(cell)
	var r:float=view.pixel*view.area.scale*3.
	for j in 13:
		var pos:=at+Vector2.from_angle(j*2.39)*sqrt(float(j)/13.)*r*.78*Vector2(1,view.tilt)
		c.draw_circle(pos,r*(.19+.03*(j%4)),Color("d2e9f887"))

static func paint(c:Control,view):
	var t:Dictionary=view.outcome
	var phase:float=view.motion
	var moving:=smoothstep(.03,.55,phase)
	for cell in t.smoke:fog(c,view,cell)
	for id in view.active:_trail(c,view,id,moving)
	for lock in t.locks:
		var k:float=clampf((moving*maxi(1,t.paths[0].size()-1)-lock.step)*.44+.18,0.,1.)
		if lock.to in view.active and k>0 and phase<.70:
			FX._burst(c,view.project_cell(lock.at),k,SUN)
	for wave in t.cloud_motion:
		var idx:=roundi(smoothstep(.15,.63,phase)*(wave.trail.size()-1))
		var pt:Vector2=view.project_cell(wave.trail[idx])+Vector2.UP*12
		if phase<.74 or (wave.hero<0 and not wave.leaked):puff(c,pt,1.,SKY)
		if wave.hero>=0:_bubble(c,view.project(view.spots[wave.hero]),pt,(phase-.55)*5.3,INK[0])
	for shot in t.shots:
		if shot.from not in view.active or shot.to not in view.active:continue
		var start:Vector2=view.project(view.spots[shot.from])-Vector2(0,12)
		var target:Vector2=view.project(view.spots[shot.to])-Vector2(0,10)
		_bubble(c,start,target,(phase-.56-(shot.from%4)*.012)*5.55,INK[shot.from/5])
	for hit in t.hits:
		if hit.id not in view.active:continue
		var at:Vector2=view.project(view.spots[hit.id])
		var lock:="挡下" if hit.loss==0 else "−%d"%hit.loss
		_number(c,at,lock,SUN,(phase-.74)*4)
	for heal in t.fixes:
		if heal.id in view.active:_number(c,view.project(view.spots[heal.id])+Vector2.RIGHT*17,"+%d"%heal.gain,Color("93ffc8"),(phase-.837)*6)
	for id in t.delivery:
		if id>=5 and id not in view.active:continue
		var f:=smoothstep(.78,.98,phase)
		if f<=0:continue
		var source:Vector2=view.project(view.spots[id])
		var end:Vector2=view.project_cell(view.area.board.marks[id/5])
		FX.parcel(c,source.lerp(end,f)-Vector2(0,55*sin(PI*f)),11.)
		FX._burst(c,end,smoothstep(.89,1.,phase),SUN)

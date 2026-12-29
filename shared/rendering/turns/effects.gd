extends RefCounted
## Effects follow the ledger, including intercepted damage and actual healing.
const UI=preload("res://shared/ui/ui.gd")
const SIDE=[Color("268bff"),Color("ff634d")]

static func parcel(c:Control,at:Vector2,r:float):
	c.draw_rect(Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2),Color("99541e"))
	c.draw_rect(Rect2(at-Vector2.ONE*(r-2),Vector2.ONE*(r-2)*2),Color("ffb331"))
	c.draw_rect(Rect2(at-Vector2(r*.18,r),Vector2(r*.36,2*r)),Color("fff3bd"))
	c.draw_line(at-Vector2(r,r*.34),at+Vector2(r,-r*.34),Color("b16324"),2)

static func marker(c:Control,at:Vector2,kind:String):
	match kind:
		"cargo":parcel(c,at,9)
		"cloud":
			for i in 2:
				var p:=at+Vector2((i*2-1)*6.0,(i*2-1)*2.0)
				var tint:=Color("729ce5" if i==0 else "ffffff")
				c.draw_circle(p-Vector2(4,0),4,tint)
				c.draw_circle(p-Vector2(0,2),6,tint)
				c.draw_circle(p+Vector2(5,0),4,tint)
		"beacon":
			c.draw_circle(at,4,Color("0754ad"))
			for angle in [0.,PI]:c.draw_arc(at,10,angle-.9,angle+.9,14,Color("0754ad"),2.4,true)
		_:
			c.draw_line(at+Vector2(-7,10),at-Vector2(7,10),Color("864914"),3)
			c.draw_colored_polygon(PackedVector2Array([at-Vector2(6,9),at+Vector2(11,-3),at+Vector2(-6,3)]),Color("c46808"))

static func air(c:Control,weather:int,time:float):
	if weather not in [3,4,5]:return
	var s:=c.size
	if weather==5:
		for j in 8:
			var x:=fposmod(time*16+j*237,s.x+350)-180
			for k in 6:
				c.draw_circle(Vector2(x+k*24,s.y*(.14+.29*(j%3))+cos(time+j)*8),38,Color(1,1,1,.028))
		return
	for j in 80:
		var fall:=time*(470 if weather==3 else 45)
		var p:=Vector2(fposmod(j*157.0-fall*.22,s.x),fposmod(j*113.0+fall,s.y+19))
		if weather==3:c.draw_line(p,p+Vector2(-4,15),Color(1,1,1,.48),1.6,true)
		else:c.draw_circle(p+Vector2(sin(j+time)*14,0),2+j%3*.6,Color(1,1,1,.77))

static func _burst(c:Control,end:Vector2,k:float,color:Color):
	if k<=0 or k>=1:return
	c.draw_arc(end,10+k*45,0,TAU,30,Color(color,1-k),4,true)
	for v in 10:
		var p:=Vector2.from_angle(v*.628)
		c.draw_line(end+p*(9+29*k),end+p*(18+38*k),Color(color,1-k),4,true)

static func resolve(c:Control,scene,turn:Dictionary,p:float):
	# A successful relay visibly returns the parcel to its own base.
	for lane in 3:
		var team:int=turn.delivered[lane]
		if team<0 or p<.52:continue
		var k:=smoothstep(.52,.96,p)
		var end_x:=.035 if team==0 else .965
		var dest:=Vector2(c.size.x*lerpf(.5,end_x,k),c.size.y*scene.lane_y(lane)-62+36*k)
		if k<1.:parcel(c,dest-Vector2(0,27*sin(k*PI)),13)
		_burst(c,dest,clampf((p-.85)*6.67,0,1),Color("ffe473"))
	for side in 2:
		for i in 5:
			var start:Vector2=scene.focus_point(side*5+i)+Vector2(0,-28)
			var lane:int=turn.plans[side].lanes[i]
			var order:int=turn.plans[side].orders[i]
			var info:Dictionary=turn.sides[1-side].lines[lane]
			if turn.plans[side].art and turn.plans[side].target==lane and i in turn.sides[side].lines[lane].crew:
				var k:=p*2.9
				if k<1:
					var aura:=Color("ffdf45")
					var buff:Dictionary=turn.sides[side].lines[lane]
					if buff.repair:aura=Color("31f4a7")
					elif buff.shield:aura=Color("5ffaff")
					for j in 5:
						var spark:=start+Vector2.from_angle(k+j*TAU/5)*(32+17*k)
						c.draw_line(spark-Vector2(6,0),spark+Vector2(6,0),aura,3,true)
						c.draw_line(spark-Vector2(0,6),spark+Vector2(0,6),aura,3,true)
			if turn.before[side][i]>0 and order==0:
				var end:=Vector2(c.size.x*.5,c.size.y*scene.lane_y(lane))
				if info.target>=0:end=scene.focus_point((1-side)*5+info.target)-Vector2(0,22)
				var k:=clampf((p-.095-.029*i)/.325,0,1)
				if k>0 and k<1:
					var at:=start.lerp(end,k)-Vector2(0,sin(PI*k)*(46+5*i))
					c.draw_line(at,at+(start-end).normalized()*17,Color(SIDE[side],.55),6,true)
					c.draw_circle(at,10,Color.WHITE)
					c.draw_circle(at,8,SIDE[side])
					c.draw_circle(at-Vector2(2,2),2.6,Color.WHITE)
				_burst(c,end,(p-.42-.029*i)*3.9,SIDE[side])
			elif order==1 and turn.before[side][i]>0 and p<.72:
				var center:=start+Vector2(0,6)
				c.draw_circle(center,52,Color(.24,.97,1,.24))
				c.draw_arc(center,53,0,TAU,38,Color("b6ffff"),4,true)
			var delta:int=turn.hp[side][i]-turn.before[side][i]
			if delta==0 or p<.54:continue
			var value:=("+%d" if delta>0 else "%d")%delta
			var pos:=start-Vector2(46,13+(p-.54)*42)
			pos.y=maxf(27,pos.y)
			c.draw_string_outline(UI.BOLD,pos,value,HORIZONTAL_ALIGNMENT_CENTER,92,28,7,Color("243757"))
			c.draw_string(UI.BOLD,pos,value,HORIZONTAL_ALIGNMENT_CENTER,92,28,Color("84ffbd" if delta>0 else "ffdf84"))

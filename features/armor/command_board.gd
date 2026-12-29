extends RefCounted
## An optional pause to study the actual lanes, with the same three boost
## actions available on the HUD. Viewing a lane only moves the camera.
const UI=preload("res://shared/ui/ui.gd")
const Lanes=preload("res://core/strategy/armor_lanes.gd")
const Battle=Lanes.Battle
const Minimap=preload("res://features/battle/field_minimap.gd")
const Terrain=preload("res://core/strategy/terrain_reader.gd")
const BLUE="1c61c9"
const RED="bd373a"
const INK="213453"
const SUB="496580"
const NAMES=["北线","中线","南线"]

static func open(page):
	var s:Battle=page.sim
	if not s or s.finished() or is_instance_valid(page._modal):return
	var view:=Lanes.read(s)
	var col:VBoxContainer=page._popup("三线态势   ·   已暂停")
	col.custom_minimum_size.x=1028
	var score:=UI.hbox(26)
	col.add_child(score)
	score.add_child(UI.label("信标每秒得分",19,INK,true))
	score.add_child(UI.label("蓝队 +%d"%s.owners.count(0),20,BLUE,true))
	score.add_child(UI.label("红队 +%d"%s.owners.count(1),20,RED,true))
	score.add_child(UI.spacer())
	var wait:=maxi(0,s.ready_at[0]-1-s.ticks)
	var policy:="突击持续 5 秒，每 12 秒可选一路" if s.ready() else ("再等 %.1f 秒可以下令"%(wait*Battle.STEP) if wait else "已下令，下一步生效")
	if page.replaying:policy="正在回放   ·   只能观察"
	score.add_child(UI.label(policy,17,SUB,true))
	for lane in view.rows:_row(page,col,lane,lane.index==view.suggested)
	var foot:=UI.hbox(18)
	col.add_child(foot)
	var box:=UI.vbox(4)
	foot.add_child(box)
	box.add_child(UI.label(_ask(view),19,"125c73",true))
	box.add_child(UI.label("黄色框是争夺区。蓝点和红点代表车辆，空心点在维修，回营车辆暂时不显示。",16,SUB))
	foot.add_child(UI.spacer())
	var back:=UI.btn("返回战场",page._close_popup,"soft")
	back.custom_minimum_size=Vector2(150,56)
	foot.add_child(back)

static func _row(page,col:VBoxContainer,line:Dictionary,suggested:bool):
	var s:Battle=page.sim
	var i:int=line.index
	var panel:=UI.panel("fff6e1" if suggested else "f1f6fc",14,17)
	col.add_child(panel)
	var row:=UI.hbox(16)
	panel.add_child(row)
	var side:=UI.vbox(6)
	side.custom_minimum_size.x=162
	row.add_child(side)
	var title:String=Battle.LANES[i]+("  ·  看一看" if suggested else "")
	side.add_child(UI.label(title,21,"94540c" if suggested else INK,true))
	var holder:="争夺中"
	if line.owner>=0:holder="蓝队守住" if line.owner==0 else "红队守住"
	elif line.control!=0:holder="蓝队推进" if line.control>0 else "红队推进"
	var color:=BLUE if line.control>0 else (RED if line.control<0 else SUB)
	side.add_child(UI.label(holder+"  %d%%"%absi(line.control),17,color,true))
	var ready:="可动   蓝 %d   红 %d"%line.active
	if line.boost or line.rival:ready="双方正突击" if line.boost and line.rival else ("蓝队正突击" if line.boost else "红队正突击")
	side.add_child(UI.label(ready,16,SUB))
	_land(side,Lanes.slowest(s,i))
	var middle:=UI.vbox(7)
	middle.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	middle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(middle)
	var track:=Control.new()
	track.custom_minimum_size=Vector2(476,56)
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	middle.add_child(track)
	track.draw.connect(_route.bind(track,s,i))
	var note:="区内  蓝 %d  对  红 %d     ·     "%line.near+_trend(line)
	middle.add_child(UI.label(note,17,INK,true))
	var camera:=UI.action("eye",page.inspect_lane.bind(i),"看"+NAMES[i],"white",20,18)
	camera.custom_minimum_size=Vector2(119,56)
	camera.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	camera.accessibility_description=title+"  "+note
	row.add_child(camera)
	var act:=UI.btn(NAMES[i]+"突击",page.send_lane.bind(i),"primary",18)
	act.custom_minimum_size=Vector2(130,56)
	act.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	act.disabled=page.replaying or not s.ready()
	act.accessibility_description="加快这一路的车速和装填，持续 5 秒"
	row.add_child(act)

static func _land(col:Control,slow:Dictionary):
	if slow.tile<0:
		col.add_child(UI.label("路面不减速",16,SUB))
		return
	var row:=UI.hbox(7)
	col.add_child(row)
	var chip:=Panel.new()
	chip.custom_minimum_size=Vector2(18,18)
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel",UI.box(_tile_color(slow.tile).to_html(),4,"a2b9c7"))
	row.add_child(chip)
	var caption:="%s减速 %d%%"%[Terrain.surface(slow.tile),roundi(100*(1.-slow.scale))]
	var label:=UI.label(caption,16,SUB)
	label.tooltip_text="这里标出该路线减速最多的路面"
	row.add_child(label)

static func _tile_color(tile:int)->Color:
	return Color(Minimap.LAND[tile]).lightened(.16) if tile<Minimap.LAND.size() else Color(SUB)

static func _trend(line:Dictionary)->String:
	if not line.trend.is_empty():
		var who:String=["蓝队占领","红队占领","回到中立"][posmod(line.trend.owner,3)]
		return "车数不变，约 %.1f 秒后%s"%[line.trend.ticks*Battle.STEP,who]
	if line.active[0]==0:return "蓝队都在维修或回营"
	if line.near[0]+line.near[1]==0:return "蓝队前车还差 %.1f 格"%line.lead[0]
	if line.delta==0:return "车数相同，进度暂时不动"
	return ("蓝队" if line.delta>0 else "红队")+"车多，守住信标"

static func _ask(view:Dictionary)->String:
	if view.suggested<0:return "看看哪一路需要等队友回来。没有合适的机会，也可以先不下令。"
	var line:Dictionary=view.rows[view.suggested]
	var name_:String=NAMES[line.index]
	match line.choice:
		Lanes.Choice.DEFEND:return name_+"的蓝色正在减少。要先守住这里，还是去争另一座信标？"
		Lanes.Choice.COUNTER:return "红队正在"+name_+"突击。跟着增援，还是趁机争另一座信标？"
		Lanes.Choice.TIE:return name_+"区内车数相同。如果有一辆蓝车去维修，进度会往哪边走？"
		Lanes.Choice.PUSH:return "先看"+name_+"的车数。突击能加快装填和车速，能直接增加占领进度吗？"
	return "先看"+name_+"，比较三路地形。哪一路能先赶到黄色框里？"

static func _route(node:Control,s:Battle,i:int):
	var width:=node.size.x
	var cell:=width/s.n
	var rows:=Battle.Fields.tracks(s.n)
	for j in 2:
		var z:int=rows[2*i+j]
		for x in s.n:
			var tile:=int(s.board.tiles[z*s.n+x])%20
			node.draw_rect(Rect2(x*cell,4+j*26,cell+.5,22),_tile_color(tile))
	var reach:=cell*Battle.BEACON_RADIUS
	var zone:=Rect2(width*.5-reach,2,2*reach,52)
	node.draw_rect(zone,Color("ffdc5960"))
	node.draw_rect(zone.grow(-1),Color("e9a210"),false,3,true)
	for u in s.units:
		if u.lane!=i or u.respawn:continue
		var pt:=Vector2((u.pos.x+.5)*cell,15 if roundi(u.pos.z)==rows[i*2] else 41)
		var radius:=minf(9.,cell*1.25)
		var tone:=Color(BLUE if u.team==0 else RED)
		node.draw_circle(pt,radius+1.5,Color.WHITE,true,-1,true)
		node.draw_circle(pt,radius,tone,true,-1,true)
		if u.repair>0:node.draw_circle(pt,radius*.55,Color.WHITE,true,-1,true)

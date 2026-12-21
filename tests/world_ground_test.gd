extends "res://tests/world_test.gd"
## Brush ids above the landmark tools must round-trip as base-20 tiles.
const Rules=preload("res://core/maps/world_placement.gd")
const Audio=preload("res://shared/audio/world_audio.gd")
const AT:=8*32+16
var page:=World.new()

func _permissions():
	var b:=Sim.create_map(32,true)
	for tile in [0,6,Sim.SHALLOW,Sim.ICE]:
		b.tiles[AT]=tile
		check(not Rules.paint_error(b,AT,Rules.GRAVEL).is_empty(),"No gravel over river or deck")
		check(Rules.paint_error(b,AT,Rules.ICE).is_empty()==(tile!=6),"Freeze water but leave bridges")
	b.tiles[AT]=Sim.ICE
	for tool in [3,6,7,8,9,10,11,12,13,14,15,18,19,20,21]:
		check(not Rules.paint_error(b,AT,tool).is_empty(),"No construction, planting or raising ice with tool "+str(tool))
	for kind in [0,1,2,3]:
		check(Rules.deployment_error(b,AT,0,kind).is_empty()==(kind!=2),"Only mobile units stand on ice")
	b.units.append([0,0,AT])
	check(not Rules.paint_error(b,AT,0).is_empty(),"Cannot thaw into deep water beneath a vehicle")
	check(Rules.paint_error(b,AT,Rules.FORD).is_empty(),"Can thaw into a ford")
	b.units.pop_back()
	for h in [0,1,5]:
		var k:=Rules.painted(20*h+1,Rules.GRAVEL)
		b.tiles[AT]=k
		check(k==20*h+Sim.GRAVEL and Rules.dry(k),"Gravel preserves elevation")
		for tool in [7,8,Rules.ICE]:
			check(not Rules.paint_error(b,AT,tool).is_empty(),"Gravel does not freeze or grow plants")
		for tool in [11,Rules.STAMP,18]:
			check(Rules.paint_error(b,AT,tool).is_empty(),"Gravel can support structures")
		check(Rules.deployment_error(b,AT,0,2).is_empty(),"Tower on gravel")

func _draw(tool:int,from:int,to:int):
	var name:String={Rules.ICE:"冰面",Rules.GRAVEL:"碎石",Rules.RAISE:"抬高"}[tool]
	for button in page.hud.find_children("*","Button",true,false):
		if button.text==name:
			button.pressed.emit()
			break
	check(page.selected==tool,"Brush selected from palette: "+name)
	page.changed=false
	page._paint(from)
	page._paint(to)

func _editor():
	var host:=TestHost.new()
	var b:=Sim.create_map(32,true)
	b.tiles[AT-1]=6
	b.tiles[AT]=0
	b.tiles[AT+1]=Sim.SHALLOW
	b.tiles[AT+2]=41
	host.data.world=b
	root.add_child(page)
	page.size=Vector2(1440,812)
	page.setup(host,"map")
	check(page.stage._bridge_rails(15,8).size()==2,"Deep water has a side railing")
	_draw(Rules.ICE,AT-1,AT+2)
	check(b.tiles.slice(AT-1,AT+3)==[6,Sim.ICE,Sim.ICE,41],"Freeze just river cells")
	check(page.stage._bridge_rails(15,8).is_empty(),"No barrier from the bridge to traversable ice")
	_draw(Rules.RAISE,AT,AT+1)
	check(page.undo_stack.size()==1 and b.tiles[AT]==Sim.ICE,"Raising ice rejected without history")
	_draw(Rules.GRAVEL,AT-1,AT+3)
	check(b.tiles.slice(AT-1,AT+4)==[6,Sim.ICE,Sim.ICE,40+Sim.GRAVEL,Sim.GRAVEL],"Spread gravel at two levels only on land")
	page._restore(true)
	check(page.board.tiles[AT+2]==41 and page.board.tiles[AT]==Sim.ICE,"Undo only gravel")
	page._restore(true)
	check(page.board.tiles[AT]==0 and page.board.tiles[AT+1]==Sim.SHALLOW,"Undo freeze")
	page._restore(false)
	page._restore(false)
	page.stage.pitch=1.56
	page.stage.update_camera()
	for i in range(AT,AT+4):
		var p:=page.stage.cell(i)
		check(page.stage.pick(page.stage.cam.unproject_position(p))==i,"Pick raised gravel and level ice")

func _drive():
	var data:=_fixture(32,4)
	data.rules.events=[]
	var b:=Sim.create_map(32,true)
	b.mode=4
	b.marks=[AT-7,AT+32,AT+7]
	b.units=[[0,0,AT-6]]
	b.tiles.fill(0)
	for i in range(-7,8):
		b.tiles[AT+i]=3 if absi(i)>=5 else (Sim.GRAVEL if i<0 else Sim.ICE)
	b.tiles[AT+32]=1
	data.map=b
	var sim:=Sim.new()
	sim.start(data)
	check(sim.stalled==0 and AT in sim.units[0].path,"Car crosses gravel and ice")
	var replay:=Sim.new()
	replay.start(JSON.parse_string(JSON.stringify(data)))
	var fastest:={}
	for i in 500:
		var p:Vector3=sim.units[0].pos
		sim.step()
		replay.step()
		if not sim.units[0].load and roundi(p.x) in [10,13,18]:
			fastest[roundi(p.x)]=p.distance_to(sim.units[0].pos)
		if sim.score[0]>0:break
	check(fastest.size()==3 and fastest[10]>fastest[13] and fastest[13]>fastest[18] and fastest[18]>0,"Road, gravel and ice have distinct speeds")
	check(sim.score[0]==1 and sim.events==replay.events,"JSON replay matches delivery")
	page.board=b
	page._begin(false)
	page._focus(0)
	var surfaces:=[]
	for i in 250:
		page._single_step()
		for label in ["碎石","冰面"]:
			if label in page.unit_label.text and label not in surfaces:surfaces.append(label)
		if page.sim.units[0].load:break
	check(surfaces==["碎石","冰面"],"Follow display reports each surface in order")
	page._stop()
	# A paved detour with two extra cells beats this long low-grip crossing.
	for i in range(-6,7):b.tiles[AT+i-32]=3
	sim.start(data)
	check(AT not in sim.units[0].path,"Prefer a nearby road over a long stretch of ice")
	var fx=page.stage.surface
	for tile in [40+Sim.GRAVEL,Sim.ICE]:
		b.tiles[AT]=tile
		var at:=sim.pos(AT)
		var pawn:={"from":at,"target":at+Vector3.RIGHT*.1}
		for weather in [0,3,4]:
			sim.weather=weather
			fx.reset()
			fx._contact(sim,at,0,0,1,1,0,{"track":true},false)
			var ground:=Audio._surface(sim,pawn)
			var chip=fx._items[fx.CHIP][0]
			check(chip.center.y>at.y and chip.center.y<at.y+.1,"Chip rides the actual terrain height")
			if tile==Sim.ICE:
				check(chip.tint.b>.95 and chip.dimensions.z>chip.dimensions.x*2,"Thin blue ice crystals")
				check(ground=="snow" and fx._items[fx.DROP].is_empty(),"No wading effects on ice")
			else:
				check(ground=={0:"gravel",3:"wet",4:"snow"}[weather],"Gravel audio follows weather")
				check((weather==3)==(not fx._items[fx.DROP].is_empty()),"Wet gravel only splashes in rain")

func _run():
	_permissions()
	_editor()
	_drive()
	page.queue_free()
	await process_frame
	print("World ground: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

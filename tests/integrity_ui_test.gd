extends "res://tests/support/ui_test.gd"
## Keep the simulation clock deterministic while the player taps real controls.
const Sim=preload("res://core/simulation/world_sim.gd")

func _run():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _tap("游戏乐园")
	await _tap("自定义推演")
	await _tap("水晶争夺")
	var p=game.page
	p.set_process(false)
	p.board=Sim.create_map(32,true)
	p.board.units=[[0,0,520],[1,2,522]]
	p._begin(false)
	p._single_step()
	var h=p.integrity_hud
	var vehicle:Dictionary=p.sim.units[0]
	check(vehicle.hp<vehicle.max_hp and h.action.visible,"Damaged vehicle is easy to locate")
	await _tap("查看受损单位")
	check(p.focus_i==0 and h.amount.text.contains(str(vehicle.hp)),"Focused vehicle shows exact HP")
	await _tap("损伤详情")
	check(is_instance_valid(p._modal),"Inspect the hit without advancing the clock")
	var labels:Array=p._modal.find_children("*","Label",true,false)
	check(labels.any(func(l):return l.text.contains("实际损失 %d 点"%vehicle.last_hit.damage)),"Report explains damage after armor")
	check(labels.any(func(l):return l.text.contains(vehicle.last_hit.cause)),"Report identifies the last hit")
	await _tap("返回推演")
	await _tap("原地维修")
	check(game.data.world_replay.get("services",[])==[[2,0]] and h.action.disabled,"Queue one repair in the recorded world")
	p._single_step()
	check(vehicle.repair>0 and h.detail.text.contains("维修中"),"Repair timer in card")
	for i in 20:p._single_step()
	check(vehicle.hp==vehicle.max_hp and h.action.disabled,"Repair complete")
	var index:int=p.sim.events.size()-1
	var event:Array=p.sim.events[index]
	check(event.size()==2 and p.sim.event_cells.has(index),"Location is separate from the v1 event")
	var where:int=p.sim.event_cells.get(index,-1)
	for i in 6:p._single_step()
	var clock:int=p.sim.ticks
	await _tap("记录")
	await _tap("定位事件 · "+event[1])
	check(p.stage.focus==p.stage.cell(where) and p.focus_i==-1,"History jumps to the original cell")
	check(p.sim.ticks==clock and not p.playing,"No hidden advance while reading events")
	p._begin(true)
	p._focus(0)
	for i in 2:p._single_step()
	check(p.sim.units[0].repair>0 and not p.integrity_hud.action.visible,"Read-only replay restores the request")
	game.data.world_replay.erase("integrity")
	p._begin(true)
	p._single_step()
	check(p.integrity_hud==null and p.sim.units[0].max_hp==0,"No damage in legacy recordings")
	p.board.units=[[0,1,520],[1,2,522]]
	p._begin(false)
	p._focus(0)
	p._single_step()
	check(p.integrity_hud.detail.text.contains("3.0 秒"),"Countdown explains passive stamina recovery")
	await _tap("原地休息")
	p._single_step()
	check(p.sim.units[0].repair>0 and p.integrity_hud.amount.text.contains("体力"),"Person can rest")
	p.board.mode=3
	p._begin(false)
	check(p.integrity_hud==null,"Peaceful missions hide service options")
	p.board.mode=2
	p.board.units=[[0,2,p.board.marks[1]-2]]
	p._begin(false)
	p.sim.wave=1
	for i in 11:p._single_step()
	await process_frame
	await _tap("定位 · 第 2 波云团抵达")
	check(p.stage.focus==p.stage.cell(p.board.marks[1]),"Header locates an incoming wave")
	p._focus(5)
	check(p.integrity_hud.title.text.contains("加强云") and not p.integrity_hud.action.visible,"Storm cloud is read-only")
	p._focus(0)
	await _tap("原地维修")
	p._single_step()
	check(p.sim.units[0].repair>0 and p.integrity_hud.title.text.contains("泡泡塔"),"Tower repair after a counterattack")
	var before:Dictionary=game.data.world_replay.duplicate(true)
	await _tap("返回布阵")
	await _tap("确认返回布阵")
	await _tap("换玩法")
	await _tap("经典战役")
	p=game.page
	p.set_process(false)
	await _tap("快速局")
	await _tap("井陉之战")
	p._begin(false)
	for i in 37:p._advance()
	await _tap("查看受损单位")
	await _tap("原地维修")
	check(p._replay.get("services",[])==[[38,p.focus_i]] and game.data.world_replay==before,"Separate mission repair recording")
	p._focus(p.sim.units.size()-1)
	check(not p.integrity_hud.action.visible,"Only blue team can be repaired in campaigns")
	game.home()
	for i in 4:await process_frame
	print("Integrity UI: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

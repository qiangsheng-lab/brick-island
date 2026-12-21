extends SceneTree
## Verify the shared battle services without constructing a 3D viewport.
const Clock=preload("res://core/simulation/battle_clock.gd")
const Snapshot=preload("res://core/simulation/battle_snapshot.gd")
const Page=preload("res://features/battle/battle_page.gd")
const Deployment=preload("res://features/battle/deployment_page.gd")
const Armor=preload("res://features/armor/armor.gd")
const Campaign=preload("res://features/campaign/campaign.gd")
const World=preload("res://features/map_editor/world.gd")

var checks:=0
var failures:=0

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _base(page:Script)->Script:
	return page.get_base_script()

func _initialize():
	check(_base(Armor)==Page,"Armored battles need playback only")
	check(_base(Deployment)==Page,"Unit placement uses the common battlefield")
	check(_base(Campaign)==Deployment,"Campaigns have no map editor")
	check(_base(World)==Deployment,"Custom maps use the same unit placement")
	_playback()
	_snapshots()
	print("Battle pages: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)

func _playback():
	var clock:=Clock.new()
	var ticks:=[]
	var tick:=func(interpolate:bool):ticks.append(interpolate)
	clock.start(false)
	check(is_equal_approx(clock.advance(0.04,tick),0.4) and ticks.is_empty(),"Accumulate partial frames")
	clock.playing=false
	check(is_equal_approx(clock.advance(1.0,tick),0.4) and ticks.is_empty(),"Pause retains the fractional tick")
	clock.single_step(tick)
	check(ticks==[false] and not clock.playing,"Manual step shows an endpoint and stays paused")
	clock.playing=true
	check(is_equal_approx(clock.advance(0.01,tick),0.1) and ticks==[false,true],"Resume at the displayed endpoint")
	for speed in [2.0,4.0,0.5,1.0]:
		clock.cycle_speed()
		check(clock.speed==speed,"Cycle playback speed")
	clock.start(true)
	ticks.clear()
	clock.advance(20.0,tick)
	check(clock.replaying and ticks.size()==5,"Replay clears old time and caps a long frame at half a second")
	clock.speed=4.0
	ticks.clear()
	clock.advance(0.5,func(interpolate:bool):
		ticks.append(interpolate)
		clock.playing=false)
	check(ticks==[true],"A final tick cancels the rest of a fast-forward frame")
	clock.start(false)
	check(clock.playing and not clock.replaying and clock.speed==1.0 and clock.advance(0.0,tick)==0.0,"New round resets clock")

func _snapshots():
	var board:={"tiles":[1,2]}
	var art:={"teams":[{"parts":[4],"program":[3]}]}
	var rules:={"events":[1]}
	var analyze:=func(parts):return {"speed":parts[0],"grip":2,"power":7,"extra":8}
	var compile_program:=func(program):return {"route":program[0]}
	var start:=Snapshot.capture(board,art,rules,analyze,compile_program)
	board.tiles.clear()
	art.teams[0].parts.clear()
	rules.events.clear()
	check(start.map.tiles==[1,2] and start.rules.events==[1],"Freeze the map and rules")
	check(start.teams[0].parts==[4] and start.teams[0].rules.route==3,"Freeze the team artwork and program")
	check(start.teams[0].stats=={"speed":4,"grip":2,"power":7},"Keep the established replay stats format")
	check(start.integrity==1 and start.solid_scenery and start.seed==4729,"Modern replay defaults")
	var saved:={"map":{"tiles":[1]}}
	var old:=Snapshot.replay(saved)
	old.map.tiles.clear()
	check(old.integrity==0 and not old.has("solid_scenery"),"Legacy replay keeps pre-damage and scenery rules")
	check(saved=={"map":{"tiles":[1]}},"Replay never modifies the saved profile")
	check(Snapshot.replay(start)==start and Snapshot.replay({}).is_empty(),"Modern and missing replays round-trip")

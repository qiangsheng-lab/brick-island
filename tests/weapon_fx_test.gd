extends SceneTree
## Render-only effects and synthetic one-shots must not mutate world state.
const FX=preload("res://shared/rendering/weapon_fx.gd")
const Audio=preload("res://shared/audio/world_audio.gd")
const Stage=preload("res://shared/rendering/world/world_stage.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const Build=preload("res://shared/rendering/assembly.gd")
var stage:=Stage.new()
var audio:=Audio.new()
var fx:=stage.weapon_fx
var checks:=0
var errors:=0

func _initialize():call_deferred("_run")

func vehicle(parts:Array)->Node3D:
	return Build.make(parts)

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		push_error(message)
		errors+=1

func _count()->Array:
	return fx.get_children().map(func(b):return b.multimesh.visible_instance_count)

func _sounds():
	var hashes:=[]
	for kind in Weapons.SPECS:
		var stream:AudioStreamWAV=FX.sound(kind)
		var data:=stream.data
		var peak:=0
		for i in data.size()/2:peak=maxi(peak,absi(data.decode_s16(i*2)))
		check(peak>9000 and peak<31000,"Audible unclipped tone "+kind)
		check(data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0 and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"Clean one-shot "+kind)
		check(stream==FX.sound(kind) and hash(data) not in hashes,"Distinct cached stream "+kind)
		hashes.append(hash(data))

func _range():
	for kind in Weapons.SPECS:
		fx.reset()
		fx.fire(kind,Vector3.UP,Vector3(4,1,0))
		fx.advance(.12)
		check(_count().max()>0,"Projectile flying for "+kind)
		fx.advance(.3)
		check(_count().max()>0,"Visible impact for "+kind)
		if kind in ["pulse_cannon","shield_emitter"]:
			check(fx._rings.multimesh.visible_instance_count>0,"Ring appears for "+kind)
		fx.advance(2)
		check(_count()==[0,0,0] and fx._shots.is_empty(),"Projectile and impact expire")
	for i in 180:fx.fire("bubble_cannon",Vector3.ONE,Vector3.ONE)
	fx.advance(.1)
	check(fx._shots.size()==FX.LIMIT and fx.get_child_count()==3,"Fixed batch and shot budgets")
	fx.reset()

func _team(key:String)->Dictionary:
	var pieces:=Build.Bricks.starter()
	if key!="":
		var next:=Weapons.Mount.suggest(pieces,key,Weapons.SPECS[key].color)
		pieces.append_array(next.parts)
		check(key in Weapons.equipped(pieces),"Connected test fixture "+key)
	return {"parts":pieces,"stats":{"speed":1,"grip":1},"rules":{"left":1,"right":1,"route":0,"pace":1}}

func _world(key:String,block:=false,defend:=false)->Sim:
	var snap:={"map":Sim.create_map(32,true),"teams":[_team(key),_team("shield_emitter" if block else "")],
		"rules":{"goal":10,"wave":8,"time":100}}
	var b:Dictionary=snap.map
	b.mode=2 if defend else 4
	var p:=16*32+9
	b.units=[[0,0,p],[1,0,p+4]]
	if key=="pulse_cannon" and not defend:b.units.append_array([[1,3,p+3+32],[1,3,p+4+32]])
	if defend:b.units=[[0,2,int(b.marks[1])-4]]
	var sim:=Sim.new()
	sim.start(snap)
	stage.remove_pawns()
	stage.load_world(b,true)
	stage.apply_sim(sim)
	stage.show_guidance(sim,0)
	stage.focus=stage.pawns[0].root.position+Vector3(2,.86,0)
	stage.zoom=5.8
	stage.pitch=.52
	stage.update_camera()
	audio.reset()
	audio.sync(sim,stage.pawns,0,1,true)
	return sim

func _case(key:String,block:=false,defend:=false):
	var sim:=_world(key,block,defend)
	var shooter:Dictionary=stage.pawns[0]
	check(shooter.has("reach") and shooter.reach.visible,"Followed unit shows range")
	var muzzle:=Vector3.ZERO
	if not defend:
		var gun:Node3D=shooter.model.get_child(sim.snap.teams[0].parts.size()-1)
		muzzle=gun.to_global(Vector3(0,1.36,1.5))
	sim.step()
	var original:=sim.units.duplicate(true)
	stage.apply_sim(sim)
	check(sim.shots.size()==(3 if key=="pulse_cannon" and not defend else 1),"Fixture generates correct shots")
	check(fx._shots.size()==sim.shots.size(),"Every hit has visual feedback")
	if defend:
		check(shooter.turrets[key].visible and fx._shots[0].caught,"Equipped defence tower collects cloud")
		muzzle=shooter.turrets[key].to_global(Vector3(0,1.36,1.5))
	check(fx._shots[0].from.is_equal_approx(muzzle),"Projectile starts at actual muzzle")
	if key=="pulse_cannon" and not defend:
		check(fx._shots.filter(func(f):return f.splash).size()==2,"One pulse with two secondary impacts")
	audio.sync(sim,stage.pawns,0,1,true)
	check(audio._cue.playing and audio._cue.stream==FX.sound("shield_emitter" if block else key),"Shot cue matches visible hit")
	check(audio.get_child_count()==4,"Fire and impacts respect audio voice limit")
	audio.sync(sim,stage.pawns,0,1,false)
	check(not audio._cue.playing,"Pausing or muting stops the shot cue")
	fx.step(sim,stage.pawns,Sim.STEP)
	stage.between(sim,.8)
	var visible:=_count()
	stage.between(sim,.8)
	check(visible==_count() and visible.max()>0 and fx._shots.size()==sim.shots.size(),"Pausing never duplicates or advances a shot")
	check(sim.units==original,"World presentation does not affect gameplay")
	for j in 4:
		sim.step()
		stage.apply_sim(sim)
	if block:check(fx._rings.multimesh.visible_instance_count>0 and fx._shells.multimesh.visible_instance_count>0,"Shield burst around the moving vehicle")
	if key=="frost_cannon" and not block and not defend:check(fx._cold.size()==1,"Chilled target has persistent ice")
	stage.show_guidance(sim,-1)
	check(not shooter.reach.visible,"Dropping focus hides the range")
	stage.remove_pawns()
	check(_count()==[0,0,0] and fx._shots.is_empty() and fx._cold.is_empty(),"No effects left in deployment or next replay")

func _fast():
	var sim:=_world("bubble_cannon")
	for j in 4:
		sim.step()
		stage.apply_sim(sim,false)
	audio.sync(sim,stage.pawns,0,4,true)
	check(sim.shots.is_empty() and audio._cue.playing and audio._cue.stream==FX.sound("bubble_cannon"),"High speed preserves cues between rendered frames")
	audio._cue.stop()
	audio.sync(sim,stage.pawns,1,2,true)
	check(not audio._cue.playing,"A focus or speed change cannot retrigger an old shot")

func _run():
	root.add_child(stage)
	stage.init(self)
	root.add_child(audio)
	_sounds()
	_range()
	for key in ["bubble_cannon","frost_cannon","pulse_cannon"]:
		_case(key)
	_case("bubble_cannon",true)
	_case("frost_cannon",false,true)
	_fast()
	stage.free()
	audio.free()
	await create_timer(.4).timeout
	print("Weapon FX: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

extends "res://tests/lab_test.gd"
## Exercise the mechanical lab independently of map/replay audio. This host
## has no UI chime, so a button click cannot pass as a running motor.
const VehicleAudio = preload("res://shared/audio/vehicle_audio.gd")
class SoundHost extends Host:
	var vault := {"store":{"sound":true}}
	func sound_enabled(): return vault.store.sound
	var dialog: Control

var host := SoundHost.new()
var page: Lab

func _open(parts:Array) -> void:
	if is_instance_valid(page): page.free()
	host.data.parts = parts
	page = Lab.new()
	host.add_child(page)
	page.size = Vector2(1440,812)
	page.setup(host)
	page.set_physics_process(false)

func _step(frames:=1) -> void:
	for i in frames: page._physics_process(1.0/60)

func _silent() -> bool:
	return not page.sounds._motor.playing and not page.sounds._ground.playing

func _rolling() -> bool:
	return page.sounds._motor.playing and page.sounds._ground.playing

func _run() -> void:
	root.add_child(host)
	_open(Bricks.starter())
	_check(_silent(),"No sound before starting")
	page.start.pressed.emit()
	_step()
	_check(_rolling(),"Start drives both motor and ground loops")
	var motor := page.sounds._motor
	var road := page.sounds._ground
	_check(motor.stream==VehicleAudio._bank.track and road.stream==VehicleAudio._bank.road,"Starter has tracks on pavement")
	var first_pitch := motor.pitch_scale
	_step(45)
	_check(motor.pitch_scale>first_pitch,"Motor winds up as the tracks accelerate")
	var cruising := motor.pitch_scale
	page.start.pressed.emit()
	_check(_silent(),"Pausing cuts both sounds immediately")
	page.start.pressed.emit()
	_step()
	_check(_rolling(),"Resuming restores both sounds")
	var before := page.pos
	host.dialog = Control.new()
	_step()
	_check(_silent() and page.pos==before,"Settings suspend the trial")
	host.dialog.free()
	host.vault.store.sound = false
	_step()
	_check(_silent() and page.pos!=before,"Mute does not stop movement")
	host.vault.store.sound = true
	_step()
	_check(_rolling(),"Unmuting during a run resumes playback")
	page._load_change(5)
	_check(_silent(),"Changing load resets both loops")
	page.start.pressed.emit()
	_step(45)
	_check(_rolling() and motor.pitch_scale<cruising,"Loaded motor sounds lower")
	page._load_change(-5)
	for i in 4:
		page.terrain_buttons[i].pressed.emit()
		_check(_silent(),"Changing lane stops the previous surface")
		page.start.pressed.emit()
		_step(6)
		var key:String = ["road","sand","mud","gravel"][i]
		_check(_rolling() and road.stream==VehicleAudio._bank[key],"Distinct lane sound for "+key)
		_check(road.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Surface loops for "+key)
		_advance(page)
		_check(page.ended and _silent(),"Both loops stop on completion or traction failure")
	page._terrain(0)
	host.data.program={"start":[["move",4],["wait",1],["turn",90],["move",-3]]}
	page.program_btn.pressed.emit()
	_step()
	_check(_rolling(),"Programmed movement starts the motor")
	for i in 240:
		if page.command_index>0:break
		_step()
	_step(10)
	_check(page.command_index==1 and _silent(),"Wait command stays silent")
	_step(60)
	_check(page.command_index==2 and is_zero_approx(page.speed) and _rolling(),"Powered pivot uses track speed")
	for i in 180:
		if page.command_index==3:break
		_step()
	_step(3)
	_check(page.speed<0 and _rolling(),"Reversing also drives the sound")
	_advance(page)
	_check(page.ended and _silent(),"End of program stops both loops")
	_open(Bricks.presets()["闪电越野车"])
	page.start.pressed.emit()
	_step(3)
	_check(_rolling() and page.sounds._motor.stream==VehicleAudio._bank.tyre,"Tyres use a distinct motor loop")
	page._reset()
	_check(_silent(),"Reset stops both loops")
	host.vault.store.sound=false
	page.start.pressed.emit()
	_step(4)
	_check(page.running and _silent() and not host.toasts.is_empty(),"Starting muted shows a hint without overriding the setting")
	host.vault.store.sound=true
	_open([])
	page.start.pressed.emit()
	_step()
	_check(not page.running and _silent(),"No drivetrain, no running sound")
	host.free()
	await create_timer(.4).timeout
	print("Lab audio: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

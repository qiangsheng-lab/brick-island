extends "res://tests/bridge_ui_test.gd"
## Use the actual bridge page in an isolated test profile. Step the animation
## by hand so the short pause between progressive loads is observable.
func _rolling()->bool:
	var sound=game.page.sounds
	return sound._motor.playing and sound._ground.playing

func _silent()->bool:
	var sound=game.page.sounds
	return not sound._motor.playing and not sound._ground.playing

func _run():
	root.size=Vector2i(1440,900)
	var old:=Vault.new()
	old.open()
	var original:=old.store.duplicate(true)
	old.store.sound=true
	old.store.auto_update=false
	old.profile().erase("bridges")
	check(old.write(),"Use isolated sound-enabled profile")
	await _launch()
	var p=game.page
	p.set_process(false)
	await _tap("开始试车")
	p._process(.1)
	check(_silent(),"An incomplete bridge cannot start a truck sound")
	await _slot(1)
	await _tap("开始试车")
	p._process(.1)
	check(_rolling(),"Trial starts the motor and wooden deck sound")
	var pitch:float=p.sounds._motor.pitch_scale
	await _tap("暂停")
	check(_silent(),"Pause stops both loops immediately")
	await _tap("1 倍速")
	await _tap("继续")
	p._process(.1)
	check(_rolling() and p.sounds._motor.pitch_scale>pitch,"Resume follows the new trial speed")
	var before:float=p.run.progress
	game._back()
	p._process(.1)
	check(_silent() and before==p.run.progress,"Leave-trial confirmation stops motion and sound")
	game.vault.store.sound=false
	await _tap("继续试车")
	p._process(.1)
	check(_silent() and p.run.progress>before,"Mute leaves the trial running")
	game.vault.store.sound=true
	p._process(.1)
	check(_rolling(),"Restoring sound during the crossing resumes the loops")
	p._open_lab()
	p._process(.1)
	check(_silent(),"Engineering notes suspend trial sounds")
	p._close_lab()
	p._process(.1)
	check(_rolling(),"The truck resumes on returning to the bridge")
	await _tap("停止试车，继续改造")
	check(_silent(),"Editing does not leave a truck sound behind")
	await _tap("逐级加重")
	for i in 50:
		p._process(.1)
		if p.run.passed==1:break
	check(p.run.passed==1 and _silent(),"Loading the second weight is quiet")
	for i in 6:
		p._process(.1)
		if p.run.tested==2 and p.run.progress>0:break
	check(p.run.tested==2 and _rolling(),"The next crossing restarts the truck")
	await _drive()
	check(_silent() and p.run.phase=="result","Results stop the motor on overload")
	p._begin_duel()
	await _slot(1)
	await _tap("交卷试车")
	p._process(.1)
	check(_rolling(),"A family challenge has truck sound")
	await _drive()
	check(p.handoff and _silent(),"The handoff screen is quiet")
	game.free()
	old.store=original
	old.write()
	await create_timer(.4).timeout
	print("Bridge audio: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

extends "res://tests/support/ui_test.gd"
const Nav=preload("res://app/navigation/navigation.gd")
const VM=preload("res://core/programming/code_vm.gd")

func _open():
	await _tap("成长手册")
	await _tap("进阶挑战")
	var frame:=root.get_visible_rect().grow(1)
	for q in Nav.CHALLENGES:
		var name_:String=game.words.text("quest."+q.key)
		var button:=_find(name_)
		check(button and frame.encloses(button.get_global_rect()),"Challenge fits "+name_)
		check(game.words.text("goal."+q.key) in button.accessibility_name,"Goal available to assistive tech")

func _loops():
	for sample in [
		[[["repeat",4],["wait",1],["end",0]],false],
		[[["repeat",1],["move",2],["end",0]],false],
		[[["move",2],["move",2]],false],
		[[["repeat",2],["walk",1],["end",0]],true]
	]:
		var vm:=VM.new()
		var result:=vm.run({"start":sample[0]},true)
		check(result.error=="" and vm.repeated_action==sample[1],"Count execution of an action inside its loop")
	await _open()
	await _tap("循环高手")
	await _tap("范例与收藏")
	await _tap("履带巡游")
	var p=game.page
	p.set_process(false)
	await _tap("运行")
	check(p.playing and not game.vault.profile().badges.has("loop"),"Loading an example and starting is not a completed run")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(paused and p.playing,"Keep the current code instruction until resume")
	await _tap("继续游戏")
	for i in VM.MAX_STEPS+2:
		if p.finished:break
		p._advance()
	check(p.finished and game.vault.profile().badges.get("loop",false),"Repetition award on finishing playback")
	await _tap("首页")

func _solo():
	await _open()
	await _tap("猫咪侦探")
	await _tap("我来找")
	var p=game.page
	var spots:Array=p.plan.spots.duplicate()
	for i in 3:
		check(not game.vault.profile().badges.has("seek"),"A solo win needs all three cats")
		await _tap("Cell%d"%spots[i])
	check(p.sim.view().status=="won" and game.vault.profile().badges.get("seek",false),"All found by the child")
	check(not game.vault.profile().badges.has("spots"),"Never store hidden locations with awards")
	await _tap("换玩法")
	await _tap("首页")

func _run():
	root.size=Vector2i(1024,768)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await _loops()
	await _solo()
	for q in Nav.CHALLENGES:
		if q.key in ["loop","seek"]:continue
		await _open()
		await _tap(game.words.text("quest."+q.key))
		check(game.current==q.route,"Right route for "+q.key)
		game.home()
	var score:=Nav.stars(game.vault.profile(),Nav.CHALLENGES)
	check(score.score==2 and score.next=="cargo","Visiting routes grants no new stars")
	for q in Nav.QUESTS:game.earn(q.key)
	game.home()
	await _tap("成长手册")
	check(_find("运货能手")!=null,"The guide recommends challenges after all first steps")
	await _tap("去试试")
	check(game.current=="lab","Next goes to the first remaining experiment")
	game.home()
	game.flush()
	var disk:=Vault.new()
	disk.open()
	check(Nav.stars(disk.profile()).score==8 and Nav.stars(disk.profile(),Nav.CHALLENGES).score==2,"All stars use the existing badge archive")
	await _profile(1)
	check(Nav.stars(game.vault.profile()).score==0,"No awards shared across siblings")
	game.queue_free()
	for i in 3:await process_frame
	print("Growth challenges: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

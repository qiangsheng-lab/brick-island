extends "res://tests/support/ui_test.gd"
## tools/test.sh supplies an empty, temporary XDG_DATA_HOME for this test.
const Credits=preload("res://app/credits.gd")

func _run():
	var here:=OS.get_user_data_dir()
	var legacy:=here.get_base_dir().path_join("BrickCommander")
	if here.get_file()!="BrickIslandCommunity" or DirAccess.dir_exists_absolute(legacy):
		push_error("Expected a fresh community profile in a temporary data directory")
		quit(1)
		return
	check(DirAccess.make_dir_recursive_absolute(legacy)==OK,"Simulated sibling install")
	var profiles:=[]
	for i in 4:
		profiles.append({"name":"Test %d"%i,"work":Vault.fresh("Legacy %d"%i),"versions":[],"trash":[]})
	var payload:=JSON.stringify({"version":1,"active":1,"profiles":profiles,"auto_update":true})
	var path:=legacy.path_join("atelier.json")
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(payload)
	file.close()
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var previous:String=game.data.title
	check(game.vault.store.active==0 and not previous.begins_with("Legacy"),"No automatic import")
	check(not game.updates.supported() and game.updates.manifest_url().is_empty(),"Offline by default")
	var envelope:=JSON.stringify({"format":"BrickCommander-1","payload":payload,"digest":payload.sha256_text()})
	var choices:=Vault.unpack(envelope)
	check(choices.size()==4,"Read legacy backup")
	if choices.size()==4:
		game._copy_work(choices[2].work)
		game.flush()
		check(game.data.title=="Legacy 2" and game.vault.profile().versions[0].work.title==previous,"Import one work and retain a checkpoint")
		check(game.vault.store.active==0 and not game.vault.store.get("auto_update",false),"Keep profile and preferences")
		check(FileAccess.get_file_as_string(path)==payload,"Leave the sibling installation alone")
		check(JSON.parse_string(game.vault.archive()).format=="BrickCommander-1","Manual backup remains compatible")
	game.vault.store.sound=false
	await _tap("家庭档案与设置")
	await _tap("家长设置")
	await _tap("开源许可与署名")
	var menu:=game.dialog.find_children("*","OptionButton",true,false)[0] as OptionButton
	var body:=game.dialog.find_children("*","TextEdit",true,false)[0] as TextEdit
	check(menu.item_count==Credits.TOPICS.size() and menu.item_count>=9,"All credits sections available")
	for i in menu.item_count:
		menu.select(i)
		menu.item_selected.emit(i)
		check(body.text.length()>80,"Read local notice "+menu.get_item_text(i))
		await process_frame
		check(root.get_visible_rect().encloses(body.get_global_rect()),"Credits fit tablet")
	game._back()
	check(_find("开源许可与署名")!=null,"Back from notices returns to settings")
	game.free()
	await process_frame
	print("Community checks: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

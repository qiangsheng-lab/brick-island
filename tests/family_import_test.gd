extends "res://tests/support/ui_test.gd"
## A separate Android app cannot read the former Community Edition sandbox.
## Exercise the same archive picker data, confirmation and save as a player.

func _packet(data:Dictionary)->String:
	var payload:=JSON.stringify(data)
	return JSON.stringify({"format":"BrickCommander-1","payload":payload,"digest":payload.sha256_text()})

func _start():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

func _check_guards(family:Dictionary):
	var store:=Vault.new()
	store.open()
	check(store.can_import_family(),"First launch permits migration")
	var original:=store.store.duplicate(true)
	for change in [{"name":"My child"},{"campaign":{"0":{"stars":1}}},{"badges":{"build":true}},
			{"trash":family.profiles[2].trash},{"versions":family.profiles[2].versions},{"bridges":{"draft":{}}}]:
		store.store.profiles[3].merge(change,true)
		check(not store.can_import_family() and not store.import_family(family),"Protect inactive player "+str(change.keys()[0]))
		store.store=original.duplicate(true)
	store.profile().work.parts[0].x+=1
	check(not store.import_family(family),"Never replace a single edited brick")
	store.store=original.duplicate(true)
	store.recovered=true
	check(not store.import_family(family),"Never touch a recovered save")
	store.recovered=false
	for state in [Vault.LoadState.DAMAGED,Vault.LoadState.NEWER]:
		store.state=state
		check(not store.import_family(family),"Never touch a protected save")
	store.state=Vault.LoadState.NEW
	check(not store.import_family({"profiles":family.profiles,"active":4}),"Refuse out-of-range active player")
	check(not store.import_family({}),"Refuse invalid data")
	check(not FileAccess.file_exists(Vault.FILE),"Rejected copies never write")
	check(store.write(),"Persist the pristine save")
	var before:=FileAccess.get_file_as_string(Vault.FILE)
	store.open()
	check(store.can_import_family(),"A clean restart is still eligible")
	# A directory occupying the temporary file simulates a failed write.
	var temp:=Vault.FILE+".new"
	check(DirAccess.make_dir_absolute(temp)==OK,"Block temporary output")
	check(not store.import_family(family),"Stop when storage is unavailable")
	check(store.can_import_family() and FileAccess.get_file_as_string(Vault.FILE)==before,"No change to live or disk data on error")
	check(DirAccess.remove_absolute(temp)==OK,"Unblock temporary output")

func _run():
	var raw:=FileAccess.get_file_as_string("res://tests/legacy_v1.fixture")
	check(Vault.read_family(raw.replace("旧版塔防","损坏")).is_empty(),"Verify the original archive digest")
	var old:Dictionary=JSON.parse_string(JSON.parse_string(raw).payload)
	var newer:=old.duplicate(true)
	newer.version=2
	check(Vault.read_family(_packet(newer)).is_empty(),"Reject future backups")
	old.auto_update=true
	old.last_check="2020-01-01"
	old.channel={"base_url":"https://other.invalid/"}
	old.menu_locale="en"
	old.profiles[1].name="旧家庭"
	old.profiles[1].bridges={"draft":{"deck":[2.0,3.0,5.0]}}
	old.profiles[2].badges={"battle":true}
	var family:=Vault.read_family(_packet(old))
	check(family.size()==2 and family.profiles==old.profiles and family.active==2,"Extract only players and active index")
	_check_guards(family)

	root.size=Vector2i(1440,900)
	await _start()
	game.vault.store.sound=false
	game.vault.store.mirror=true
	game.vault.store.auto_update=false
	game.vault.store.menu_locale="zh_CN"
	game.flush()
	var before:=FileAccess.get_file_as_string(Vault.FILE)
	game.family_center.import_choices(family)
	await _tap("迁入全部家庭档案")
	await _tap("取消")
	check(_find("迁入全部家庭档案")!=null and FileAccess.get_file_as_string(Vault.FILE)==before,"Cancel returns to choices with no import")
	await _tap("迁入全部家庭档案")
	game._back()
	check(_find("迁入全部家庭档案")!=null,"Back preserves the choices")
	game.close_dialog()
	game._toggle_language()
	game.family_center.import_choices(family)
	check(_find("Current project")!=null,"Translate the status, keep project names as saved")
	await _tap("Import all family profiles")
	check(_find("Import profiles")!=null,"Confirmation is translated")
	await _tap("Cancel")
	game.close_dialog()
	game._toggle_language()
	# The destination can cease to be pristine between preview and confirmation.
	game.family_center.import_choices(family)
	await _tap("迁入全部家庭档案")
	game.vault.store.profiles[3].name="New player"
	await _tap("确认迁入")
	check(game.vault.store.profiles[3].name=="New player" and game.data.title!="旧版塔防","Recheck at the final tap")
	game.close_dialog()
	game.vault.store.profiles[3].name=Vault.NAMES[3]
	game.family_center.import_choices(family)
	await _tap("迁入全部家庭档案")
	await _tap("确认迁入")
	check(game.current=="studio" and not is_instance_valid(game.dialog) and game.data.title=="旧版塔防","Ready at home with the imported work")
	check(game.vault.store.profiles==old.profiles and game.vault.store.active==2,"All four players and progress moved")
	check(game.vault.store.mirror and not game.vault.store.sound and game.words.locale=="zh_CN","Local controls, sound and language preserved")
	check(not game.vault.store.auto_update and not game.vault.store.has("last_check") and not game.vault.store.has("channel"),"No update consent or endpoint imported")
	game.free()
	await _start()
	check(game.vault.store.profiles==old.profiles and not game.vault.can_import_family(),"Progress survives a restart")
	check(game.vault.profile().campaign["0"].stars==2 and game.vault.profile().trash.size()==1,"Campaign and trash recovered")
	check(game.vault.profile().badges.battle and game.vault.store.profiles[1].bridges.draft.deck.size()==3,"Badges and bridge draft recovered")
	game.family_center.import_choices(family)
	check(_find("迁入全部家庭档案")==null,"Existing profiles cannot be replaced")
	await _tap("昨天的作品")
	check(game.current=="build" and game.data.title=="昨天的作品" and game.vault.profile().versions[0].work.title=="旧版塔防","One-project copy still checkpoints the current work")
	game.free()
	await process_frame
	print("Family import: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

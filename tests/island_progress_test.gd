extends "res://tests/support/ui_test.gd"
const Nav=preload("res://app/navigation/navigation.gd")

func _boot():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await process_frame
	await process_frame

func _description()->String:
	return _find("成长手册").accessibility_description

func _run():
	root.size=Vector2i(1024,768)
	await _boot()
	check("0 / 12" in _description() and "小小设计师" in _description(),"First task visible on home")
	await _tap("成长手册")
	game._back()
	check(not is_instance_valid(game.dialog),"Direct guide closes to home")
	await _tap("家庭档案与设置")
	await _tap("成长手册")
	game._back()
	check(_find("切换档案")!=null,"Family guide returns to family")
	game._back()
	await _tap("成长手册")
	await _tap("去试试")
	check(game.current=="build","Guide starts the right activity")
	game.page.selected=[0]
	game.page._paint("ac2458")
	await process_frame
	var star:Control=game.star_notice
	check(is_instance_valid(star) and "小小设计师" in star.accessibility_name,"Identify the new star")
	check(star.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,"Feedback cannot steal a tap")
	check(game.bar.get_global_rect().encloses(star.get_global_rect()),"Award stays in the header")
	game.page._paint("32bda6")
	check(star==game.star_notice,"Only the first edit triggers feedback")
	game.toast("保存提示")
	check(not star.get_global_rect().intersects(game.snackbar.get_global_rect()),"System notices keep their own space")
	await _tap("首页")
	check(not is_instance_valid(game.star_notice) and "1 / 12" in _description() and "试车员" in _description(),"Next task and score refreshed")
	await _profile(1)
	check("0 / 12" in _description(),"No shared awards")
	await _profile(0)
	game.flush()
	game.queue_free()
	await process_frame
	await _boot()
	check("1 / 12" in _description(),"Progress survives restart")
	game.earn("build")
	check(not is_instance_valid(game.star_notice),"No repeat after restart")
	for q in Nav.ALL_QUESTS:game.earn(q.key)
	game.home()
	check("12 / 12" in _description() and "下一步" not in _description(),"Completion has no nonexistent next activity")
	check(Nav.stars({"badges":{"build":"false","lab":1,"map":true,"other":true}}).score==1,"Reject malformed award values")
	check(Nav.stars({"badges":[]}).score==0,"Legacy data may have no valid badges")
	var profile:Dictionary=game.vault.profile()
	profile.turns={"campaign":{"enabled":true}}
	for broken in [false,[],{"rev":1,"tab":"armor"},{"version":"bad","field":[]},{"rev":999,"tab":"campaign"}]:
		profile.turns.campaign.merge({"drill":false,"map_resume":broken,"resume":broken},true)
		check(game.saved_turn("campaign")=="","Invalid map header is skipped")
		profile.turns.campaign.drill=true
		check(game.saved_turn("campaign")=="","Invalid drill header is skipped")
	game.queue_free()
	await process_frame
	print("Home progress: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

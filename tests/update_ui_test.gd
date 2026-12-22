extends SceneTree

const OfflineUpdates=preload("res://tests/update_channel.gd")
const CHANNEL=OfflineUpdates.TEST_CHANNEL
const Vault=preload("res://core/storage/storage.gd")
var checks:=0
var errors:=0
var game

func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		printerr("Run via tools/test.sh using isolated temporary storage.")
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(description)

func _launch(channel:Dictionary=CHANNEL):
	game=load("res://main.tscn").instantiate()
	game.updates=OfflineUpdates.new(channel)
	root.add_child(game)

func _press(text:String):
	var scope:Node=game.dialog if is_instance_valid(game.dialog) else game
	for b in scope.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text==text or b.tooltip_text==text):
			b.pressed.emit()
			return
	check(false,"Missing button "+text)

func _has_text(text:String)->bool:
	for control in game.dialog.find_children("*","Control",true,false):
		if (control is Label or control is Button) and control.text.contains(text): return true
	return false

func _reply(body:PackedByteArray):
	game.updates.request_completed.emit(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),body)

func _without_channel(old:Vault):
	# A legacy opt-in or an imported channel-like value must not enable networking.
	old.store.auto_update=true
	old.store.last_check="2020-01-01"
	old.store.channel=CHANNEL
	check(old.write(),"Save an opted-in profile")
	_launch({})
	await process_frame
	check(not game.updates.supported() and game.updates.requests==0,"No startup check")
	check(game.vault.store.last_check=="2020-01-01","Never advance the scheduler offline")
	check(not is_instance_valid(game.update_dot),"No update badge offline")
	_press("家庭档案与设置")
	check(not _has_text("更新"),"No family update hint offline")
	_press("家长设置")
	check(_has_text("当前版本") and _has_text("离线运行"),"Show local version without an update service")
	check(not _has_text("更新") and not _has_text("检查") and not _has_text("下载"),"No update controls offline")
	var panel=game.dialog
	game._toggle_updates()
	game.check_update()
	game._start_check()
	game.updates.check()
	check(game.dialog==panel and game.updates.requests==0 and game.vault.store.auto_update,"Ignore disabled actions")
	var body:=FileAccess.get_file_as_bytes("res://tests/stable.fixture")
	game.updates.available=OfflineUpdates.parse(body,CHANNEL)
	game.updates.checked.emit(game.updates.available,"")
	check(game.updates.download_url().is_empty() and not _has_text("下载"),"Cached data cannot enable a download")
	game._download_update()
	check(game.dialog==panel,"A direct download action has no effect")
	game.free()
	old.store.erase("channel")

func _run():
	var old:=Vault.new()
	old.open()
	var original:=old.store.duplicate(true)
	await _without_channel(old)
	old.store.erase("auto_update")
	old.store.erase("last_check")
	old.profile().work.title="来自旧版的作品"
	check(old.write(),"Write a legacy family profile")
	_launch()
	await process_frame
	check(game.updates.requests==0 and not game.update_dot.visible,"An old save starts offline")
	_press("家庭档案与设置")
	_press("家长设置")
	_press("检查更新")
	check(_has_text(ProjectSettings.get_setting("application/config/name")),"Update dialog uses the project name")
	check(game.updates.requests==1 and _has_text("正在检查"),"Settings opens a check")
	_press("取消")
	check(not game.updates.busy and _has_text("家长设置"),"Cancel returns to settings")
	_press("检查更新")
	_reply("{}".to_utf8_buffer())
	check(_has_text("没有通过验证") and not _has_text("在浏览器中下载"),"Invalid release offers no download")
	_press("重新检查")
	var body:=FileAccess.get_file_as_bytes("res://tests/stable.fixture")
	_reply(body)
	check(_has_text("无需下载") and not _has_text("在浏览器中下载"),"Current build cannot reinstall or downgrade")
	_press("返回设置")
	_press("自动检查已关")
	game.flush()
	game.free()
	# Simulate an older installed version without changing any published data.
	ProjectSettings.set_setting("application/config/version_code",1)
	_launch()
	check(game.updates.requests==1 and not is_instance_valid(game.dialog),"Daily check starts without a dialog")
	_press("作品库")
	_reply(body)
	check(game.update_dot.visible and _has_text("作品库"),"New release does not interrupt an open dialog")
	game._back()
	_press("家庭档案与设置")
	_press("家长设置")
	_press("查看新版")
	check(_has_text("发现新版本") and _has_text("在浏览器中下载"),"New release allows a deliberate download")
	check(game.updates.download_url()==game.updates.available.url,"A newer verified update has a download URL")
	game.updates.available.url="https://different.invalid/sample.apk"
	check(game.updates.download_url().is_empty(),"Never open an edited URL")
	_press("稍后再说")
	check(not is_instance_valid(game.dialog),"Dismiss without downloading")
	game.flush()
	game.free()
	_launch()
	check(game.updates.requests==0,"No second automatic check on the same day")
	check(game.data.title=="来自旧版的作品","Legacy work survives checks and restarts")
	game.free()
	old.store=original
	old.write()
	# Give the audio mixer time to release pending WAV playbacks after teardown.
	await create_timer(.4).timeout
	print("Update UI checks: ",checks," / failures: ",errors)
	quit(1 if errors else 0)

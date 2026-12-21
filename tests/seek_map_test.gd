extends SceneTree
const Maps=preload("res://features/hide_seek/seek_map.gd")
const Vault=preload("res://core/storage/storage.gd")

class TestHost extends "res://app/main.gd":
	var writes:=0
	func _ready():
		vault.open()
		data=vault.profile().work
		theme=Theme.new()
		theme.default_font=preload("res://assets/sans.otf")
	func save(): writes+=1

var host
var checks:=0
var errors:=0
var chosen:=-1

func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		printerr("Run via tools/test.sh using isolated temporary storage.")
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func _button(label:String)->Button:
	for b in host.dialog.find_children("*","Button",true,false):
		if b.text==label or b.name==label: return b
	return null

func _press(label:String):
	var b:=_button(label)
	check(b!=null and not b.disabled,"Missing or disabled button "+label)
	if b and not b.disabled: b.pressed.emit()

func _select(kind:int): chosen=kind

func _run():
	root.size=Vector2i(1440,900)
	host=TestHost.new()
	root.add_child(host)
	var atlas:=Maps.new()
	atlas.setup(host)
	check(atlas.tiles==Maps.ORIGINAL and not host.vault.profile().has("seek_map"),"Default board does not change old saves")
	for k in 5:
		var icon:=atlas.texture(k)
		check(icon!=null and icon.get_size().x>=320 and atlas.texture(k)==icon,"Loaded and cached tile "+str(k))
	atlas.begin_edit()
	atlas.set_tile(-1,3)
	atlas.set_tile(12,1)
	atlas.set_tile(1,401)
	check(atlas.tiles==Maps.ORIGINAL,"Invalid stamps are ignored")
	atlas.set_tile(1,2)
	atlas.discard()
	check(host.writes==0 and atlas.tiles==Maps.ORIGINAL,"Cancel discards edits")
	atlas.begin_edit()
	atlas.edit_pattern(_select)
	await process_frame
	_press("清空")
	check(_button("完成").disabled,"An empty shape cannot be saved")
	_press("Ink5")
	_press("Pixel21")
	_press("Pixel27")
	_press("Ink0")
	_press("Pixel21")
	_press("完成")
	check(chosen==4 and atlas.pattern[27]==5 and atlas.pattern.count(0)==41,"Set pattern colors and erase")
	atlas.edit_pattern(_select)
	_press("清空")
	_press("取消")
	check(atlas.pattern[27]==5,"Closing the pattern editor leaves the draft intact")
	atlas.set_tile(0,4)
	host.vault.checkpoint()
	host.data.parts=[]
	atlas.pick_work(_select)
	check(_button("用这个作品").disabled,"Reject an empty assembly")
	var item=host.vault.profile().versions[0]
	_press(item.name.left(11)+"  "+item.stamp.substr(5,11))
	for i in 4: await process_frame
	_press("用这个作品")
	check(chosen==5,"Saved work is available as a brush")
	atlas.set_tile(2,chosen)
	atlas.set_tile(10,chosen)
	var snap:=atlas.texture(chosen)
	check(snap.get_size()==Vector2(Maps.FRAME),"Captured work thumbnail")
	host.vault.profile().versions=[]
	atlas.commit()
	check(host.writes==1 and host.vault.profile().seek_map.pictures.size()==1,"Distinct snapshot stored once")
	check(atlas.tiles[2]==5 and atlas.tiles[0]==4,"Both kinds of custom tile survive commit")
	var roundtrip:=JSON.new()
	roundtrip.parse(JSON.stringify(host.vault.store))
	host.vault.store=roundtrip.data
	atlas.setup(host)
	check(atlas.tiles[10]==5 and atlas.pattern[27]==5 and atlas.texture(5).get_size()==Vector2(Maps.FRAME),"Snapshot survives removal of original work and JSON roundtrip")
	host.vault.store.active=1
	atlas.setup(host)
	check(atlas.tiles==Maps.ORIGINAL and atlas.pattern==Maps.HEART,"A second family profile starts independently")
	host.vault.store.active=0
	atlas.setup(host)
	atlas.begin_edit()
	atlas.reset_tiles()
	atlas.commit()
	check(host.vault.profile().seek_map.pictures.is_empty(),"Unused thumbnails pruned")
	host.vault.profile().seek_map={"pattern":["not a color"],"tiles":Maps.ORIGINAL.duplicate(),"pictures":[{"png":"broken"}]}
	host.vault.profile().seek_map.tiles[0]=5
	atlas.setup(host)
	check(atlas.pattern==Maps.HEART and atlas.tiles==Maps.ORIGINAL,"Invalid profile data falls back safely")
	host.free()
	await process_frame
	print("Seek map checks: ",checks," / failures: ",errors)
	quit(1 if errors else 0)

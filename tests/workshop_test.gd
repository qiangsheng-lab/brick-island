extends SceneTree
## Set XDG_DATA_HOME to a temporary directory before running the storage test.
const Nav=preload("res://app/navigation/navigation.gd")
const A=preload("res://shared/rendering/assembly.gd")
const B=preload("res://shared/rendering/bricks.gd")
const Vault=preload("res://core/storage/storage.gd")
var host
var page
var checks:=0
var errors:=0
func _initialize():
	if OS.get_environment("BRICK_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		printerr("Run via tools/test.sh using isolated temporary storage.")
		quit(2)
		return
	call_deferred("_run")

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		push_error(description)
		errors+=1

func tap(control:Control):
	await click(control.get_global_rect().get_center())

func tap_label(label:String):
	await process_frame
	await process_frame
	var scope:Node=host.dialog if is_instance_valid(host.dialog) else host
	for b in scope.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text==label or b.tooltip_text==label):
			await tap(b)
			return
	check(false,"Missing button "+label)
	quit(1)
	await process_frame

func switch_profile(index:int):
	await tap_label("家庭档案与设置")
	await tap_label("切换档案")
	await tap_label(host.vault.store.profiles[index].name)

func click(pt:Vector2):
	await button(pt,true)
	await button(pt,false)

func button(pt:Vector2,pressed:bool):
	var e:=InputEventMouseButton.new()
	e.position=pt
	e.global_position=pt
	e.pressed=pressed
	e.button_index=1
	root.push_input(e,true)
	await process_frame

func drag(a:Vector2,b:Vector2):
	await button(a,true)
	for i in range(1,6):
		var e:=InputEventMouseMotion.new()
		e.position=a.lerp(b,i/5.0)
		e.relative=(b-a)*.2
		e.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(e,true)
		await process_frame
	await button(b,false)

func _run():
	root.size=Vector2i(1440,900)
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	await process_frame
	check(host.current=="studio","Landing page")
	await tap_label("开始拼装")
	check(host.current=="build","Open the current model")
	page=host.page
	for i in 5: await process_frame
	var n:int=host.data.parts.size()
	check(n>60,"Starter build")
	check(host.stats().connected==2,"Powered on both sides")
	print("size ",page.size," tools ",page.tools.get_rect()," run ",page.run.get_rect())
	check(not page.tools.get_global_rect().intersects(page.run.get_global_rect()),"Toolbar overlaps the test button")
	for key in B.presets():
		var pieces:Array=B.presets()[key]
		var rotated:Array=pieces
		for i in 4: rotated=A.turn(rotated)
		for i in pieces.size():check(A.grid(pieces[i])==A.grid(rotated[i]),"360 degree rotation drift on "+key)
	var pt:Vector2=page.bench.cam.unproject_position(Vector3(9,0,4))+page.global_position
	check(page._inside(pt-page.global_position),"Drop target should be visible")
	await tap(page.parts_grid.get_child(0))
	check(page.payload.size()==1,"Tap card to pick up")
	await click(pt)
	check(host.data.parts.size()==n+1,"Tap grid to place")
	print("position ",pt," part ",host.data.parts.back())
	check(int(host.data.parts.back().x)==8,"Projected touch and world coordinate line up")
	await tap(page.paint_buttons["ff4b43"])
	check(host.data.parts.back().c=="ff4b43","Tap paint")
	await tap(page.tool_buttons.rotate)
	check(host.data.parts.back().r==1,"Rotate selected brick")
	await tap(page.tool_buttons.flip)
	check(host.data.parts.back().get("flip",false),"Mirror selected brick")
	await tap(page.tool_buttons.delete)
	check(host.data.parts.size()==n,"Delete selection")
	await tap(page.tool_buttons.undo)
	check(host.data.parts.size()==n+1,"Undo delete")
	await tap(page.tool_buttons.redo)
	check(host.data.parts.size()==n,"Redo delete")
	await drag(page.parts_grid.get_child(1).get_global_rect().get_center(),pt)
	check(host.data.parts.size()==n+1,"Drag from tray")
	await tap(page.tool_buttons.eye)
	check(page.bench.peeled,"X-ray state")
	await tap(page.tool_buttons.eye)
	await tap(page.category_buttons["轮履"])
	await tap(page.parts_grid.get_child(0))
	check(is_instance_valid(host.dialog),"Track assembly panel")
	await process_frame
	await process_frame
	await tap(page._wait_track.auto)
	check(page._wait_track.preview.links==B.LINKS,"Install a closed tread with automatic completion")
	await tap(page._wait_track.accept)
	check(page.payload.size()==1 and page.payload[0].kind=="track","Wizard passes a placeable tread into the workshop")
	page.cancel_tool()
	await process_frame
	await tap_label("作品库")
	await tap_label("保存新版本")
	await tap_label("确定")
	var prev:Array=host.data.parts.duplicate(true)
	await tap_label("新建作品")
	await tap_label("空白底板")
	check(host.data.parts.is_empty(),"Start from scratch")
	await tap_label("作品库")
	await tap_label("上一个作品")
	check(host.data.parts.is_empty(),"Previewing the older version leaves the blank model alone")
	await tap_label("打开副本")
	check(host.data.parts==prev,"Snapshot restore")
	await switch_profile(1)
	check(host.data.parts.size()==n,"Profile work isolation")
	await switch_profile(0)
	check(host.data.parts==prev,"Original profile intact")
	for tab in ["lab","code","people","map","battle","build"]:
		if host.current!="studio":await tap_label("首页")
		if tab=="battle":await tap_label("游戏乐园")
		await tap_label(Nav.TITLES[Nav.parent(tab)])
		await tap_label(Nav.TITLES["task0" if tab=="battle" else tab])
		check(host.current==tab,"Menu navigation "+tab)
		if tab=="code":
			await process_frame
			await tap(host.page.library.get_child(0))
		await process_frame
	host.flush()
	var other:=Vault.new()
	other.open()
	check(other.profile().work.parts.size()==n+1,"Cold start keeps pieces")
	var restored:Dictionary=other.profile().work.world
	check(restored.n==64 and restored.tiles.size()==64*64,"New profiles save a full 64×64 island")
	# JSON loads numeric arrays as floats, while the generator uses integers.
	for key in ["tiles","marks"]:
		check(PackedFloat64Array(restored[key])==PackedFloat64Array(host.data.world[key]),"Cold start keeps "+key)
	check(other.profile().work.actor.has("members"),"Characters saved")
	check(other.profile().work.program.has("start"),"Program saved")
	host.data=other.profile().work
	for tab in ["build","lab","people","code","map","battle"]:
		host.go(tab)
		await process_frame
		await process_frame
	var raw:=other.archive()
	var imported:=Vault.unpack(raw)
	check(imported.size()>=4 and imported[0].work.parts.size()==n+1,"Archived works survive export and import")
	if imported.is_empty(): quit(1);return
	check(Vault.unpack(raw.replace("brick_2x2","broken_2x2")).is_empty(),"Damaged export rejected")
	host.home()
	await process_frame
	await process_frame
	check(host.current=="studio","Home menu")
	check(host.vault.profile().badges.get("build") and host.vault.profile().badges.get("code"),"Progress saved")
	host._copy_work(imported[0].work)
	await process_frame
	check(host.current=="build" and host.data.parts.size()==n+1,"Import without removing an earlier version")
	var file=FileAccess.open(Vault.FILE,FileAccess.WRITE)
	file.store_string("{incomplete")
	file.close()
	other.open()
	check(other.recovered,"Falls back to the previous save on malformed JSON")
	print("Workshop & combined project checks: ",checks," / failures: ",errors)
	quit(1 if errors else 0)

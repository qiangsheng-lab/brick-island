extends "res://tests/support/ui_test.gd"
const A=preload("res://shared/rendering/assembly.gd")
var p
var bench

func _grid(x:int,z:=0)->Vector2:
	return bench.cam.unproject_position(Vector3(x,0,z))+p.global_position

func _choose():
	await _click(p.parts_grid.get_child(1).get_global_rect().get_center())
	await process_frame

func _inspect():
	var fresh:=A.make(p.parts,false)
	check(bench.model.get_child_count()==fresh.get_child_count(),"Model length agrees with the assembly")
	for i in fresh.get_child_count():
		var part:Node3D=bench.model.get_child(i)
		var ref:=fresh.get_child(i)
		check(part.transform.is_equal_approx(ref.transform),"Fresh pose on piece %d"%i)
		check(bench.boxes[i]==A.grid(p.parts[i]),"Current picking bounds %d"%i)
	fresh.free()

func _touch(id:int,pt:Vector2,down:bool,canceled:=false):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pt
	e.pressed=down
	e.canceled=canceled
	root.push_input(e,true)
	await process_frame

func _run():
	root.size=Vector2i(1280,800)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.vault.store.sound=false
	await _tap("开始拼装")
	p=game.page
	bench=p.bench
	p.selected=[0]
	var old:Node3D=bench.model.get_child(1)
	p._paint(p.parts[0].c)
	check(p.before.is_empty() and not game.vault.profile().get("badges",{}).has("build"),"Same paint does not waste history or earn a star")
	p._paint("123456")
	check(bench.model.get_child(1)==old and p.before.size()==1,"Keep the unchanged tracks")
	p._history(false)
	p.selected=[0]
	p._paint(p.parts[0].c)
	check(p.after.size()==1,"Unchanged paint leaves redo available")

	await _tap("作品库")
	await _tap("新建作品")
	await _tap("空白底板")
	p=game.page
	bench=p.bench
	await process_frame
	await _choose()
	check(not p.payload.is_empty() and not p.repeat_piece,"Single placement by default")
	await _tap("连续放置")
	for x in [-3,0,3]:
		check(p._inside(_grid(x)-p.global_position),"Open grid target")
		await _click(_grid(x))
	check(p.parts.size()==3 and p.repeat_piece and p.payload.size()==1,"Three taps add three blocks")
	check(not p.repeat_button.get_global_rect().intersects(p.head.get_global_rect()),"Repeat never covers title")
	await _tap("取消")
	check(p.parts.size()==3 and p.payload.is_empty() and not p.repeat_piece,"Cancel cannot delete a placed piece")
	await _tap("撤销")
	check(p.parts.size()==2,"Undo each repeated piece separately")
	await _tap("重做")
	await _click(_grid(0))
	check(p.selected==[1],"Select middle piece")
	var first:Node3D=bench.model.get_child(0)
	await _tap("镜像")
	await _tap("旋转")
	_inspect()
	await _tap("镜像")
	_inspect()
	await _tap("拆除")
	check(p.parts.size()==2 and bench.model.get_child(0)==first,"Deleting the middle keeps the previous piece")
	_inspect()
	await _tap("撤销")
	_inspect()

	bench.target=Vector3(48,1,0)
	bench.frame()
	await _choose()
	var saved:Array=p.parts.duplicate(true)
	var depth:int=p.before.size()
	await _click(_grid(50))
	check(p.before.size()==depth and p.parts==saved and p.payload.size()==1,"Out of bounds leaves a second chance")
	check(not p.loupe.visible and not bench.temp,"No red ghost after release")
	await _click(_grid(46))
	check(p.before.size()==depth+1 and p.parts.size()==4 and p.payload.is_empty(),"Retry succeeds without reselecting")
	p.payload=p._parts_at(p.selected)
	p.indices=p.selected.duplicate()
	p._drop(_grid(50)-p.global_position)
	check(p.selected==[3] and p.payload.is_empty() and p.before.size()==depth+1,"Invalid move retains original selection")
	p.payload=p._parts_at(p.selected)
	p.indices=p.selected.duplicate()
	p._drop(_grid(46)-p.global_position)
	check(p.before.size()==depth+1 and p.indices.is_empty(),"Stationary move does not change history")

	await _choose()
	var at:=_grid(46)
	await _touch(1,at,true)
	p.gesture="drop"
	p._preview(at-p.global_position)
	await _touch(2,at+Vector2(100,0),true)
	await _touch(2,at,false)
	await _touch(1,at,false)
	check(not p.multi_touch and p.gesture=="" and not p.loupe.visible and not bench.temp,"Pinch clears the preview")
	check(p.parts.size()==4 and p.payload.size()==1,"Pinch neither drops nor loses a picked part")
	await _touch(0,at,true)
	p.gesture="drop"
	await _touch(0,at,false,true)
	check(p.gesture=="" and p.touch_points.is_empty() and p.parts.size()==4,"Cancelled finger never commits")
	await _tap("取消")
	game.queue_free()
	for i in 3:await process_frame
	print("Workshop input: %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)

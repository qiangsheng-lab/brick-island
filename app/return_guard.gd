extends ColorRect
## A foreground handoff is separate from a page's own pause or popup.
## Keep the whole simulation still until a fresh tap, including on resume.
const UI=preload("res://shared/ui/ui.gd")
signal continued

func show_pause(words,activity:String):
	process_mode=Node.PROCESS_MODE_WHEN_PAUSED
	color=Color("102a4dd9")
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box:=UI.panel("ffffff",30,26)
	center.add_child(box)
	box.custom_minimum_size.x=472
	var col:=UI.vbox(17)
	box.add_child(col)
	for spec in [[words.text("pause.title"),29,UI.NAVY],[words.text("pause.hint")%activity,19,"425f80"]]:
		var text:=UI.label(spec[0],spec[1],spec[2],true)
		text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(text)
	var resume:=UI.action("play",_continue,words.text("pause.continue"),"primary",24,22)
	resume.custom_minimum_size.y=66
	resume.focus_mode=FOCUS_ALL
	col.add_child(resume)
	get_tree().paused=true
	resume.grab_focus()

func _continue():
	if not visible:return
	hide()
	get_tree().paused=false
	continued.emit()
	queue_free()

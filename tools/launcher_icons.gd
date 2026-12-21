extends SceneTree
## Generate both full-colour launcher layers from the community icon.
## Run with godot --headless --script tools/launcher_icons.gd
## The themed silhouette in mark_mono.svg is drawn separately.
const SOURCE := "res://assets/mark.svg"
const HEADER := '<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="-42 -42 212 212">\n'

func _initialize():
	var source := FileAccess.get_file_as_string(SOURCE)
	var background := source.find('<linearGradient id="blueprint"')
	var paint := source.find('<linearGradient id="shell"')
	var end := source.find("</defs>")
	var builder := source.find('<g id="builder"')
	if background < 0 or paint <= background or end <= paint or builder <= end:
		printerr("Expected blueprint and shell gradients followed by builder artwork in ", SOURCE)
		quit(1)
		return
	var backdrop := "<defs>\n  "+source.substr(background,paint-background).strip_edges()+"\n</defs>\n"
	backdrop += '<rect x="-42" y="-42" width="212" height="212" fill="url(#blueprint)"/>\n</svg>\n'
	var foreground := "<defs>\n  "+source.substr(paint,end-paint)+"</defs>\n"+source.substr(builder)
	var layers := {"mark_adaptive":foreground,"mark_background":backdrop}
	for layer in layers:
		var file := FileAccess.open("res://assets/"+layer+".svg",FileAccess.WRITE)
		if file==null:
			printerr(error_string(FileAccess.get_open_error()))
			quit(1)
			return
		file.store_string(HEADER+layers[layer])
	quit()

extends SceneTree
## Build the desktop/legacy icon, Android layers and bilingual launch art.
## Raw sources under docs/.gdignore are available without an editor import.

func _initialize():
	var logo := Image.load_from_file("res://docs/brand/logo.png")
	var sky := Image.new()
	var backdrop := FileAccess.get_file_as_string("res://assets/mark_background.svg")
	var mono := FileAccess.get_file_as_string("res://docs/brand/mono.svg")
	if logo == null or logo.is_empty() or sky.load_svg_from_string(backdrop, 2.0) != OK \
			or sky.get_size() != Vector2i(864, 864) or not mono.contains('viewBox="0 0 128 128"'):
		printerr("Expected a transparent mascot, 432 px sky and 128-unit themed artwork")
		quit(1)
		return
	logo.convert(Image.FORMAT_RGBA8)
	logo.fix_alpha_edges()

	# Crop the central 72 dp of the adaptive sky. Only legacy icons need
	# rounded corners. The launcher supplies its own mask on Android 8+.
	var icon := sky.get_region(Rect2i(144, 144, 576, 576))
	icon.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var mask := Image.new()
	mask.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><rect width="512" height="512" rx="114"/></svg>')
	for y in 512:
		for x in 512:
			var color := icon.get_pixel(x, y)
			color.a = mask.get_pixel(x, y).a
			icon.set_pixel(x, y, color)
	var head := logo.duplicate() as Image
	head.resize(458, 458, Image.INTERPOLATE_LANCZOS)
	icon.blend_rect(head, Rect2i(Vector2i.ZERO, head.get_size()), Vector2i(27, 36))

	# Lower the helmet a little to keep both leaves inside the 66 dp circle.
	var adaptive := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	logo.resize(236, 236, Image.INTERPOLATE_LANCZOS)
	adaptive.blit_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), Vector2i(98, 105))
	mono = mono.replace('viewBox="0 0 128 128"', 'viewBox="-56 -57 240 240"')
	mono = mono.replace('width="512" height="512"', 'width="432" height="432"')
	var file := FileAccess.open("res://assets/mark_mono.svg", FileAccess.WRITE)
	if file == null or icon.save_png("res://assets/mark.png") != OK \
			or adaptive.save_png("res://assets/mark_adaptive.png") != OK:
		printerr("Could not write launcher images")
		quit(1)
		return
	file.store_string(mono)
	file.close()
	# Only the two selected vectors belong in the game. Keep the reference
	# files available at their public docs/brand URLs.
	for title in ["wordmark-zh.svg", "wordmark-en.svg"]:
		if DirAccess.copy_absolute("res://docs/brand/" + title, "res://assets/launch/" + title) != OK:
			printerr("Could not copy ", title)
			quit(1)
			return
	quit()

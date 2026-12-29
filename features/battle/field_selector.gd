extends HBoxContainer
## One set of size options across the gallery, tank setup and side rails.
const UI = preload("res://shared/ui/ui.gd")
const Sim = preload("res://core/simulation/world_sim.gd")

func setup(current: int, changed: Callable, compact:=false, quick:="快速局"):
	add_theme_constant_override("separation", 6)
	var choices := ButtonGroup.new()
	for n: int in Sim.FIELD_SIZES:
		var title: String = quick if n==Sim.QUICK_FIELD else Sim.FIELD_NAMES[n]
		var color := ("dark" if compact else "primary") if n==current else "soft"
		var button := UI.btn("%s %d×%d" % [title, n, n], changed.bind(n), color, 16 if compact else 18)
		button.custom_minimum_size = Vector2(0 if compact else 144, 49)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = title
		button.accessibility_name = "%s，边长 %d 格" % [title, n]
		if compact:
			for state in ["normal","hover","pressed","disabled"]:
				var style:=button.get_theme_stylebox(state)
				style.content_margin_left=4
				style.content_margin_right=4
		button.toggle_mode = true
		button.button_group = choices
		button.button_pressed = n == current
		add_child(button)

extends HBoxContainer
## A single size choice for all chapters or all tank formations.
const UI = preload("res://shared/ui/ui.gd")
const Sim = preload("res://core/simulation/world_sim.gd")

func setup(current: int, changed: Callable):
	add_theme_constant_override("separation", 6)
	var choices := ButtonGroup.new()
	for n: int in [Sim.DEFAULT_FIELD, Sim.QUICK_FIELD]:
		var title := "大地图" if n == Sim.DEFAULT_FIELD else "快速局"
		var button := UI.btn("%s  %d×%d" % [title, n, n], changed.bind(n), "primary" if n == current else "soft", 18)
		button.custom_minimum_size = Vector2(151, 48)
		button.tooltip_text = title
		button.accessibility_name = "%s，边长 %d 格" % [title, n]
		button.toggle_mode = true
		button.button_group = choices
		button.button_pressed = n == current
		add_child(button)

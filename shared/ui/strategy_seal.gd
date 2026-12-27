extends Control
## A souvenir for a completed practice. The word order is the same as the
## lesson title, read left to right. A three-character name ends in a star.
const UI = preload("res://shared/ui/ui.gd")
const INK := "b43624"
const PAPER := "fff4d9"
const SIDE := 62
var title:String

func _init(text:String):
	title = text
	accessibility_name = "兵法印  " + title
	name = "StrategySeal"
	custom_minimum_size = Vector2.ONE * SIDE
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw():
	draw_set_transform(Vector2.ONE * (SIDE / 2), -.08)
	draw_style_box(UI.box(PAPER,9,INK,3,3), Rect2(-28,-28,56,56))
	draw_style_box(UI.box(PAPER,6,INK,1), Rect2(-23,-23,46,46))
	for i in 4:
		var origin := Vector2(-20 + (i % 2)*20, -4 + (i / 2)*20)
		var glyph := title[i] if i < title.length() else "★"
		draw_string(UI.BOLD, origin, glyph, HORIZONTAL_ALIGNMENT_CENTER,20,18,Color(INK))

extends Control
## Illustrated mission selection. A single button owns each card's entire hit area.
const UI=preload("res://shared/ui/ui.gd")
const Art=preload("res://shared/ui/campaign_art.gd")
const Rules=preload("res://core/simulation/campaign_rules.gd")
const Fields=Rules.Fields
const FieldSelector=preload("res://features/battle/field_selector.gd")
const ACCENTS=["17618b","af5722","96314a","375794","9d4e2c","11756f"]

static func stars(count:int,dim:=25)->HBoxContainer:
	var group:=UI.hbox(4)
	for j in 3:
		var symbol:=TextureRect.new()
		symbol.texture=UI.icon("star",dim)
		symbol.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		symbol.modulate=Color("fa9d0b" if count>j else "c4d2e2")
		group.add_child(symbol)
	return group

static func _pass_through(control:Control):
	control.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for c in control.get_children():_pass_through(c)

func setup(records:Dictionary,select:Callable,n:int,change_size:Callable):
	name="CampaignGallery"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop:=ColorRect.new()
	backdrop.color=Color("ebf3fb")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack:=UI.vbox(19)
	center.add_child(stack)
	var row:=UI.hbox(15)
	stack.add_child(row)
	row.add_child(UI.label("选择战役",35,UI.NAVY,true))
	var sizes:=FieldSelector.new()
	sizes.setup(n,change_size)
	row.add_child(sizes)
	row.add_child(UI.label("你指挥蓝队，任选一关开始布阵",18,"536e8e"))
	row.add_child(UI.spacer())
	var total:=0
	for i in Fields.NAMES.size():total+=int(records.get(Rules.record_key(i,n),{}).get("stars",0))
	row.add_child(UI.label("大地图星星" if n==Rules.Sim.DEFAULT_FIELD else "快速局星星",18,"51678a"))
	var star:=TextureRect.new()
	star.texture=UI.icon("star",29)
	star.modulate=Color("f39e09")
	star.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(star)
	row.add_child(UI.label("%d / %d"%[total,3*Fields.NAMES.size()],23,UI.NAVY,true))
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",22)
	grid.add_theme_constant_override("v_separation",21)
	stack.add_child(grid)
	for i in Fields.NAMES.size():
		grid.add_child(_card(i,select.bind(i),records.get(Rules.record_key(i,n),{})))
	var footer:=UI.label("两种地图分别记录星星和用时。原有成绩保留在快速局。战役取材于历史故事，布阵不会改动你的地图。",17,"58708f")
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(footer)

func _card(i:int,select:Callable,record:Dictionary)->Button:
	var mission:Dictionary=Rules.MISSIONS[i]
	var card:=UI.btn("",select)
	card.name="Chapter%d"%(i+1)
	card.tooltip_text=Fields.NAMES[i]
	card.accessibility_name=Fields.NAMES[i]+" · "+mission.task
	card.custom_minimum_size=Vector2(412,285)
	for state in ["normal","hover","pressed"]:
		var edge:="ffffff" if state=="normal" else "3982ff"
		card.add_theme_stylebox_override(state,UI.box("ffffff" if state!="pressed" else "e7f1ff",21,edge,3,9))
	var image:=TextureRect.new()
	image.texture=Art.texture(i)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	UI.place(image,0,0,394,155)
	var frame:=Panel.new()
	frame.add_theme_stylebox_override("panel",UI.box("ffffff",14))
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	UI.place(frame,9,9,394,155)
	card.add_child(frame)
	frame.add_child(image)
	var number:=PanelContainer.new()
	number.add_theme_stylebox_override("panel",UI.pad(UI.box("182c4ae8",10),5))
	number.add_child(UI.label("  %02d  "%(i+1),17,"ffffff",true))
	card.add_child(number)
	number.position=Vector2(20,20)
	var block:=UI.vbox(7)
	card.add_child(block)
	UI.place(block,21,174,370,97)
	var title:=UI.hbox(12)
	block.add_child(title)
	title.add_child(UI.label(Fields.NAMES[i],26,UI.NAVY,true))
	title.add_child(UI.label(mission.year,16,"607795"))
	title.add_child(UI.spacer())
	title.add_child(stars(int(record.get("stars",0)),23))
	var task:=UI.hbox(11)
	block.add_child(task)
	var badge:=PanelContainer.new()
	badge.add_theme_stylebox_override("panel",UI.pad(UI.box(ACCENTS[i],9),5))
	badge.add_child(UI.label(" "+mission.task+" ",16,"ffffff",true))
	task.add_child(badge)
	var goal:String=["运回 %d 袋粮" if i==1 else "运回 %d 壶水","抢得 %d 分","守住 %d 波"][Fields.MODES[i]]%mission.goal
	var status:String=goal if record.is_empty() else ("最佳  %.1f 秒"%(float(record.ticks)*.1))
	task.add_child(UI.label(status,18,"526a86"))
	task.add_child(UI.spacer())
	var arrow:=TextureRect.new()
	arrow.texture=UI.icon("next",25)
	arrow.modulate=Color(UI.BLUE)
	arrow.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	task.add_child(arrow)
	for c in card.get_children():_pass_through(c)
	return card

extends RefCounted
## Family records and saved works live in the active profile. Neither
## browsing versions nor looking at a different family member changes it.
const UI=preload("res://shared/ui/ui.gd")
const QUESTS=preload("res://app/navigation/navigation.gd").QUESTS
const People=preload("res://features/characters/people.gd")
const Gallery=preload("res://app/studio.gd")
const INK="577192"
var host
var _manage_slot:=0

func _init(controller):
	host=controller

static func avatar(actor:Dictionary)->Control:
	var portrait:=People.Portrait.new()
	portrait.profile=actor.duplicate()
	portrait.profile.merge(People.DEFAULTS)
	portrait.custom_minimum_size=Vector2(58,54)
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return portrait

static func _action(parent:Control,key:String,title:String,callback:Callable,style:="soft",height:=56)->Button:
	var b:=UI.action(key,callback,title,style,24,19)
	b.custom_minimum_size.y=height
	b.add_theme_font_override("font",UI.BOLD)
	parent.add_child(b)
	return b

static func _entry(parent:Control,key:String,title:String,hint:String,callback:Callable,color:String):
	var b:=_action(parent,key,title,callback,"white",76)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation",14)
	b.add_theme_stylebox_override("normal",UI.pad(UI.box("f2f7fd",17),18))
	for state in ["normal","hover","pressed","focus"]:
		b.add_theme_color_override("icon_"+state+"_color",Color(color))
	var tail:=UI.hbox(12)
	tail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(tail)
	tail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tail.offset_right=-16
	tail.add_child(UI.spacer())
	tail.add_child(UI.label(hint,17,INK))
	var arrow:=TextureRect.new()
	arrow.texture=UI.icon("next",20)
	arrow.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	arrow.modulate=Color("7294b8")
	arrow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tail.add_child(arrow)

func _earned()->int:
	var badges:Dictionary=host.vault.profile().get("badges",{})
	return QUESTS.filter(func(q):return badges.get(q[0],false)).size()

func family():
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup("家庭中心",660)
	var line:=UI.hbox(14)
	col.add_child(line)
	var face:=UI.panel("e6f4ff",8,23)
	face.add_child(avatar(profile.work.actor))
	line.add_child(face)
	line.add_child(UI.label(profile.name,24,UI.NAVY,true))
	line.add_child(UI.spacer())
	line.add_child(UI.label("当前档案",17,INK))
	_entry(col,"star","成长手册","已点亮 %d / %d 颗星"%[_earned(),QUESTS.size()],_guide,"ec9709")
	_entry(col,"people","切换档案","每个人都有自己的作品",_profiles,"0b9779")
	var hint:="声音、操作和更新" if host.updates.supported() else "声音、操作和版本"
	_entry(col,"settings","家长设置",hint,_settings,UI.BLUE)

func _settings():
	host.show_settings()
	host.dialog_back=family

func _profiles():
	var col:VBoxContainer=host.popup("切换档案",700)
	host.dialog_back=family
	col.add_child(UI.label("每个人的作品、地图和成长记录分开保存。",18,INK))
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	col.add_child(grid)
	for i in host.vault.store.profiles.size():
		var current:bool=int(host.vault.store.active)==i
		var name_:String=host.vault.store.profiles[i].name
		var b:=_action(grid,"ok" if current else "people",name_,host._profile.bind(i),"primary" if current else "soft",80)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
		b.tooltip_text=name_
	_action(col,"pencil","为当前档案改名",_rename,"flat")

func _rename():
	host.text_prompt("档案名",host.vault.profile().name,func(s):
		host.vault.profile().name=s
		host.save()
		host._header()
		_profiles(),10)
	host.dialog_back=_profiles

func _guide():
	var col:VBoxContainer=host.popup("成长手册",760)
	host.dialog_back=family
	var badges:Dictionary=host.vault.profile().get("badges",{})
	var score:=_earned()
	var head:=UI.hbox(12)
	col.add_child(head)
	head.add_child(UI.label("已点亮 %d / %d 颗星"%[score,QUESTS.size()],19,UI.NAVY,true))
	head.add_child(UI.spacer())
	var next:int=QUESTS.find_custom(func(q):return not badges.get(q[0],false))
	if next>=0:
		head.add_child(UI.label("下一步  ·  "+QUESTS[next][1],18,UI.BLUE,true))
		_action(head,"next","去试试",_quest.bind(QUESTS[next][0]),"primary",50)
	else:
		head.add_child(UI.label("六颗星都点亮了！再试试新的创意吧",18,"0b856c",true))
	for q in QUESTS:
		var done:bool=badges.get(q[0],false)
		var b:=_action(col,q[0],q[1],_quest.bind(q[0]),"white",65)
		b.tooltip_text=q[1]
		b.accessibility_name=q[1]+"，"+q[2]+("，已完成" if done else "")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("h_separation",14)
		b.add_theme_stylebox_override("normal",UI.pad(UI.box("f3f7fc",15),17))
		b.add_theme_color_override("icon_normal_color",Color(q[3]))
		var line:=UI.hbox()
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left=194
		line.offset_right=-18
		line.add_child(UI.label(q[2],17,INK))
		line.add_child(UI.spacer())
		var star:=TextureRect.new()
		star.mouse_filter=Control.MOUSE_FILTER_IGNORE
		star.texture=UI.icon("star",28)
		star.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		star.modulate=Color("ef9c09" if done else "c4d2e2")
		line.add_child(star)

func _quest(tab:String):
	host.go("custom" if tab=="battle" else tab)

func library(trash:=false):
	_manage_slot=0
	if trash:
		_recycle()
		return
	_collection()

func _collection(start:=0):
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup("作品库   /   "+profile.name,1140)
	var row:=UI.hbox(24)
	col.add_child(row)
	var gallery:=Gallery.new()
	row.add_child(gallery)
	gallery.setup(host,start)
	var side:=UI.vbox(12)
	side.custom_minimum_size.x=422
	row.add_child(side)
	var current:=_preview_button(side,"当前作品",host.data.title+"    ·    自动保存",gallery.preview.bind(0))
	var choices:Array[Button]=[current]
	var versions:Array=profile.versions
	side.add_child(UI.label("已保存版本    %d"%versions.size(),20,UI.NAVY,true))
	var scroll:=_scroll(side,344)
	var list:VBoxContainer=scroll.get_child(0)
	if versions.is_empty():
		var intro:=UI.panel("f4f8fc",20,16)
		list.add_child(intro)
		var hint:=UI.label("点「保存新版本」，把当前作品、人物、程序和地图一起收藏。",18,INK)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		intro.add_child(hint)
	for i in versions.size():
		var item:Dictionary=versions[i]
		var line:=UI.hbox(8)
		list.add_child(line)
		var name_:String=item.name+("  ·  "+item.note if item.note else "")
		choices.append(_preview_button(line,name_,_stamp(item),gallery.preview.bind(i+1)))
		var remove:=_action(line,"delete","",_delete.bind(i,gallery),"white")
		remove.custom_minimum_size.x=54
		remove.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		remove.tooltip_text="移入回收站"
		remove.accessibility_name="移入回收站，"+name_
		remove.add_theme_color_override("icon_normal_color",Color("6982a1"))
	var actions:=UI.hbox(12)
	col.add_child(actions)
	var save:=_action(actions,"save","保存新版本",_save,"primary")
	var back:=_action(actions,"back","回到当前作品",gallery.preview.bind(0))
	var hint:=UI.label("打开副本前会自动保存当前进度",17,INK)
	actions.add_child(hint)
	actions.add_child(UI.spacer())
	_action(actions,"plus","新建作品",_templates.bind(gallery))
	_action(actions,"folder","作品管理",func():
		_manage_slot=gallery.index
		manage())
	var highlight:=func(index:int):
		save.visible=index==0
		back.visible=index!=0
		hint.visible=index!=0
		for i in choices.size():
			var active:=i==index
			choices[i].add_theme_stylebox_override("normal",UI.box("eaf3ff" if active else "f4f8fc",15,UI.BLUE if active else "",2))
		if index>0:scroll.ensure_control_visible.call_deferred(choices[index])
		else:scroll.scroll_vertical=0
	gallery.previewed.connect(highlight)
	highlight.call(gallery.index)

static func _scroll(parent:Control,height:int)->ScrollContainer:
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=height
	parent.add_child(scroll)
	var list:=UI.vbox(8)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return scroll

static func _stamp(item:Dictionary)->String:
	return "%s    ·    %d 颗零件"%[item.stamp,item.work.parts.size()]

static func _preview_button(parent:Control,title:String,caption:String,callback:Callable)->Button:
	var b:=UI.btn("",callback,"white")
	parent.add_child(b)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=78
	b.tooltip_text=title
	b.accessibility_name="预览"+title+"，"+caption
	var stack:=UI.vbox(0)
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left=16
	stack.offset_right=-12
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	for label in [UI.label(title,19,UI.NAVY,true),UI.label(caption,16,INK)]:
		label.clip_text=true
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		stack.add_child(label)
	return b

func _save():
	host.checkpoint(library)
	host.dialog_back=library

func _templates(gallery:Gallery):
	var index:=gallery.index
	host.templates()
	host.dialog_back=_collection.bind(index)

func manage():
	var col:VBoxContainer=host.popup("作品管理",690)
	host.dialog_back=_collection.bind(_manage_slot)
	if not OS.has_feature("web"):
		_entry(col,"copy","导入作品","从家庭备份复制一个作品",host.import_work,"0b9779")
	_entry(col,"save","导出备份","保存全部家庭档案",host.backup,UI.BLUE)
	_entry(col,"delete","回收站","最近删除的版本    %d"%host.vault.profile().trash.size(),_recycle,"da611e")

func _delete(i:int,gallery:Gallery):
	var slot:=gallery.index
	# Removing a newer version shifts all older previews by one.
	if slot==i+1:slot=0
	elif slot>i+1:slot-=1
	host.vault.trash(i,false)
	host.save()
	_collection(slot)
	host.toast("已移入回收站，可在作品管理中恢复")

func _recycle():
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup("回收站   /   "+profile.name,766)
	host.dialog_back=manage
	col.add_child(UI.label("保留最近 20 个已删除的版本",18,INK))
	var scroll:=_scroll(col,345)
	var list:VBoxContainer=scroll.get_child(0)
	if profile.trash.is_empty():
		list.add_child(UI.label("这里还没有作品",19,INK))
	for i in profile.trash.size():
		var item:Dictionary=profile.trash[i]
		var panel:=UI.panel("f4f8fc",14,16)
		list.add_child(panel)
		var line:=UI.hbox(14)
		panel.add_child(line)
		var text:=UI.vbox(1)
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(text)
		var title:=UI.label(item.name+"  "+item.note,19,UI.NAVY,true)
		title.clip_text=true
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_child(title)
		text.add_child(UI.label(_stamp(item),16,INK))
		_action(line,"undo","恢复",_recover.bind(i))
	_action(col,"back","返回作品库",library)

func _recover(i:int):
	host.vault.trash(i,true)
	host.save()
	_collection(1)
	host.toast("版本已恢复，当前作品保持不变")

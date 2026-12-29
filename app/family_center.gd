extends RefCounted
## Family records and saved works live in the active profile. Neither
## browsing versions nor looking at a different family member changes it.
const UI=preload("res://shared/ui/ui.gd")
const Nav=preload("res://app/navigation/navigation.gd")
const QUESTS=Nav.QUESTS
const People=preload("res://features/characters/people.gd")
const Gallery=preload("res://app/studio.gd")
const Storage=preload("res://core/storage/storage.gd")
const INK="577192"
var host
var _manage_slot:=0

func _t(key:String)->String:
	return host.words.text(key)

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
	return Nav.stars(host.vault.profile()).score

func family():
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup(_t("family"),660)
	var line:=UI.hbox(14)
	col.add_child(line)
	var face:=UI.panel("e6f4ff",8,23)
	face.add_child(avatar(profile.work.actor))
	line.add_child(face)
	line.add_child(UI.label(profile.name,24,UI.NAVY,true))
	line.add_child(UI.spacer())
	line.add_child(UI.label(_t("profile.current"),17,INK))
	_entry(col,"star",_t("guide"),_t("guide.stars")%[_earned(),Nav.ALL_QUESTS.size()],guide,"ec9709")
	_entry(col,"people",_t("profile.switch"),_t("profile.hint"),_profiles,"0b9779")
	var hint:=_t("settings.hint") if host.updates.supported() else _t("settings.offline")
	_entry(col,"settings",_t("settings"),hint,_settings,UI.BLUE)

func _settings():
	host.show_settings()
	host.dialog_back=family

func _profiles():
	var col:VBoxContainer=host.popup(_t("profile.switch"),700)
	host.dialog_back=family
	col.add_child(UI.label(_t("profile.storage"),18,INK))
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
	_action(col,"pencil",_t("profile.rename"),_rename,"flat")

func _rename():
	host.text_prompt(_t("profile.name"),host.vault.profile().name,func(s):
		host.vault.profile().name=s
		host.save()
		host._header()
		_profiles(),10)
	host.dialog_back=_profiles

func guide(from_family:=true,group:=-1):
	var col:VBoxContainer=host.popup(_t("guide"),760)
	if from_family:host.dialog_back=family
	var profile:Dictionary=host.vault.profile()
	var groups:=[QUESTS,Nav.CHALLENGES]
	if group<0:group=1 if Nav.stars(profile,QUESTS).next.is_empty() else 0
	var tabs:=UI.hbox(12)
	col.add_child(tabs)
	for i in groups.size():
		var title:=_t("guide.beginner" if i==0 else "guide.advanced")
		var stats:=Nav.stars(profile,groups[i])
		var label:=title+"    %d / %d"%[stats.score,groups[i].size()]
		var button:=_action(tabs,"star",label,guide.bind(from_family,i),"primary" if group==i else "soft",53)
		button.tooltip_text=title
		button.accessibility_name=label
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var progress:=Nav.stars(profile,groups[group])
	var head:=UI.hbox(12)
	col.add_child(head)
	head.add_child(UI.label(_t("guide.stars")%[_earned(),Nav.ALL_QUESTS.size()],19,UI.NAVY,true))
	head.add_child(UI.spacer())
	if not progress.next.is_empty():
		head.add_child(UI.label(_t("guide.next")%_t("quest."+progress.next),18,UI.BLUE,true))
		_action(head,"next",_t("guide.try"),host.go.bind(progress.route),"primary",50)
	else:
		head.add_child(UI.label(_t("guide.complete"),18,"0b856c",true))
	for q in groups[group]:
		var done:bool=progress.earned.has(q.key)
		var title:=_t("quest."+q.key)
		var goal:=_t("goal."+q.key)
		var b:=_action(col,q.icon,title,host.go.bind(q.route),"white",62)
		b.tooltip_text=title
		b.accessibility_name=_t("accessibility.pair")%[title,goal]+(_t("guide.done") if done else "")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("h_separation",14)
		b.add_theme_stylebox_override("normal",UI.pad(UI.box("f3f7fc",15),17))
		b.add_theme_color_override("icon_normal_color",Color(q.color))
		var line:=UI.hbox()
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left=194
		line.offset_right=-18
		line.add_child(UI.label(goal,17,INK))
		line.add_child(UI.spacer())
		var star:=TextureRect.new()
		star.mouse_filter=Control.MOUSE_FILTER_IGNORE
		star.texture=UI.icon("star",28,done)
		star.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		star.modulate=Color("ef9c09" if done else "c4d2e2")
		line.add_child(star)

func library(trash:=false):
	_manage_slot=0
	if trash:
		_recycle()
		return
	_collection()

func _collection(start:=0):
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup(_t("library.path")%profile.name,1140)
	var row:=UI.hbox(24)
	col.add_child(row)
	var gallery:=Gallery.new()
	row.add_child(gallery)
	gallery.setup(host,start)
	var side:=UI.vbox(12)
	side.custom_minimum_size.x=422
	row.add_child(side)
	var current:=_preview_button(side,_t("library.current"),_t("library.auto")%host.data.title,gallery.preview.bind(0))
	var choices:Array[Button]=[current]
	var versions:Array=profile.versions
	side.add_child(UI.label(_t("library.count")%versions.size(),20,UI.NAVY,true))
	var scroll:=_scroll(side,344)
	var list:VBoxContainer=scroll.get_child(0)
	if versions.is_empty():
		var intro:=UI.panel("f4f8fc",20,16)
		list.add_child(intro)
		var hint:=UI.label(_t("library.empty"),18,INK)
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
		remove.tooltip_text=_t("library.discard")
		remove.accessibility_name=_t("library.discard_item")%name_
		remove.add_theme_color_override("icon_normal_color",Color("6982a1"))
	var actions:=UI.hbox(12)
	col.add_child(actions)
	var save:=_action(actions,"save",_t("library.save"),_save,"primary")
	var back:=_action(actions,"back",_t("library.return"),gallery.preview.bind(0))
	var hint:=UI.label(_t("library.hint"),17,INK)
	actions.add_child(hint)
	actions.add_child(UI.spacer())
	_action(actions,"plus",_t("library.new"),_templates.bind(gallery))
	_action(actions,"folder",_t("library.manage"),func():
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

func _stamp(item:Dictionary)->String:
	return _t("library.stamp")%[item.stamp,item.work.parts.size()]

func _preview_button(parent:Control,title:String,caption:String,callback:Callable)->Button:
	var b:=UI.btn("",callback,"white")
	parent.add_child(b)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=78
	b.tooltip_text=title
	b.accessibility_name=_t("library.preview")%[title,caption]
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
	var col:VBoxContainer=host.popup(_t("library.manage"),690)
	host.dialog_back=_collection.bind(_manage_slot)
	if not OS.has_feature("web"):
		_entry(col,"copy",_t("library.import"),_t("library.source"),host.import_work,"0b9779")
	_entry(col,"save",_t("library.backup"),_t("library.export"),host.backup,UI.BLUE)
	_entry(col,"delete",_t("library.trash"),_t("trash.count")%host.vault.profile().trash.size(),_recycle,"da611e")

func import_choices(family:Dictionary):
	var col:VBoxContainer=host.popup(_t("backup.copy"),790)
	host.dialog_back=manage
	if host.vault.can_import_family():
		_action(col,"people",_t("backup.all"),_confirm_family.bind(family),"soft")
	col.add_child(UI.label(_t("backup.hint"),18,INK))
	var list:VBoxContainer=_scroll(col,380).get_child(0)
	for entry in Storage.projects_in(family,_t("library.current")):
		var choose:=UI.btn(entry.label,host._copy_work.bind(entry.work),"soft",18)
		choose.clip_text=true
		choose.custom_minimum_size.y=55
		list.add_child(choose)

func _confirm_family(family:Dictionary):
	var col:VBoxContainer=host.popup(_t("backup.review"),760)
	host.dialog_back=import_choices.bind(family)
	var hint:=UI.label(_t("backup.details"),18,INK)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	var panel:=UI.panel("f1f7ff",16,18)
	col.add_child(panel)
	var list:=UI.vbox(12)
	panel.add_child(list)
	for i in family.profiles.size():
		var profile:Dictionary=family.profiles[i]
		var row:=UI.hbox(12)
		list.add_child(row)
		var name_:=UI.label("%d   %s   ·   %s"%[i+1,profile.name,profile.work.title],19,UI.NAVY,true)
		name_.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name_.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name_.max_lines_visible=1
		row.add_child(name_)
		row.add_child(UI.label(_t("backup.versions")%profile.versions.size(),17,INK))
	var actions:=UI.hbox(12)
	col.add_child(actions)
	_action(actions,"back",_t("cancel"),host._back)
	actions.add_child(UI.spacer())
	_action(actions,"ok",_t("backup.confirm"),host._import_family.bind(family),"primary")

func _delete(i:int,gallery:Gallery):
	var slot:=gallery.index
	# Removing a newer version shifts all older previews by one.
	if slot==i+1:slot=0
	elif slot>i+1:slot-=1
	host.vault.trash(i,false)
	host.save()
	_collection(slot)
	host.toast(_t("trash.moved"))

func _recycle():
	var profile:Dictionary=host.vault.profile()
	var col:VBoxContainer=host.popup(_t("trash.path")%profile.name,766)
	host.dialog_back=manage
	col.add_child(UI.label(_t("trash.hint"),18,INK))
	var scroll:=_scroll(col,345)
	var list:VBoxContainer=scroll.get_child(0)
	if profile.trash.is_empty():
		list.add_child(UI.label(_t("trash.empty"),19,INK))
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
		_action(line,"undo",_t("trash.restore"),_recover.bind(i))
	_action(col,"back",_t("library.back"),library)

func _recover(i:int):
	host.vault.trash(i,true)
	host.save()
	_collection(1)
	host.toast(_t("trash.restored"))

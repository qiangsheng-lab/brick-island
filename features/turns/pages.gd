extends RefCounted
## No nested viewports. The app owns dialog focus, Back and tablet dismissal.
const W=preload("res://features/turns/widgets.gd")
const Crest=preload("res://features/turns/crest.gd")
const UI=W.UI
const Art=preload("res://shared/ui/campaign_art.gd")
const Lessons=preload("res://core/strategy/stratagems.gd")
const Records=preload("res://core/turns/records.gd")
const Squad=Records.Squad
const Field=Records.Field
const M=Field.Modes
const Report=preload("res://features/turns/analysis.gd")
var p

func _page(title:String,w:=700)->VBoxContainer:
	var col:VBoxContainer=p.host.popup(title,w)
	col.add_theme_constant_override("separation",12)
	return col

func choose(tactical:=false):
	var col:=_page("选择战场" if p.tab!="battle" else "选择任务",920 if p.tab=="campaign" else 650)
	var names:=Field.names(p.tab)
	var key:String=Records.KEYS[p.tab]
	if p.tab=="campaign":
		W.wrap(col,"任选一场出发，也可以获胜后继续下一关。每场首次获胜都会得到一个配件。",18)
		var cards:=GridContainer.new()
		cards.columns=3
		cards.add_theme_constant_override("h_separation",13)
		cards.add_theme_constant_override("v_separation",13)
		col.add_child(cards)
		for i in 6:
			var b:=W.button(cards,"",p.change.bind(key,i),"primary" if i==p.options[key] else "soft",215,18,"",280)
			W.caption(b,names[i])
			var image:=TextureRect.new()
			image.texture=Art.texture(i)
			image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			image.mouse_filter=Control.MOUSE_FILTER_IGNORE
			b.add_child(image)
			UI.place(image,9,9,262,113)
			var tone:="ffffff" if i==p.options[key] else W.NAVY
			var caption:=W.text(b,names[i],22,tone,true)
			UI.place(caption,16,126,150,33)
			var stars:=Records.map_best(p.book,p.tab,i) if tactical else Records.best(p.book,p.tab,i)
			var status:=W.text(b,"★".repeat(stars)+"☆".repeat(3-stars),22,"ffdf83" if i==p.options[key] else "cc7615",true)
			UI.place(status,184,125,90,34)
			var detail:=W.text(b,Lessons.BOOK[i].name+"  ·  "+Field.Campaign.MISSIONS[i].task,18,tone)
			UI.place(detail,16,162,248,35)
		return
	for j in names.size():
		var title:String=names[j]
		if p.tab=="armor":
			var n:=Records.map_best(p.book,p.tab,j) if tactical else Records.best(p.book,p.tab,j)
			title+="        "+"★".repeat(n)+"☆".repeat(3-n)
		var b:=W.button(col,title,p.change.bind(key,j),"primary" if p.options[key]==j else "soft",65,21)
		W.caption(b,names[j])

func captains():
	var col:=_page("选一位军师",665)
	W.wrap(col,"军师带来一个专属计策，花 3 点。全队共用 5 点上限。每回合结束恢复 1 点，有人主动休整再多回 1 点。")
	for i in 3:
		var row:=W.row(col,15)
		row.add_child(Crest.new(i,0))
		var special:Array=Squad.SPECIALS[i]
		var title:String=Squad.CAPTAINS[i]+"   ·   "+special[0]
		var b:=W.button_text(row,title,Squad.effect(special),p.change.bind("captain",i),p.options.captain==i,86)
		W.caption(b,Squad.CAPTAINS[i])

func formations():
	var before:bool=p.phase==p.Phase.READY
	var col:=_page("开局阵法" if before else "换阵",786)
	W.wrap(col,"一个圆点代表一辆车。数字是换阵后的力量，左边是蓝队，右边是红队。看看哪种分法能拿下你最需要的路。",18)
	for i in Squad.PATTERNS.size():
		var pattern:Dictionary=Squad.PATTERNS[i]
		var target:Callable=p.change.bind("pattern",i) if before else p.command.bind("form",i)
		var trial:Dictionary=p.orders.forecast(i)
		var chosen:bool=p.orders.draft.lanes==pattern.lanes
		_formation_card(col,pattern,trial,target,chosen)
	W.wrap(col,"五辆车都出力才能成阵。掩护也算出力，休整和回营维修会暂停加成。换阵会保留每辆车的指令。",17)

func _formation_card(parent:Control,pattern:Dictionary,t:Dictionary,action:Callable,chosen:bool):
	var b:=W.button(parent,"",action,"primary" if chosen else "soft",87)
	W.caption(b,pattern.name)
	var row:=W.row(b,10)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,14)
	var title:=W.column(row,3)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.custom_minimum_size.x=209
	var roads:=[]
	for j in 3:
		if pattern.bonus[j]>0:roads.append(Field.LANE[j]+" +"+str(pattern.bonus[j]))
	var perk:="    ".join(roads) if t.sides[0].form>=0 else "本轮没有阵法加成"
	if p.orders.draft.art and not t.plans[0].art:perk="需取消本轮计策"
	W.text(title,pattern.name,22,"ffffff" if chosen else W.BLUE,true)
	W.text(title,perk,16,"e6f3ff" if chosen else W.FAINT)
	var notes:=[perk]
	for j in 3:
		var lane:=W.column(row,2)
		lane.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var color:=W.SEA if t.winners[j]==0 else (W.CORAL if t.winners[j]==1 else W.NAVY)
		var totals:="%d 比 %d"%[t.sides[0].lines[j].total,t.sides[1].lines[j].total]
		W.centered(lane,Field.LANE[j]+"  "+"●".repeat(pattern.count[j]),16,"e4f2ff" if chosen else W.FAINT)
		W.centered(lane,totals,21,"ffffff" if chosen else color)
		notes.append("%s %d 辆，%s"%[Field.LANE[j],pattern.count[j],totals])
	b.accessibility_description="，".join(notes)

func gear():
	var col:=_page("携带一个配件",730)
	W.wrap(col,"经典战役首次获胜可解锁。所有车辆共用一个配件槽，不用消耗星星。")
	for i in Squad.KITS.size():
		var ok:=Records.unlocked(p.book,i)
		var text:String=Squad.KITS[i][0]+"     ·     "+Squad.KITS[i][1]
		if not ok:text+="   （"+Field.Campaign.Fields.NAMES[i-1].left(-2)+"解锁）"
		var b:=W.button(col,text,p.change.bind("kit",i),"primary" if i==p.options.kit else "soft",54,17)
		W.caption(b,Squad.KITS[i][0])
		b.disabled=not ok
		if not ok:b.add_theme_color_override("font_disabled_color",Color(W.FAINT))

func tactics(lane:int):
	var plan:Dictionary=p.orders.draft
	var f:Dictionary=p.sim.field
	var land:int=f.land[lane]
	var col:=_page("用计    ·    现有 %d 点"%p.sim.stock[0],690)
	var row:=W.row(col)
	for j in 3:
		W.button(row,Field.LANE[j]+"  "+Field.TERRAIN[f.land[j]],tactics.bind(j),"dark" if j==lane else "soft",53,18)
	W.wrap(col,"先选要帮助的路，再选计策。每轮只能用一次，确认回合前可以更换。",17)
	for art in [1,2,3]:
		var spec:=Squad.trick(art,p.sim.captain,land)
		var kind:String=["","通用",Field.TERRAIN[land],Squad.CAPTAINS[p.sim.captain]][art]
		var title:="%s   ·   %s    %d 点"%[kind,spec[0],Squad.COST[art]]
		var problem:String=p.orders.art_error(art,lane)
		var hint:=Squad.effect(spec)
		if not problem.is_empty():hint+="   /   "+problem
		var b:=W.button_text(col,title,hint,p.command.bind("skill",art,lane),plan.art==art and plan.target==lane,82)
		W.caption(b,spec[0])
		b.disabled=not problem.is_empty()
		if b.disabled:b.add_theme_color_override("font_disabled_color",Color(W.FAINT))
	W.button(col,"取消计策",p.command.bind("skill",0,lane),"dark").disabled=plan.art==0

func mission():
	var f:Dictionary=p.sim.field
	var col:=_page(f.name+"   ·   "+("兵法任务" if p.tab=="campaign" else "本局任务"),750)
	W.wrap(col,Field.goal(f),21,W.BLUE,true)
	W.wrap(col,Field.detail(f))
	if p.tab=="campaign":
		var lesson:Dictionary=Lessons.BOOK[f.index]
		var box:=W.column(W.block(col,"fff6de",16),7)
		W.wrap(box,"《孙子兵法 · %s篇》    %s"%[lesson.chapter,lesson.quote],21,W.GOLD,true)
		W.wrap(box,lesson.plain,18,"664c2b")
		W.wrap(box,"借《三十六计》的「%s」想一想"%lesson.name,19,W.GOLD,true)
		W.wrap(box,lesson.story,17,"664c2b")
		W.wrap(col,Field.QUESTIONS[f.index],19,W.NAVY,true)
	if f.mode!=M.Id.FREE:
		W.wrap(col,"加星任务    "+Field.lesson(f),21,W.SEA,true)
		W.wrap(col,"获胜得一星。完成加星任务、全程没有车停驶，各再得一星。")
		if f.tab=="battle":W.wrap(col,"自定义地图只记录本局成绩。",16)
	W.button(col,"回到沙盘",p.host.close_dialog,"primary",53)

func help():
	var col:=_page("怎样指挥五辆积木车",742)
	for pair in [
		["1   先看任务","每一轮红队先亮出安排。三块路牌显示双方的力量和预判，左蓝右红。点路牌或车可以查看详情。"],
		["2   选车再选路","开始后点蓝车，再点一路把车调过去。每路最多三辆。也可以点「换阵」一次排好五辆。"],
		["3   保护伙伴","争夺会发射泡泡。掩护少 1 点力量，改为抵挡损伤。休整恢复 5 点耐久，本轮不出力。耐久剩一半或更少时，力量少 1 点。归零后停一轮修满。"],
		["4   借地形用计","点「用计」，选一路帮忙。全队共用计策点，每轮回 1 点，有人主动休整再回 1 点。确认前不扣点。"],
		["5   看完再改","确认后双方同时行动。点返回可暂存。打完一局后，在回放里点「换个打法」，试试另一种安排，看看结果差在哪。"]]:
		W.wrap(col,pair[0],20,W.BLUE,true)
		W.wrap(col,pair[1],18)
	W.button(col,"明白了",p.host.close_dialog,"primary")

func history():Report.history(p)
func compare():Report.compare(p)
func explain(lane:int):Report.explain(p,lane,p.view)
func terrain():Report.terrain(p)
func unit(side:int,id:int):Report.unit(p,side,id)

extends RefCounted
## The numbers below come directly from the resolved round, including the
## opposing team's costs, the active formation, and actual capped damage.
const W=preload("res://features/turns/widgets.gd")
const Squad=preload("res://core/turns/squad.gd")
const Field=Squad.Field
const UI=W.UI
const PALETTE=["3babc8","87ca7e","e9bf7e","e4d0ad","f1f9ff","ab805a","c19764","8ece67","1b8357","857b76","76665e","fb9455","f8dd75","d8c3a2","f5b954","98714d","81dce8","bac0cb","c1f3ff"]

static func _map_image(b:Dictionary)->Texture2D:
	var n:=int(b.n)
	var image:=Image.create(n,n,false,Image.FORMAT_RGB8)
	for j in b.tiles.size():
		var ground:=int(b.tiles[j])%20
		var color:=Color(PALETTE[ground] if ground<PALETTE.size() else "978571")
		image.set_pixel(j%n,j/n,color.darkened(clampf(int(b.tiles[j])/20*.055,0,.35)))
	return ImageTexture.create_from_image(image)

static func terrain(p):
	var f:Dictionary=p.sim.field
	var col:VBoxContainer=p.host.popup("三路从哪里来",895)
	var b:=Field.source(f.tab,f.index,f.n,p.host.data.world)
	W.wrap(col,"%s    ·    %d × %d    ·    %s"%( [f.map.left(20),f.n,f.n,Field.World.WEATHER[f.weather]] ),21,W.NAVY,true)
	var line:=W.row(col,22)
	var image:=TextureRect.new()
	image.texture=_map_image(b)
	image.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	image.custom_minimum_size=Vector2(326,326)
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(image)
	var details:=W.column(line,10)
	for j in 3:
		var cell:int=f.cells[j]
		var center:=Vector2((cell%f.n+.5)/f.n,(int(cell/f.n)+.5)/f.n)*326
		var pin:=W.block(image,"1a355a",0,15)
		W.centered(pin,Field.LANE[j].left(1),16,"ffffff")
		UI.place(pin,clampf(center.x-15,0,296),clampf(center.y-15,0,296),30,30)
		var area:=W.column(W.block(details),4)
		var land:int=f.land[j]
		var trick:Array=Squad.TRICKS[land]
		W.text(area,"%s   ·   %s     %s力量 +2"%[Field.LANE[j],Field.TERRAIN[land],Squad.NAMES[Squad.FAVORITE[land]]],19,W.BLUE,true)
		W.wrap(area,"%s    %s"%[trick[0],Squad.effect(trick)],17)
	var changes:=[]
	for i in range(1,Field.turns(f)+1):
		var weather:=Field.weather(f,i)
		if i==1 or weather!=Field.weather(f,i-1):
			changes.append("第 %d 轮起%s，%s。"%[i,Field.World.WEATHER[weather],Squad.climate_rule(weather)])
	W.wrap(col,"  ".join(changes),18,W.SEA,true)
	W.wrap(col,"沙盘把地图归纳成三路。先找营地能够到达的位置，再看当地和周围是什么地形。路牌上的车队力量已经算进这些影响。",17)
	W.button(col,"回到沙盘",p.host.close_dialog,"primary")

static func _math(power:Dictionary)->String:
	if power.value==0:return "本轮没有出力"
	var terms:=["基础 %d"%power.base]
	for key in ["terrain","weather","kit","worn","guard"]:
		if power[key]==0:continue
		var name:String={"terrain":"地形","weather":"天气","kit":"配件","worn":"受损","guard":"掩护"}[key]
		terms.append(name+" %+d"%power[key])
	return "   ".join(terms)+"   = %d"%power.value+("（最低 1）" if power.value==1 else "")

static func unit(p,side:int,id:int):
	var t:Dictionary=p.view
	var f:Dictionary=p.sim.field
	var order:Dictionary=t.plans[side]
	var lane:int=order.lanes[id]
	var col:VBoxContainer=p.host.popup(("蓝队" if side==0 else "红队")+" · "+Squad.NAMES[id],690)
	var pre:int=t.before[side][id]
	var act:String=Squad.ACTIONS[order.orders[id]] if pre else "回营维修"
	var here:=Field.LANE[lane] as String
	W.text(col,"%s   ·   %s   ·   %s"%[here,Field.TERRAIN[f.land[lane]],act],22,W.BLUE,true)
	W.wrap(col,Squad.TALENTS[id])
	W.wrap(col,"力量    "+_math(t.sides[side].units[id]),19,W.NAVY,true)
	W.wrap(col,"耐久    %d  →  %d     满耐久 %d"%[pre,t.hp[side][id],Squad.HEALTH[id]],19,W.NAVY,true)
	W.wrap(col,"只要在争夺，就能给对面前车 %d 点冲击。掩护和休整时不发射。"%Squad.HIT[id])
	W.button(col,"查看"+here+"的结算",explain.bind(p,lane,t),"primary")

static func explain(p,lane:int,t:Dictionary,return_log:=false):
	var f:Dictionary=p.sim.field
	var col:VBoxContainer=p.host.popup("第 %d 回合    ·    %s%s"%[t.no,Field.LANE[lane],Field.TERRAIN[f.land[lane]]],850)
	col.add_theme_constant_override("separation",12)
	if return_log:p.host.dialog_back=history.bind(p)
	var rows:=W.row(col)
	for j in 3:
		W.button(rows,Field.LANE[j],explain.bind(p,j,t,return_log),"primary" if j==lane else "soft",46,18)
	for side in 2:
		var info:Dictionary=t.sides[side]
		var line:Dictionary=info.lines[lane]
		var enemy:Dictionary=t.sides[1-side].lines[lane]
		var title:="蓝队" if side==0 else "红队"
		var details:=W.column(W.block(col,"e9f2ff" if side==0 else "fff1e8",14),5)
		var shape:String=Squad.PATTERNS[info.form].name if info.form>=0 else "自由阵"
		var skill:String=info.skill if line.skill>0 else "计策"
		W.wrap(details,"%s     车队 %d   +   %s %d   +   %s %d   =   %d"%[title,line.strength,shape,line.formation,skill,line.skill,line.total],20,W.BLUE if side==0 else W.CORAL,true)
		var count:=0
		for id in 5:
			if t.plans[side].lanes[id]!=lane:continue
			count+=1
			var order:String=Squad.ACTIONS[t.plans[side].orders[id]] if t.before[side][id] else "维修"
			W.wrap(details,"%s · %s      %s"%[Squad.SHORT[id],order,_math(info.units[id])],16,W.NAVY)
		if not count:W.text(details,"这一路没有安排车辆。",17,W.FAINT)
		if line.target>=0:
			var note:="对面冲击 %d，挡下 %d，%s损失 %d。"%[enemy.damage,line.blocked,Squad.SHORT[line.target],line.hit]
			if line.heal:note+="修理车补回 %d。"%line.heal
			if line.repair:note+="计策为出力的车各修至多 %d。"%line.repair
			W.wrap(details,note,16)
	var blue:Dictionary=t.sides[0].lines[lane]
	var red:Dictionary=t.sides[1].lines[lane]
	var outcome:String=t.labels[lane]+"。"
	if blue.skill>0:
		var without:int=blue.total-blue.skill
		var comparison:="持平" if without==red.total else ("领先" if without>red.total else "落后")
		outcome+="如果蓝队不用计，双方力量是 %d 比 %d，蓝队会%s。"%[without,red.total,comparison]
	else:outcome+="双方同时行动，受损不会抹掉本轮的贡献。"
	W.wrap(col,outcome,18,W.SEA,true)
	W.button(col,"返回记录" if return_log else "回到沙盘",history.bind(p) if return_log else p.host.close_dialog,"primary")

static func history(p):
	var col:VBoxContainer=p.host.popup("逐回合战报",762)
	W.wrap(col,"点一个回合查三路力量。换个阵法，能保留同样的成绩吗？")
	for i in p.view.no:
		var t:Dictionary=p.sim.history[i]
		var title:="第 %d 回合    ·    %s    ·    %s"%[t.no,Field.World.WEATHER[t.weather],p.sim.score_text(t.score)]
		var notes:String="北 "+t.labels[0]+"     中 "+t.labels[1]+"     南 "+t.labels[2]
		W.button_text(col,title,notes,explain.bind(p,1,t,true),i==p.view.no-1,74)

static func _comparison(col:Control,game,turn:Dictionary,original:bool):
	var card:=W.block(col,"eef4fb" if original else "e4f6ed",18)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var box:=W.column(card,10)
	var tint:=W.BLUE if original else W.SEA
	W.centered(box,"原来的安排" if original else "这次的安排",22,tint)
	W.centered(box,game.score_text(turn.score),19,W.NAVY)
	for i in 3:
		var b:int=turn.sides[0].lines[i].total
		var r:int=turn.sides[1].lines[i].total
		W.text(box,"%s    %d 比 %d     %s"%[Field.LANE[i],b,r,turn.labels[i]],18,W.NAVY,true)
	var loss:=0
	var life:=0
	for line in turn.sides[0].lines:loss+=line.hit
	for health in turn.hp[0]:life+=int(health)
	W.text(box,"蓝队受损 %d    剩余总耐久 %d"%[loss,life],17,W.FAINT)
	W.text(box,"用掉 %d 点计策    结算后有 %d 点"%[turn.sides[0].spent,turn.stock[0]],17,W.FAINT)

static func compare(p):
	if not p.replay or p.phase!=p.Phase.PLAN:return
	var trial:Dictionary=p.view
	var original:Dictionary=p.last.game.history[trial.no-1]
	var col:VBoxContainer=p.host.popup("第 %d 回合    ·    换个打法"%trial.no,836)
	W.wrap(col,"从同一起点出发，红队的安排不变。下面是这一轮结束时的结果。")
	var cards:=W.row(col,16)
	_comparison(cards,p.sim,original,true)
	_comparison(cards,p.sim,trial,false)
	var question:="你愿意用更多计策点，换更高的得分或更多耐久吗？"
	if trial==original:question="试着调走一辆车，或把争夺改为掩护，结果会怎样？"
	elif trial.score==original.score and trial.cargo!=original.cargo:question="送达数一样。两种安排分别要去哪条路接应下一批货？"
	elif trial.score==original.score:question="得分一样。哪种安排留下的耐久和计策点更多？"
	W.wrap(col,question,19,W.SEA,true)
	W.wrap(col,"这次试排只比较一轮，不改存档、战报和奖励。",17)
	var row:=W.row(col,14)
	W.button(row,"返回回放",p.return_to_record,"soft",54)
	W.button(row,"继续试排",p.host.close_dialog,"primary",54)

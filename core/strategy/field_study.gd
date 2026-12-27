extends RefCounted
## A spectator. Only sample completed simulation ticks, never drive the clock,
## issue orders or consume randomness. All times below are tenths of seconds.
const M=preload("res://core/simulation/game_modes.gd")
const Lessons=preload("res://core/strategy/field_lessons.gd")
const Experiment=preload("res://core/strategy/field_experiment.gd")
const Challenge=preload("res://core/strategy/campaign_challenge.gd")
const Duties=preload("res://core/strategy/duties.gd")
const WINDOW:=300
const MINUTE:=600
var rts:=false
var armor:=false
var card:Dictionary
var task:=""
var goal:=1
var unit:=""
var value:=0
var first:=-1
var reached:=-1
var duration:=0
var progress:=0
var answer:=-1
var minute:={}
var previous:={}
var history:=[]
var experiment:=Experiment.new()
var challenge:Challenge
var _step:=-1
var _streak:=0
var _seen:=0
var _vehicles:=0
var _factory:=false
var _recent:=[]
var _loaded_ticks:=0
var _wait_ticks:=0
var _first_leak:=-1
var _lost_at:=-1
var _frequent:=[0,0,0]

func begin(s,last:Dictionary={}):
	challenge=Challenge.new(s)
	rts=s.snap.has("strategy_version")
	armor=s.board.get("armor",false)
	card=Lessons.lesson(s.board,rts)
	first=-1
	reached=-1
	progress=0
	value=0
	duration=0
	_streak=0
	_step=-1
	_seen=s.units.size()
	_vehicles=0
	_factory=false
	_loaded_ticks=0
	_wait_ticks=0
	_first_leak=-1
	_lost_at=-1
	_frequent=[0,0,0]
	answer=-1
	minute={}
	previous={}
	history=[]
	_recent=[]
	if rts and not s.playback:previous=_reference(s,last)
	experiment.prepare(s)
	if armor:_task("同时守住任意两座信标，连续",20 if rts else 5,"秒")
	elif s.mode==M.Id.DEFENSE:_task("用泡泡拦下",6,"只云团")
	elif not rts:
		match s.mode:
			M.Id.CAPTURE:_task("让蓝队在旗边积累",mini(s.goal,10),"分")
			M.Id.TRANSPORT:_task("把建材送回营地，铺好",1,"段桥")
			M.Id.FREE:_task("观察队友的位置变化，持续",30,"秒")
			_:_task("送回第一批物资，得到",1,"分")
	else:
		match s.mode:
			M.Id.CAPTURE:_task("让中央旗连续保持蓝色",25,"秒")
			M.Id.CRYSTAL:_task("护送载货的伙伴，距离不超过 4 格，累计",5,"秒")
			M.Id.TRANSPORT:_task("让补给站同时变蓝，目标",2,"座")
			M.Id.FREE:_task("建好车辆工厂，再造一辆车，完成",2,"步")
	observe(s)

func _task(action:String,amount:int,suffix:String):
	task=action+" %d "%amount+suffix
	goal=amount
	unit=suffix

static func _same(saved,current)->bool:
	# JSON restores cell indices as floats. Array equality is type sensitive.
	if current is Array:
		if not saved is Array or saved.size()!=current.size():return false
		for i in current.size():
			if not _same(saved[i],current[i]):return false
		return true
	return saved==current

static func _reference(s,last:Dictionary)->Dictionary:
	# The previous round must belong to this profile, terrain and rule set.
	# Unknown/old/malformed optional classroom data never invalidates a replay.
	var old=last.get("study_minute")
	if not old is Dictionary or last.get("level")!=s.level or not last.get("map") is Dictionary:return {}
	for k in ["n","mode","weather","battlefield","armor_index","tiles","marks","posts","flags","mines","gates","spawns"]:
		if not _same(last.map.get(k),s.board.get(k)):return {}
	if not (last.get("end_tick") is float or last.get("end_tick") is int):return {}
	if last.end_tick<MINUTE or old.get("tick")!=MINUTE:return {}
	for k in ["blue","red","task"]:
		var v=old.get(k)
		if not (v is int or v is float) or not is_finite(v) or v<0 or v>10000 or int(v)!=v:return {}
	return old.duplicate()

func _escorted(s)->bool:
	for u in s.units:
		if Duties.escorted_cargo(s,u)>=0:return true
	return false

func _measure(s,elapsed:int)->int:
	if armor or (rts and s.mode==M.Id.CAPTURE):
		for i in s.owners.size():
			if s.owners[i]==0:_frequent[i]+=elapsed
		var holding:bool=s.owners.count(0)>=(2 if armor else 1)
		if not holding and _streak>=10:_lost_at=s.ticks
		_streak=(_streak+elapsed) if holding else 0
		duration=maxi(duration,_streak)
		return duration/10
	if s.mode==M.Id.DEFENSE:
		if _first_leak<0 and s.score[1]>0:_first_leak=s.ticks
		return s.score[0]
	if s.mode==M.Id.CRYSTAL:
		for u in s.units:
			if u.team==0 and u.active and not u.repair and u.load and not u.get("ore",0) and not u.get("offline",false):
				_loaded_ticks+=elapsed
				break
	if not rts:
		if s.mode==M.Id.FREE:return s.ticks/10
		return s.score[0]
	match s.mode:
		M.Id.CRYSTAL:
			if _escorted(s):duration+=elapsed
			return duration/10
		M.Id.TRANSPORT:
			for u in s.units:
				if u.team==0 and u.active and not u.repair and u.state=="等待补给站接通":
					_wait_ticks+=elapsed
					break
			return s.post_owners.count(0)
		M.Id.FREE:
			if not _factory and s.economy.built[0]>0:
				for u in s.units:
					if u.team==0 and u.design=="factory" and u.active and u.left==0:
						_factory=true
						break
			while _seen<s.units.size():
				var made:Dictionary=s.units[_seen]
				if made.team==0 and made.kind==0:_vehicles+=1
				_seen+=1
			return int(_factory)+int(_factory and _vehicles>0)
	return 0

func _sample(s)->Dictionary:
	var blue:int=s.score[0]
	var red:int=s.score[1]
	if rts and s.mode==M.Id.TRANSPORT:blue=s.convoys[0]
	if rts and s.mode==M.Id.FREE:
		blue=_vehicles
		red=0
	return {"tick":s.ticks,"blue":blue,"red":red,"task":duration if rts and unit=="秒" else value}

func observe(s):
	if s.ticks<=_step:return
	var elapsed:int=0 if _step<0 else s.ticks-_step
	_step=s.ticks
	experiment.observe(s)
	challenge.observe(s)
	value=maxi(value,_measure(s,elapsed))
	progress=mini(goal,value)
	if reached<0 and progress>=goal:reached=s.ticks
	var point:=_sample(s)
	if first<0 and point.blue>0:first=s.ticks
	if s.ticks==MINUTE:minute=point
	_recent.append(point)
	if _recent.size()>WINDOW+1:_recent.pop_front()
	if s.ticks%50==0:
		history.append(point)
		if history.size()>121:history.pop_front()

static func clock(ticks:int)->String:
	return "%02d:%02d"%[ticks/600,(ticks/10)%60]

func chart(s)->Array:
	var points:=history.duplicate()
	if points.is_empty() or points.back().tick!=s.ticks:points.append(_sample(s))
	return points

# A child can repeat the same setup straight from the report. Record an
# early event, a fixed observation time and the outcome separately. An early
# exit has no reading at the checkpoint, even when the last score was zero.
func campaign_reading(s)->String:
	if challenge.index<0 or not s.finished() or not s.ticks:return ""
	var i:=challenge.index
	var mark:int=([30,30,95,30,30,95] if rts else [10,15,20,10,30,20])[i]
	var event:String=["首分","首袋","首次拦云","首分","首壶","首次拦云"][i]
	var unit_name:String=["分","袋","只","分","壶","只"][i]
	var reading:=event+(" %.1f 秒"%(first*.1) if first>=0 else " 尚未达成")
	for point in history:
		if point.tick==mark*10:
			reading+="    第 %d 秒  %d %s"%[mark,point.blue,unit_name]
			break
	var won:bool=s.front.assessment(s).won if rts else Challenge.Missions.won(s)
	return reading+("    过关" if won else "    结束")+" %.1f 秒"%(s.ticks*.1)

func labels(s)->Array:
	if armor or s.mode==M.Id.CAPTURE:return ["蓝队得分","红队得分"]
	match s.mode:
		M.Id.DEFENSE:return ["拦下","漏过"]
		M.Id.TRANSPORT:return ["送达批数" if rts else "铺桥段数",""]
		M.Id.FREE:
			if rts:return ["新造车辆",""]
	return ["蓝队送达","红队送达"]

func trend(s)->String:
	var now:=_sample(s)
	var names:=labels(s)
	var before:Dictionary=_recent.front()
	var span:int=(s.ticks-before.tick)/10
	var info:="%s %d"%[names[0],now.blue]
	if not names[1].is_empty():info+="    %s %d"%[names[1],now.red]
	if span>0:
		info+="    ·    近 %d 秒  +%d"%[span,now.blue-before.blue]
		if not names[1].is_empty():info+=" / +%d"%(now.red-before.red)
	return info

func compare(s)->String:
	if previous.is_empty() or minute.is_empty():return ""
	var text:="同图首分钟（上局 → 本局）  %s %d → %d"%[labels(s)[0].trim_prefix("蓝队"),previous.blue,minute.blue]
	if unit=="秒":
		var topic:="双旗最长" if armor else ("守旗最长" if s.mode==M.Id.CAPTURE else "护送")
		return text+"   %s %.1f → %.1f 秒"%[topic,previous.task*.1,minute.task*.1]
	match s.mode:
		M.Id.DEFENSE:return text+"   漏过 %d → %d"%[previous.red,minute.red]
		M.Id.TRANSPORT:return text+"   最多蓝站 %d → %d 座"%[previous.task,minute.task]
	return text+"   完成 %d → %d 步"%[previous.task,minute.task]

func moment(s)->String:
	var parts:=[]
	if first>=0:
		var event:String=labels(s)[0].trim_prefix("蓝队")
		if event=="铺桥段数":event="铺桥"
		elif event=="送达批数":event="送达"
		parts.append(clock(first)+" 首次"+event)
	if reached>=0:parts.append(clock(reached)+" 达成小目标")
	if reached>=0 and first>reached:parts.reverse()
	if unit=="秒" and (armor or s.mode==M.Id.CAPTURE):
		parts.append("最长连续 %d 秒"%value)
	if parts.is_empty():return "小目标  %d / %d %s"%[progress,goal,unit]
	return "    ·    ".join(parts)

func caption(s)->String:
	if experiment.started>=0:
		if experiment.stop<0:return "实验还剩 %d 秒"%experiment.left(s)
		if not experiment.report_seen:return "课堂  ·  看结果"
	return "战场课堂  %d/%d"%[progress,goal]

func facts(s)->String:
	if armor:
		var lines:=[]
		for i in 3:
			lines.append(Lessons.LANES[i]+" "+["蓝","红","争夺中"][posmod(int(s.owners[i]),3)])
		return "    ".join(lines)
	if s.mode==M.Id.DEFENSE:
		var clouds:=0
		for u in s.units:
			if u.active and u.kind==4 and u.wait==0:clouds+=1
		return "已出发 %d / %d 波    路上 %d 只    漏过 %d / 5 只"%[s.waves_sent,s.goal,clouds,s.score[1]]
	if rts:
		var base:="积木 %d    蓝队补给站 %d / 2"%[s.economy.stock[0],s.post_owners.count(0)]
		match s.mode:
			M.Id.CAPTURE:return base+"    中央旗"+["归蓝队","归红队","争夺中"][posmod(int(s.owners[0]),3)]
			M.Id.TRANSPORT:return base+"    完工 %d / 3 段"%s.score[0]
			M.Id.FREE:return base+"    已建 %d 座"%s.economy.built[0]
		return base+"    距目标还差 %d 批"%maxi(0,s.goal-s.score[0])
	if s.mode==M.Id.FREE:return "自由观察 · 本局没有指定的胜负目标"
	return "蓝队目标 %d    还差 %d    已用 %d 秒"%[s.goal,maxi(0,s.goal-s.score[0]),s.ticks/10]

func analysis(s)->String:
	if s.finished():return _review(s)
	if armor:
		var ours:int=s.owners.count(0)
		var theirs:int=s.owners.count(1)
		var extra:="只算信标，保持 10 秒，蓝队能得 %d 分，红队能得 %d 分。"%[10*ours,10*theirs]
		if ours>=2:return extra+"想一想，为争第三座丢掉一座值得吗？"
		if ours==1:return extra+"看看哪一座还没有变红，能不能兼顾第二座？"
		return extra+"先看哪一线最接近变蓝，试着守住第一座。"
	match s.mode:
		M.Id.CAPTURE:
			if rts:
				var power:int=s.control[0]
				if s.owners[0]==0:return "旗在蓝队手里。再守 10 秒就能多拿 10 分。留意红队靠近时旗色的变化。"
				if power>0:return "中央旗已向蓝队靠近 %d%%。伙伴暂时留在旗边，变蓝后才开始得分。"%power
				if power<0:return "红队在中央占了优势。先看附近有几位伙伴，再决定要不要从补给站调人。"
				return "旗还没有偏向哪一边。靠近旗的伙伴越多，越容易把旗变成蓝色。"
			var held:=0
			for u in s.units:
				if u.team==0 and u.active and u.hold and not u.repair and not u.wait:held+=1
			if held>0:return "蓝队有 %d 人站稳。保持 5 秒，预计还能拿 %d 分。看看队友走的是哪条路。"%[held,held*5]
			return "蓝队还没有伙伴站稳。找出到旗边最近的伙伴，看看前面有没有坡。"
		M.Id.DEFENSE:
			var leaks:int=s.score[1]-_recent.front().red
			if leaks>0:return "这段时间漏过 %d 只。沿着最后一段路倒着找，哪里离最近的塔最远？"%leaks
			if s.waves_sent==0:return "第一波还没到。沿着蓝营门口往回找，先猜云团会从哪条路来。"
			return "这段时间没有漏过。下一波更挤时，看看几座塔能不能互相帮忙。"
		M.Id.TRANSPORT:
			if rts:
				var count:int=s.post_owners.count(0)
				if s.score[0]>=s.goal:return "三段桥都接通了。回头看，车队和补给站哪一边等待得更久？"
				if s.score[0]>count:return "下一段还缺 %d 座补给站。先派一位伙伴去没有变蓝的站，车才能继续装货。"%(s.score[0]-count)
				return "再运 %d 批能铺好下一段。运输车在路上时，看看下一段要用的站接通了吗？"%(3-s.convoys[0]%3)
			return "每送达一批就多一段桥。对比去程和回程，找找哪一段地面值得先铺路。"
		M.Id.FREE:
			if rts:
				if not _factory:return "先留出 100 块积木造车辆工厂。施工时让另一位伙伴继续采集。"
				if not _vehicles:return "工厂已经建好。看一看积木余额和门口的空地，能让第一辆车出发吗？"
				return "新车已出发。看看积木还够不够再造一辆，下一步该多采集还是继续造车？"
			return "记下队友经过的地面和位置。和上次比较时，别忘了用同样的时间。"
	var loaded:=0
	for u in s.units:
		if u.team==0 and u.active and u.load and not u.get("ore",0):loaded+=1
	if loaded:
		var tip:="护送伙伴离车够近吗？" if rts else "回去的路上哪里走得慢？"
		return "蓝队有 %d 位伙伴带着货。送回蓝营才得分。"%loaded+tip
	if s.score[0]>s.score[1]:return "蓝队暂时领先 %d 批。看看下一批由谁运，路上要等多久？"%(s.score[0]-s.score[1])
	return "蓝队还没有伙伴带着货。沿着中央到蓝营找一遍，谁离取货点最近？"

func _review(s)->String:
	if s.ticks==0:return "这局还没开始计时。下次先记住一个目标，再看队友怎么到达那里。"
	if armor:
		var lane:int=_frequent.find(_frequent.max())
		if _frequent[lane]==0:return "这局还没把信标变蓝。先在地图上选一座，看看哪些伙伴能最早到。"
		var text:="蓝队守得最久的是%s，累计 %.1f 秒。"%[Lessons.LANES[lane],_frequent[lane]*.1]
		if _lost_at>=0:return text+"最后一次没能继续守住两座是在 "+clock(_lost_at)+"。当时哪里变色了？"
		if duration==0:return text+"能不能保住它，再分出一位伙伴去邻近的信标？"
		return text+"从一座变成两座时，每秒能多拿几分？"
	match s.mode:
		M.Id.CAPTURE:
			if rts:
				if not _frequent[0]:return "蓝队还没占过中央旗。下次先观察队友何时到旗边，再决定要不要分人去补给站。"
				return "中央旗累计变蓝 %.1f 秒，最长一次 %.1f 秒。回放里看看是哪一步让伙伴们站稳了。"%[_frequent[0]*.1,duration*.1]
			return "蓝队共得 %d 分。回放里找一段涨得最快的时间，数数当时几位伙伴在旗边。"%s.score[0]
		M.Id.DEFENSE:
			if _first_leak>=0:return "第一只云团在 "+clock(_first_leak)+" 进入蓝营。回放时提前几秒暂停，看它最后从哪座塔旁边经过。"
			if s.score[0]:return "蓝队拦下 %d 只，没漏过。看回放时找一找，哪些塔能一起照顾同一段路？"%s.score[0]
			return "这段时间还没拦到云团。看看最近的塔能不能够到它们经过的路。"
		M.Id.TRANSPORT:
			if rts:
				if _wait_ticks>0:return "有 %.1f 秒车队在等补给站接通。先派人去站点，能省下多少等待时间？"%(_wait_ticks*.1)
				return "蓝队送到了 %d 批，没有因缺补给站而停下来等。每三批一段，还差几批能把桥铺完？"%s.convoys[0]
			return "蓝队把 %d 批建材送回营地。去程和回程里，哪一段走得最慢？"%s.score[0]
		M.Id.FREE:
			if rts:return "蓝队完成 %d 座建筑，新造 %d 辆车。看看最后剩下的积木够做什么。"%[s.economy.built[0],_vehicles]
			return "这次观察了 %.1f 秒。选一个地标，说说伙伴经过它时脚下是什么地面。"%(s.ticks*.1)
	if _loaded_ticks==0:return "蓝队还没有取到货。看看运输车的路线，怎样才能早点到装货点？"
	if rts:
		if not duration:return "蓝队带货走了 %.1f 秒，4 格内没有伙伴护送。回程哪一段最需要帮忙？"%(_loaded_ticks*.1)
		return "蓝队带货走了 %.1f 秒，其中 %.1f 秒有伙伴在 4 格内护送。哪段路容易走散？"%[_loaded_ticks*.1,duration*.1]
	return "蓝队带货走了 %.1f 秒，送到 %d 批。回程时，哪里让车慢了下来？"%[_loaded_ticks*.1,s.score[0]]

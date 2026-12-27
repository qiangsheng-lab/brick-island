extends RefCounted
## Short, optional questions about the rules of the toy board. Keep the
## historical stories in the briefing, separate from these game mechanics.
const M=preload("res://core/simulation/game_modes.gd")
const CAMPAIGN=[
	"井陉 · 峡谷把路挤窄了。先找能并排走的地方，再看谁先到旗边。",
	"官渡 · 先找浅滩和木桥。下雨后，原来的近路还快吗？",
	"赤壁 · 从蓝营往回看三座浮桥。哪两条路会先汇合？",
	"定军山 · 找到高地和坡脚。路程相同，爬坡的队伍要提前多久出发？",
	"街亭 · 沿泉眼到蓝营找一条回程路。只赶到水源，能得分吗？",
	"淝水 · 云团会绕路。看清它们从哪边来，再决定把减速留给哪一波。"]
const ARMOR=[
	"松涛浅滩 · 看看哪条线要过浅滩。距离一样，过水的车会晚到吗？",
	"赤沙油田 · 找找碎石和硬路。哪条线需要预留更多行车时间？",
	"极光冰港 · 冰面会拖慢车队。观察下雪时两支队伍到达的先后。"]
const LANES=["A 北线","B 中线","C 南线"]

static func terrain(b:Dictionary)->String:
	if b.has("battlefield"):return CAMPAIGN[int(b.battlefield)]
	if b.get("armor",false):return ARMOR[int(b.armor_index)]
	if b.mode==M.Id.DEFENSE:return "从蓝营往回找，哪一段能同时照顾两条路？再看实际的云团从哪经过。"
	return "点一点道路、坡地和水边。先猜哪条路好走，再把猜想放到地图上试。"

static func _card(plan:String,move:String,ask:String,a:String,b:String,correct:int,why:String,retry:String)->Dictionary:
	return {"plan":plan,"move":move,"ask":ask,"options":[a,b],"correct":correct,"why":why,"retry":retry}

static func lesson(b:Dictionary,rts:bool)->Dictionary:
	# The mission's score decides the plan. A local constraint changes
	# the example and gives the family a different decision to discuss.
	var card:=_objective(b,rts)
	match int(b.get("battlefield",-1)):
		0:
			card.topic="集中力量"
			card.retry="只改开局去旗边的人数，比较第一次得分时间。"
		1:
			card.topic="保护补给"
			if not rts:card.move="让一队过浅滩，另一队走桥。在雨前和雨后各看一次回程。"
		2:
			card.topic="照顾多条路"
			card.move="从蓝营沿路往回看，找到两座浮桥通向的路口，在旁边放塔。"
		3:
			card.topic="安排先后"
			card.move="先在地图上找山坡。看看谁爬得慢，试着在上坡时用鸣鼓加速。"
			card.ask="两队走同样远，一队要爬坡。想一起到，谁先走？"
			card.options=["爬坡的队伍","走平地的队伍"]
			card.correct=0
			card.why="同样的伙伴上坡通常要多花时间。先走能补上这段差距。"
			card.retry="只改鸣鼓加速的时机，比较第一次得分的时间。"
		4:
			card.topic="分工与接力"
			card.ask="赶到泉眼后，怎样知道取水的办法有没有用？"
			card.options=["数泉眼边的人","数送回营的水"]
			card.correct=1
			card.why="人多也可能在等。相同时间里，送回的水越多，办法就越有效。"
		5:
			card.topic="把握时机"
			card.move="先看云团会走哪条路。冰晶减速只能用一次，想好什么时候用。"
			card.ask="减速时间有限，什么时候能让更多云团慢下来？"
			card.options=["路上还没有云团","一群云团靠近塔时"]
			card.correct=1
			card.why="云团在塔边停留得久，塔就有更多时间拦住它们。"
			card.retry="保持塔位不变，只换发动减速的时机，看看漏过几只。"
	if b.get("armor",false):card.topic="做出取舍"
	return card

static func _objective(b:Dictionary,rts:bool)->Dictionary:
	if b.get("armor",false):
		return _card("先守两座信标。每座每秒加 1 分，守住两座就能比只守一座多积 1 分。",
			"把队伍分给相邻两线，留一辆车支援先变色的那一线。" if rts else "观察三线颜色，把这次加速用在快要变色的那条线上。",
			"只算信标，哪种办法能在 10 秒里拿到 20 分？","一座守 10 秒","两座各守 10 秒",1,
			"2 座 × 10 秒 = 20 分。第三座很诱人，也会分走守旗的伙伴。","只换一条优先支援的线，比较连续守住两座的时间。")
	match int(b.mode):
		M.Id.CAPTURE:
			if rts:
				return _card("先让中央旗变蓝，再争补给。旗每秒给 1 分，补给站提供建造用的积木。",
					"先让两名伙伴一起靠近中央。旗变蓝后，观察红队再分人去补给站。",
					"只差几分就能赢，守哪里能直接加分？","中央旗","补给站",0,
					"补给能帮你造车，中央旗才会持续加分。守住多久也很重要。","只改变第一批去中央的人数，比较第一次得分的时间。")
			return _card("比谁在旗边站得久。每个站稳的伙伴每秒得 1 分。",
				"先看上路和下路谁先到，再试让伙伴一起站到黄旗下。",
				"伙伴们都站稳了，哪队在 5 秒里得分更多？","一人守旗","两人守旗",1,
				"一人得 5 分，两人得 10 分。把人数和时间一起考虑。","保持人数相同，只换一条路线，比较第一次得分的时间。")
		M.Id.DEFENSE:
			return _card("守住蓝营，尽量不漏云团。路口比空地更值得先照顾。",
				"先看哪几条路汇合，在旁边放塔。云团挤在一起时再试减速。" if rts or b.has("battlefield") else "沿云团的路线找汇合点，在旁边放塔。下一局只移动一座塔。",
				"两条小路在营前汇合，第一座塔放在哪儿？","汇合点旁边","离小路很远的空地",0,
				"靠近汇合点，塔有机会照顾两路。还要看射程和路边的遮挡。","只移动一座塔，比较同一波过后漏过的云团数。")
		M.Id.TRANSPORT:
			if rts:
				return _card("每 3 批建材铺一段桥。第二段要有一座补给站，第三段要有两座。",
					"运输车往返时，先派伙伴去北站，再看南站。别让车等着装货。",
					"已经铺好两段，只有一座蓝站。先做什么？","再造一辆车","接通另一座站",1,
					"车再多也要等补给。先解决让大家停工的那一步。","只改变派人去第二座站的时间，比较第一分钟送到的批数。")
			return _card("把建材送回蓝营，每送达一批就铺好一段桥。",
				"先找装货点，沿回程看看哪里会减速。试着让两名伙伴分头运。",
				"车已经装满建材，怎样才能铺桥？","留在装货点","把建材送回蓝营",1,
				"取货只是第一步。运回去才算完成一趟，回程也要算时间。","只改装货点附近的一段路，比较第一批送达的时间。")
		M.Id.FREE:
			if rts:
				return _card("做一次分工实验。一边收集积木，一边造车，看看哪一步容易让队伍等。",
					"留一名工程队员采集，另一名造车辆工厂。完工后点工厂造一辆车。",
					"工厂有了，积木快用完了。先让谁帮忙？","采集的工程队员","再造一座空工厂",0,
					"采集能补充积木。工厂再多，没有材料也开不了工。","只调整采集人数，看第一分钟能造好几辆车。")
			return _card("做一次公平的行车实验，找出一段会让队友慢下来的路。",
				"留好这张地图，先看 30 秒。下一次只改一段路，看看相同时间走到哪里。",
				"要知道铺路有没有用，第二次怎样做？","车和路都换","只换一段路",1,
				"一次只改一个条件，才容易说清变化可能来自哪里。","只换一段地面，比较同一位伙伴在第 30 秒的位置。")
	var item:="水晶"
	if b.get("battlefield",-1)==1:item="粮草"
	elif b.get("battlefield",-1)==4:item="泉水"
	return _card("把%s送回蓝营才得分。取货、回程和下一趟都要照顾到。"%item,
		"选轻型战车，给运输车下护送令。装货后，观察它们有没有一起回家。" if rts else "沿蓝队的回程找慢路。让两位伙伴走不同的路，看看谁先送到。",
		"伙伴已经取到%s，接下来哪一步会得分？"%item,"送回蓝营","继续等在原地",0,
		"到家才计分。可以看第一趟花了多久，再算后面还有几趟的时间。",
		"只换开始护送的时机，比较第一分钟送达几批。" if rts else "只换一条回程路，比较第一批送达的时间。")

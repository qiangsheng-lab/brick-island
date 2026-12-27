extends RefCounted
## A short, optional prediction. No score, rewards, persistence or commands.
## Read only the same clock and visible goals used by this match.
const M=preload("res://core/simulation/game_modes.gd")
const SPAN:=300
var question:=""
var hint:=""
var measure:=""
var goal:=1
var answer:=-1
var started:=-1
var stop:=-1
var amount:=0
var report_seen:=false
var _key:=""
var _initial:=0
var _existing:={}
var _holding:=0
var _unit:=-1
var _first_pos:Vector3

func _define(kind:String,target:int,what:String,ask:String,tip:String):
	_key=kind
	goal=target
	measure=what
	question=ask
	hint=tip

func prepare(s):
	started=-1
	stop=-1
	amount=0
	answer=-1
	_holding=0
	report_seen=false
	_existing.clear()
	_unit=-1
	var rts:bool=s.snap.has("strategy_version")
	if s.board.get("armor",false):
		_define("pair",5,"连续守住两座的秒数","蓝队能同时守住两座信标，连续 5 秒吗？",
			"先看 A、B、C 的颜色。试着只调整一条线的支援，留意另一座会不会变色。")
		return
	match s.mode:
		M.Id.CAPTURE:
			_define("points",10,"蓝队新增分数","蓝队能再拿到 10 分吗？",
				"先算一算，30 秒里有多少秒能用来赶路？观察旗子变蓝要花多久。" if rts else "看谁离旗最近。两位伙伴一起站稳，得 10 分要多久？")
		M.Id.DEFENSE:
			if rts and s.next_wave-s.ticks>SPAN and s.waves_sent==0:
				_define("tower",1,"新完工的塔","第一波出发前，能新建好一座塔吗？","选一个路口，看看积木够不够，再算上工程队员走到那里的时间。")
			else:
				_define("clouds",1,"新拦下的云团","蓝队能再拦下一只云团吗？","先看看最近的云团在哪里。它要多久才能飘到塔边？")
		M.Id.FREE:
			if rts:_define("work",1,"新完工的建筑或队员","蓝队能完成一项建造或生产吗？","观察工厂的进度和积木余额，试试只调整一项安排。")
			else:
				for u in s.units:
					if u.active and u.team==0 and u.kind!=2:
						_unit=u.id
						break
				_define("travel",5,"离起点最远的格数","蓝队 %d 号伙伴能离现在的位置至少 5 格吗？"%(_unit+1),"看前方有没有坡和水，记下这位伙伴现在站的地方。")
		_:
			_define("cargo",1,"新送达的批数","蓝队能再送到一批物资吗？",
				"先看车有没有货，再看补给站够不够。只改一次派人去补给站的时机。" if rts and s.mode==M.Id.TRANSPORT else "先看车有没有货，沿着回程估一估。路上有哪些地方会变慢？")

func available()->bool:
	return _key!="travel" or _unit>=0

func _counter(s)->int:
	match _key:
		"tower":
			var towers:=0
			for u in s.units:
				if u.team==0 and u.design=="tower" and u.left==0 and u.active and not _existing.has(u.id):towers+=1
			return towers
		"work":return s.economy.built[0]+s.economy.made[0]
		"cargo":
			if s.snap.has("strategy_version"):return s.convoys[0]
		"travel","pair":return 0
	return s.score[0]

func predict(s,yes:bool):
	if started>=0 or s.finished() or not available():return
	started=s.ticks
	answer=int(yes)
	if _key=="tower":
		for u in s.units:
			if u.team==0 and u.design=="tower" and u.left==0:_existing[u.id]=true
	_initial=_counter(s)
	if _unit>=0:_first_pos=s.units[_unit].pos

func observe(s):
	if started<0 or stop>=0 or s.ticks<=started:return
	match _key:
		"pair":
			_holding=(_holding+1) if s.owners.count(0)>=2 else 0
			amount=maxi(amount,_holding/10)
		"travel":
			var p:Vector3=s.units[_unit].pos-_first_pos
			amount=maxi(amount,floori(Vector2(p.x,p.z).length()))
		_:amount=maxi(amount,_counter(s)-_initial)
	if s.ticks>=started+SPAN or s.finished():stop=s.ticks

func finish(s):
	if started>=0 and stop<0:stop=s.ticks

func left(s)->int:
	return maxi(0,ceili((started+SPAN-s.ticks)*.1))

func verdict()->String:
	if stop<0:return ""
	if stop-started<SPAN and amount<goal:return "这局提前结束，观察时间不足。留下数据，下局再试。"
	if (amount>=goal)==bool(answer):return "和你的预测一致！说说看，地图上哪条线索帮到了你？"
	return "结果和预测不同。找找刚才漏看的线索，下次只改一个做法。"

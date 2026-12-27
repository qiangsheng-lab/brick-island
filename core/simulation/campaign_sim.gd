extends "res://core/simulation/world_sim.gd"
## Squad orders are repeatable. A separate one-shot ability lasts six seconds.
const Dispatch = preload("res://core/simulation/campaign_dispatch.gd")
var dispatch := Dispatch.new()
const SECONDS:=6
const DURATION:=roundi(SECONDS / STEP)
var _key:=-1
var _left:=0

func start(starting:Dictionary,legacy_paths:=false):
	_key=-1
	_left=0
	super.start(starting,legacy_paths)
	dispatch.begin(self)

func order_name(key:int)->String:
	match key:
		0:return "全塔连发" if mode==Modes.Id.DEFENSE else "鸣鼓加速"
		1:return "冰晶减速"
	return ""

func order_used()->bool:
	return _key>=0

func current_order()->int:
	return _key

func active_ticks()->int:
	return _left

func issue(key:int)->bool:
	if snap.is_empty() or snap.has("order") or finished() or order_name(key).is_empty():
		return false
	snap.order={"key":key,"tick":ticks+1}
	_key=key
	_left=DURATION
	return true

func trigger_events():
	super.trigger_events()
	dispatch.advance(self)
	var order:Variant=snap.get("order")
	# JSON restores numbers as floats. Numeric equality also accepts 0.0 and 1.0.
	if order is Dictionary and order.get("tick")==ticks and (order.get("key")==0 or order.get("key")==1):
		_key=int(order.key)
		_left=DURATION
		note("发动"+order_name(_key)+"，持续 %d 秒"%SECONDS)
	if _left==0 or _key!=0 or mode!=Modes.Id.DEFENSE:return
	# One extra cooldown tick before the standard targeting pass. Never
	# perform a second attack pass or decrement a newly fired shot.
	for u in units:
		if not u.active or u.team!=0 or u.kind!=2:continue
		u.cool=maxi(0,u.cool-1)
		for key in u.weapon_cool:
			u.weapon_cool[key]=maxi(0,u.weapon_cool[key]-1)

func _weapon_target(u:Dictionary, possible:Array, radius:float)->int:
	var pick := dispatch.preferred(self, u, possible, radius * radius)
	return pick if pick >= 0 else super._weapon_target(u, possible, radius)

func _tower_target(u:Dictionary)->int:
	var pick := dispatch.preferred(self, u, units, TOWER_RANGE_SQUARED)
	return pick if pick >= 0 else super._tower_target(u)

func arrive(u:Dictionary):
	if not dispatch.moves.has(u.id):
		super.arrive(u)
		return
	# Only a loaded return to the actual camp counts. Reaching an arbitrary
	# waypoint neither claims a flag nor creates or delivers cargo.
	var home:bool = dispatch.moves[u.id].action == "home"
	if home and u.load: super.arrive(u)
	u.standby = true
	u.state = "回营待命" if home else "集结待命"
	note_at("蓝队 %d 号 · %s" % [u.id + 1, u.state],u.pos)

func move_unit(u:Dictionary):
	if u.get("standby", false):
		u.state = {"hold":"原地待命", "home":"回营待命", "rally":"集结待命"}[dispatch.moves[u.id].action]
		return
	# Apply at movement time so delayed arrivals and new waves get the
	# same effect, with no accumulated scaling or stale speed on expiry.
	var base:float=u.speed
	if _left>0:
		if _key==0 and u.team==0 and mode!=Modes.Id.DEFENSE:u.speed=base*1.5
		elif _key==1 and u.team==1:u.speed=base*.5
	super.move_unit(u)
	u.speed=base

# A mission requires reaching the goal. Decide before logging the final event.
func _score_outcome() -> Outcome:
	if maxi(score[0],score[1])<goal: return Outcome.TIMEOUT
	return super._score_outcome()

func step():
	if finished():return
	super.step()
	dispatch.prune_targets(self)
	if _left>0:
		_left-=1
		if _left==0:note(order_name(_key)+"结束")

func note(message:String):
	# Keep the final outcome last if the match ends before the order expires.
	if finished() and _left>0:
		_left=0
		super.note(order_name(_key)+"结束")
	super.note(message)

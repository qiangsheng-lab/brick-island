extends RefCounted
## Toy modules use the vehicle's battery bus. Distances are map cells and
## durations are 0.1 s simulation ticks, including in the practice range.
const Modes = preload("res://core/simulation/game_modes.gd")
const Mount=preload("res://core/weapons/weapon_mount.gd")
const MODES=["全部启用","泡泡连发炮","冰晶减速炮","星环脉冲炮","仅护盾","全部关闭"]
const AIM=["最近优先","领跑优先"]
const SPECS={
	"bubble_cannon":{"damage":22,"name":"泡泡连发炮","short":"泡泡","color":"ff587a","range":4.5,"cooldown":12,"slow":.30,"duration":6,"mode":1,"tip":"发射彩色泡泡，短时间减速。冷却快，适合连续发射。"},
	"frost_cannon":{"damage":26,"name":"冰晶减速炮","short":"冰晶","color":"2596ff","range":6.0,"cooldown":34,"slow":.60,"duration":16,"mode":2,"tip":"冰晶让目标明显慢下来。射程最远，可以提前拦截。"},
	"pulse_cannon":{"damage":20,"name":"星环脉冲炮","short":"星环","color":"8851ed","range":5.0,"cooldown":42,"slow":.40,"duration":9,"mode":3,"tip":"星环从落点向外扩散，半径 2 格内最多影响 3 个目标。"},
	"shield_emitter":{"damage":0,"name":"能量护盾","short":"护盾","color":"19ce9e","range":0.0,"cooldown":50,"slow":0.0,"duration":0,"mode":4,"tip":"自动挡住一次命中。再次亮起后，就能接着保护车身。"}
}

static func equipped(parts:Array)->Array[String]:
	var result:Array[String]=[]
	if parts.any(func(p):return SPECS.has(p.kind)):
		for id in Mount.linked(parts):
			var key:String=parts[id].kind
			if key not in result:result.append(key)
	return result

static func enabled(kind:String,mode:int)->bool:
	if not SPECS.has(kind):return false
	return mode==0 or mode==SPECS[kind].mode or (kind=="shield_emitter" and mode in [1,2,3])

static func describe(kind:String)->String:
	var s:Dictionary=SPECS[kind]
	if s.range==0:return "抵挡 1 次   ·   %s 秒充能"%String.num(s.cooldown*.1,1)
	return "射程 %s 格   ·   冷却 %s 秒"%[String.num(s.range,1),String.num(s.cooldown*.1,1)]

static func effect(kind:String)->String:
	var s:Dictionary=SPECS[kind]
	if s.range==0:return "护盾自动拦截"
	return "威力 %d，减速 %d%%，持续 %s 秒"%[s.damage,roundi(s.slow*100),String.num(s.duration*.1,1)]

static func active(keys:Array,mode:int,mission:int)->Array[String]:
	var result:Array[String]=[]
	if mission!=Modes.Id.TRANSPORT:
		for key in keys:
			if mission==Modes.Id.DEFENSE and key=="shield_emitter":continue
			if enabled(key,mode):result.append(key)
	return result

extends RefCounted
## Keep only the two most recent free drives with this assembly. A program
## can be designed to stop early or go in circles, so never rank it here.
const Motion=preload("res://core/physics/drive_motion.gd")
enum Outcome { FINISH, SLIP, STALL, OUTSIDE, TIME_LIMIT }
const VARIABLES=["scene","lane","grade","payload"]
var samples:Array=[]

func add(motion:Motion,outcome:Outcome,scene:int,lane:int,grade:int,payload:int):
	samples.append({"scene":scene,"lane":lane,"grade":grade,"payload":payload,
		"result":outcome,"elapsed":motion.elapsed,"distance":motion.pos.y,
		"steered":motion.steered,"power":motion.torque,"grip":motion.traction,
		"need":motion.peak_demand})
	if samples.size()>2:samples.pop_front()

func comparison()->Dictionary:
	if samples.size()<2:return {"kind":"first"}
	var a:Dictionary=samples[0]
	var b:Dictionary=samples[1]
	if a.steered or b.steered:return {"kind":"steered"}
	var changed:=VARIABLES.filter(func(key):return a[key]!=b[key])
	if changed.size()>1:return {"kind":"mixed"}
	var diff:={"kind":"single" if changed.size()==1 else "repeat","key":changed[0] if changed else ""}
	# Even a very short unsuccessful run must never look like a faster car.
	if a.result==Outcome.FINISH and b.result==Outcome.FINISH:
		diff.seconds=a.elapsed-b.elapsed
	return diff

func experiment()->Dictionary:
	var last:Dictionary=samples.back()
	# A straight reference drive first. Otherwise vary exactly one setting.
	if last.steered or last.result==Outcome.OUTSIDE:return {}
	if last.result==Outcome.SLIP and last.lane!=0:return {"lane":0}
	if last.result==Outcome.STALL and last.payload>0:return {"payload":0}
	if last.result!=Outcome.FINISH:
		if last.grade>0:return {"grade":0}
		if last.lane!=0:return {"lane":0}
		return {}
	if last.payload==0:return {"payload":5}
	if last.grade>0:return {"grade":0}
	return {"lane":2 if last.lane==0 else 0}

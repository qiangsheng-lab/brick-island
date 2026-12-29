extends RefCounted
## A decision log drives both live games and isolated alternative turns.
## The sequence is route → sight → interception → fire → objectives → repairs.
const Goals=preload("res://core/turns/operations/objectives.gd")
const Staff=preload("res://core/turns/operations/staff.gd")
const Engagement=Goals.Engagement
const March=Goals.March
const Plan=Goals.Plan
const Recon=Plan.Recon
const Arena=Goals.Arena
const Squad=Arena.Squad
var area:Arena
var captains:Array
var kit:int
var level:int
var shape:int
var history:=[]
var state:Dictionary
var red:Dictionary

func _init(map:Arena,advisor:=0,module:=0,difficulty:=0,opening:=0):
	area=map
	kit=module
	level=difficulty
	shape=opening
	captains=[advisor,(area.index+1)%3]
	state={"cells":area.starts.duplicate(),"life":Squad.HEALTH+Squad.HEALTH,
		"load":[0,0,0,0,0,0,0,0,0,0],"owners":[-1,-1,-1],"score":[0,0],
		"stock":[5 if kit==6 else 3,3],"seen":[[],[]],"trail":[{},{}],"radar":[-1,-1],
		"clouds":[],"returned":[],"escorted":[false,false],"protected_trip":false,
		"lesson":0,"main":false,"disabled":0}
	if area.mode==Arena.M.FREE:state.stock=[5,5]
	area.configure(weather())
	Recon.update(area,state,1)
	red=Staff.plan_red(self)

func number()->int:
	return history.size()+1

func weather()->int:
	return area.weather(number())

func finished()->bool:
	return Goals.ended(area,state,history.size())

func result()->Dictionary:
	return Goals.result(area,state,history.size())

func start_plan()->Dictionary:
	if history.is_empty():return Staff.suggest(self,0,shape)
	return Plan.carried(self,history.back().plans[0],history.back().paths)

func advance(proposal:Variant)->bool:
	if finished():return false
	var p:=Plan.normal(self,proposal,0)
	if p.is_empty() or Plan.normal(self,red,1).is_empty():return false
	area.configure(weather())
	var t:={"no":number(),"weather":weather(),"before":state,"after":state.duplicate(true),
		"plans":[p,red.duplicate(true)],"orders":p.orders+red.orders,"kit":kit,"captains":captains,
		"detours":[],"secured":[],"smoke":[],"paths":[],"halts":[],"watch":{},"locks":[],"shots":[],"hits":[],"fixes":[],
		"interceptors":[],"cloud_motion":[],"pickups":{},"delivery":{},"lost":{},"held":[],"station":[]}
	March.execute(self,t)
	Goals.clouds(self,t)
	Engagement.resolve(self,t)
	Goals.settle(area,t)
	Engagement.repairs(area,t)
	for side in 2:
		var points:int=state.stock[side]-Plan.COST[t.plans[side].art]+1
		t.after.stock[side]=5 if area.mode==Arena.M.FREE else mini(5,points)
	history.append(t)
	state=t.after
	area.configure(weather())
	Recon.update(area,state,number())
	if not finished():red=Staff.plan_red(self)
	return true

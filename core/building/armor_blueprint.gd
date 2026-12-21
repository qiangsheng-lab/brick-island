extends RefCounted
## A pair of independent traction motors flanks the central battery. Indices
## remain the same for both teams so repair and replay use the original parts.
const Models=preload("res://core/building/model_presets.gd")
const FRAME:="253443"
const STEEL:="53697a"
const IVORY:="ecfff9"
const GOLD:="ffc02b"
const PAINT:=["147de2","ec4934"]
const SHADOW:=["1c4b93","a32936"]
const WEAPON:="pulse_cannon"

static func parts(team:int)->Array:
	var p:=[]
	var ink:String=PAINT[team]
	var dark:String=SHADOW[team]
	for x in [-6,4]:Models.add(p,"track",x,-7,0,STEEL)
	Models.add(p,"plate_8x12",-4,-6,2,FRAME)
	for x in [-4,2]:Models.add(p,"motor",x,-4,3,dark)
	Models.add(p,"battery",-2,-4,3,ink)
	Models.add(p,"controller",-2,-6,3,FRAME,2)
	Models.add(p,"brick_6x8",-4,0,3,dark,1)
	Models.add(p,"plate_8x12",-4,-6,8,FRAME)
	Models.add(p,"plate_8x12",-4,-6,9,dark)
	Models.add(p,"plate_12x12",-6,-6,10,dark)
	# Sloped glacis, twin headlamps and a pair of rear cooling louvres.
	Models.add(p,"plate_1x8",-4,6,5,FRAME,1)
	for x in [-4,3]:Models.add(p,"light",x,6,6,"fcffb5")
	Models.add(p,"rail_1x6",-3,6,6,STEEL,1)
	for x in [-6,2]:Models.add(p,"slope_3x4",x,3,11,ink,1 if x>0 else 3)
	for x in [-2,0]:Models.add(p,"stripe",x,3,11,ink)
	for x in [-6,4]:
		Models.add(p,"rail_2x6",x,-3,11,FRAME)
		Models.add(p,"slope_2x3",x,-6,11,dark,2)
	for x in [-4,0]:Models.add(p,"rail_3x4",x,-6,11,STEEL,1)
	Models.add(p,"dish_6",-3,-3,11,STEEL)
	Models.add(p,WEAPON,-1,-2,12,ink)
	return p

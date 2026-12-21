extends RefCounted
## Mutable workshop blueprints. Each call builds new arrays and dictionaries
## so changing a saved work cannot alter the next copy or another profile.
const Kits = preload("res://core/building/model_kits.gd")

static func add(parts: Array,kind: String,x: int,z: int,y: int,c: String,r := 0) -> void:
	parts.append({"kind":kind,"x":x,"z":z,"y":y,"r":r,"c":c})

static func starter() -> Array:
	var pieces := []
	const GOLD := "ffb615"
	const LAGOON := "0ac3a3"
	const IVORY := "f4fbff"
	const FRAME := "27394e"
	const ROYAL := "2368d1"
	const ICE := "1dbdf0"
	const ORANGE := "ff4c32"
	# Two powered side pods, low battery and dark undercarriage.
	add(pieces,"track",-6,-7,0,GOLD)
	add(pieces,"track",4,-7,0,GOLD)
	add(pieces,"plate_8x12",-4,-6,2,FRAME)
	add(pieces,"motor",-4,-4,3,ROYAL)
	add(pieces,"motor",2,-4,3,ROYAL)
	add(pieces,"battery",-2,-4,3,ROYAL)
	add(pieces,"controller",-2,-6,3,FRAME,2)
	for x in [-4,2]:
		add(pieces,"brick_2x2",x,-6,3,FRAME)
		add(pieces,"brick_2x6",x,0,3,FRAME)
		add(pieces,"plate_2x6",x,0,6,ROYAL)
		add(pieces,"plate_2x6",x,0,7,ROYAL)
		add(pieces,"tile_2x2",x,-6,6,ORANGE)
		add(pieces,"plate_2x2",x,-6,7,FRAME)
	add(pieces,"brick_4x6",-2,0,3,FRAME)
	add(pieces,"plate_4x6",-2,0,6,FRAME)
	add(pieces,"plate_4x6",-2,0,7,FRAME)
	add(pieces,"plate_8x12",-4,-6,8,FRAME)
	add(pieces,"plate_8x12",-4,-6,9,ROYAL)
	# Bumper, grille and four lamps.
	add(pieces,"plate_1x8",-4,6,5,FRAME,1)
	add(pieces,"plate_1x8",-4,6,6,"94b0c5",1)
	for x in [-4,-3,2,3]:
		add(pieces,"light",x,6,7,"8efcff")
	add(pieces,"vent",-2,6,7,"788ca0")
	add(pieces,"vent",0,6,7,"788ca0")
	add(pieces,"tile_1x8",-4,6,9,FRAME,1)
	add(pieces,"plate_12x12",-6,-6,10,FRAME)
	add(pieces,"plate_12x12",-6,-6,11,GOLD)
	# Nose, side protection and cabin.
	for x in [-6,-4,2,4]:
		add(pieces,"slope_2x3",x,3,12,LAGOON)
	add(pieces,"stripe",-2,3,12,ROYAL)
	add(pieces,"stripe",0,3,12,ROYAL)
	add(pieces,"canopy",-3,-3,12,ICE)
	for x in [-6,3]:
		add(pieces,"slope_3x3",x,-6,12,LAGOON,2)
		add(pieces,"brick_2x6",x+(1 if x<0 else 0),-3,12,LAGOON)
		add(pieces,"port",x+(0 if x<0 else 2),-3,12,GOLD)
		add(pieces,"brick_1x3",x+(0 if x<0 else 2),0,12,ROYAL)
		add(pieces,"rail_2x3",x+(1 if x<0 else 0),-3,15,FRAME)
		add(pieces,"tile_1x3",x+(0 if x<0 else 2),0,15,IVORY)
		add(pieces,"slope_2x3",x+(1 if x<0 else 0),0,15,IVORY)
	for x in [-3,-1,1]:
		add(pieces,"cargo",x,-6,12,ROYAL if x==-1 else IVORY)
	# Roof rack with observation bar and red radio aerial.
	add(pieces,"plate_4x6",-3,-3,19,GOLD,1)
	add(pieces,"scanner",-2,0,20,"8efcff")
	add(pieces,"badge",-1,-2,20,ROYAL)
	add(pieces,"rail_1x3",-3,-3,20,FRAME)
	add(pieces,"rail_1x3",2,-3,20,FRAME)
	add(pieces,"beacon",2,0,20,ORANGE)
	add(pieces,"antenna",-4,-4,15,ORANGE)
	return pieces

static func _buggy() -> Array:
	var a := []
	for x in [-4,2]:
		for z in [-4,0]:
			add(a,"wheel",x,z,0,"fcf9f0")
	add(a,"plate_4x8",-2,-4,2,"273342")
	add(a,"motor",-2,-4,3,"ff5631")
	add(a,"motor",0,-4,3,"ff5631")
	add(a,"battery",-2,0,3,"ff5631")
	add(a,"plate_4x8",-2,-4,8,"273342")
	add(a,"plate_4x8",-2,-4,9,"ff5631")
	add(a,"controller",-2,-3,10,"485e72",2)
	add(a,"plate_4x4",-2,-1,10,"fcf9f0")
	add(a,"plate_1x4",-2,3,10,"fcf9f0",1)
	add(a,"brick_1x4",-2,-4,10,"273342",1)
	add(a,"tile_1x6",-3,-4,13,"ff5631",1)
	for x in [-2,0]:
		add(a,"slope_2x4",x,-1,11,"34c1df")
	add(a,"light",-2,3,11,"fff299")
	add(a,"light",1,3,11,"fff299")
	add(a,"vent",-1,3,11,"273342")
	add(a,"scanner",-2,-2,15,"fff299")
	add(a,"beacon",1,-3,15,"38ceef")
	return a

static func _castle() -> Array:
	var a := []
	add(a,"plate_8x12",-6,-4,0,"44815c",1)
	add(a,"plate_6x10",-5,-3,1,"9eb9ce",1)
	for x in [-5,2]:
		for j in 5:
			add(a,"brick_3x3",x,-1,2+j*3,"dce9ef" if j%2==0 else "b0c3d4")
		add(a,"plate_4x4",-6 if x<0 else 2,-2,17,"697e9a")
		for xo in [0,2]:
			for zo in [-1,1]:
				add(a,"brick_1x1",x+xo,zo,18,"f2f7fb")
		add(a,"flag",x,0,18,"eb4435" if x<0 else "2854e3")
	add(a,"door_4",-2,1,2,"c27936")
	add(a,"brick_2x4",-2,0,14,"cee1fa",1)
	add(a,"plate_2x4",-2,0,17,"537088",1)
	for x in [-2,1]:
		add(a,"brick_1x1",x,1,18,"e9f5ff")
	return a

# Exposed 8-tooth input between two 16-tooth outputs. Both axles on each
# side spin in the same direction at half the motor speed.
static func _gear_car() -> Array:
	var a := []
	const BODY := "13b99e"
	const FRAME := "293e59"
	const IVORY := "f5faff"
	const GEAR := "ff9e1a"
	add(a,"plate_4x10",-2,-5,2,FRAME)
	add(a,"controller",-2,-5,3,FRAME,2)
	add(a,"motor",-2,-3,3,BODY)
	add(a,"motor",0,-3,3,BODY)
	add(a,"battery",-2,1,3,FRAME)
	add(a,"plate_4x10",-2,-5,8,BODY)
	for x in [-3,2]:
		add(a,"gear_8",x,-2,3,"ff4932")
		for z in [-6,0]:
			add(a,"gear_16",x,z,0,GEAR)
			add(a,"wheel",-5 if x<0 else 3,z,0,"e5f5fb")
	add(a,"plate_4x10",-2,-5,9,IVORY)
	add(a,"plate_4x6",-2,-4,10,BODY)
	add(a,"scanner",-2,4,10,"ffe77b")
	add(a,"vent",-2,4,12,FRAME)
	add(a,"vent",0,4,12,FRAME)
	add(a,"tile_1x4",-2,4,14,BODY,1)
	add(a,"rail_1x4",-2,-5,10,FRAME,1)
	for x in [-2,0]:
		add(a,"brick_2x2",x,2,10,BODY)
		add(a,"plate_2x2",x,2,13,BODY)
		add(a,"slope_2x2",x,2,14,BODY)
		add(a,"brick_2x3",x,-1,11,FRAME)
		add(a,"slope_2x3",x,-1,14,"28c8ed")
		add(a,"cargo",x,-4,11,GEAR)
	add(a,"plate_1x4",-2,-1,17,IVORY,1)
	add(a,"sensor",-1,-1,18,"84eaff")
	add(a,"beacon",-2,-1,18,"ff4d2c")
	return a

static func presets() -> Dictionary:
	var kits := {"极地探险车":starter(),"闪电越野车":_buggy(),"双塔城门":_castle(),"齿轮实验车":_gear_car()}
	kits.merge(Kits.presets())
	return kits

extends RefCounted
## These are ordinary workshop pieces. Each kit owns a fresh list so painting,
## rotating or pulling one apart never changes the next copy.
const RED := "f32f24"
const SNOW := "f7fbff"
const FRAME := "29394e"
const METAL := "a0b9ce"
const BLUE := "195bde"
const SKY := "39cdee"
const GOLD := "ffb317"
const ORANGE := "ff6919"
var parts := []

static func presets() -> Dictionary:
	return {
		"云梯消防车":new()._fire_engine(),
		"矿山运载车":new()._hauler(),
		"青蛙迷你车":new()._frog(),
		"雪豹推土机":new()._plow(),
		"星际探测车":new()._rover(),
		"海角灯塔":new()._lighthouse(),
		"松林小屋":new()._cottage(),
		"飞翼滑翔机":new()._glider()
	}

func _put(kind:String,x:int,z:int,y:int,color:String,r:=0) -> void:
	parts.append({"kind":kind,"x":x,"z":z,"y":y,"r":r,"c":color})

func _fire_engine() -> Array:
	# Each wheel has its own motor, fed by a common battery under the ladder.
	for z in [-8,-3,4]:
		for x in [-4,2]:
			_put("wheel",x,z,0,SNOW)
			_put("motor",-2 if x<0 else 0,z,3,RED)
	for x in [-4,3]:
		_put("port",x,1,6,RED)
		_put("plate_1x3",x,1,9,METAL)
		_put("plate_1x3",x,1,10,FRAME)
	_put("plate_4x16",-2,-8,2,FRAME)
	_put("plate_4x16",-2,-8,8,RED)
	_put("battery",-2,-6,9,RED)
	_put("controller",-2,-8,9,FRAME,2)
	_put("brick_4x4",-2,-2,9,RED)
	_put("brick_4x6",-2,2,9,RED)
	for x in [-4,2]:
		_put("plate_2x16",x,-8,11,RED)
		_put("brick_2x10",x,-8,12,RED)
		_put("plate_2x10",x,-8,15,SNOW)
		_put("rail_2x6",x,-8,16,METAL)
		_put("cargo",x,-1,16,RED)
		_put("light",x,8,10,GOLD)
		_put("light",x+1,8,10,SNOW)
	for x in [-4,3]:
		_put("brick_1x6",x,2,12,RED)
		_put("plate_1x6",x,2,15,SNOW)
		_put("brick_1x6",x,2,16,RED)
	_put("plate_1x8",-4,8,9,METAL,1)
	for x in [-2,0]: _put("vent",x,8,10,METAL)
	_put("canopy",-3,2,12,SKY)
	_put("plate_4x8",-4,2,19,RED,1)
	_put("scanner",-2,5,20,SNOW)
	for x in [-4,-3,2,3]: _put("beacon",x,5,20,RED if x<0 else BLUE)
	_put("round_4",-2,-6,14,METAL)
	_put("round_4",-2,-6,17,FRAME)
	for j in 2:
		var y := 20+j*3
		var z := -8+j*2
		for x in [-2,1]:
			_put("beam_1x12",x,z,y,METAL if j==0 else SNOW)
		for i in 6: _put("plate_1x2",-1,z+2*i,y+1,SNOW,1)
	return parts

func _hauler() -> Array:
	for z in [-9,3]:
		for x in [-5,2]: _put("wheel_large",x,z,0,GOLD)
		for x in [-2,0]: _put("motor",x,z,6,GOLD)
	_put("battery",-2,-3,6,FRAME)
	_put("controller",-2,1,6,FRAME)
	for x in [-2,0]:
		_put("plate_2x16",x,-8,5,FRAME)
		_put("plate_2x16",x,-8,11,FRAME)
	_put("brick_4x16",-2,-8,12,FRAME)
	_put("plate_4x16",-2,-8,15,GOLD)
	_put("plate_4x16",-2,-8,16,GOLD)
	# Cab to one side of the engine block and a recessed, open cargo bed.
	for x in [-4,2]:
		_put("brick_2x6",x,-3,8,FRAME)
		_put("plate_2x6",x,-3,11,METAL)
		_put("brick_2x6",x,-3,12,FRAME)
		_put("plate_2x6",x,-3,15,METAL)
		_put("plate_2x6",x,-3,16,FRAME)
	_put("plate_8x10",-5,2,17,GOLD,1)
	_put("canopy",-5,2,18,SKY)
	_put("plate_4x6",-5,2,25,GOLD,1)
	_put("beacon",-5,3,26,ORANGE)
	_put("scanner",-4,5,26,SNOW)
	_put("brick_4x6",1,2,18,FRAME)
	_put("slope_4x4",1,4,21,GOLD)
	_put("rail_2x4",1,2,21,METAL,1)
	for x in [-5,3]:
		_put("slope_2x2",x,8,18,GOLD)
		_put("light",x,8,21,SNOW)
		_put("light",x+1,8,21,SNOW)
	_put("brick_2x6",-3,8,18,GOLD,1)
	for x in [-3,-1,1]: _put("vent",x,9,21,METAL)
	_put("plate_12x12",-6,-10,17,GOLD)
	for y in [18,21]:
		for x in [-6,5]: _put("brick_1x12",x,-10,y,GOLD)
		for z in [-10,1]: _put("brick_1x10",-5,z,y,GOLD,1)
	for x in [-6,5]: _put("tile_1x12",x,-10,24,ORANGE)
	for x in [-4,-2,0,2]:
		for z in [-8,-5,-2]: _put("cargo",x,z,18,METAL if (x+z)%3 else BLUE)
	for x in [-2,0]:
		for z in [-7,-4]: _put("cargo",x,z,21,ORANGE)
	return parts

func _frog() -> Array:
	const LIME := "96de22"
	const LEAF := "0ba65a"
	# A short rear-wheel-drive buggy with free-rolling front wheels.
	for x in [-3,2]:
		for z in [-3,1]: _put("wheel_small",x,z,0,GOLD)
	for x in [-2,0]: _put("motor",x,-4,1,LEAF)
	_put("battery",-2,0,1,LEAF)
	_put("plate_6x8",-3,-4,6,LEAF)
	_put("plate_6x8",-3,-4,7,LIME)
	for x in [-3,1]:
		_put("round_2",x,0,8,SNOW)
		_put("light",-2 if x<0 else 1,1,11,SKY)
		_put("round_1",-3 if x<0 else 2,1,11,LIME)
		_put("slope_2x2",x,2,8,LIME)
		_put("slope_2x3",x,-3,8,LIME,2)
	_put("plate_2x4",-1,0,8,FRAME)
	_put("plate_1x2",-1,0,9,"ff6272",1)
	_put("tile_2x3",-1,1,9,"ff6272")
	_put("slope_2x3",-1,-2,10,SKY)
	_put("plate_2x2",-1,-2,8,LEAF)
	_put("plate_2x2",-1,-2,9,LEAF)
	_put("plate_1x6",-3,-4,8,LEAF,1)
	_put("tile_1x6",-3,-4,9,GOLD,1)
	return parts

# A narrow shared crawler chassis. Both tread slots touch the outer motor
# faces, leaving the middle of the deck free to support interchangeable tops.
func _crawler(body:String,hub:String) -> void:
	for x in [-5,3]: _put("track",x,-7,0,hub)
	_put("plate_6x12",-3,-6,2,FRAME)
	for x in [-3,1]: _put("motor",x,0,3,body)
	_put("battery",-2,-4,3,body)
	_put("controller",-2,-6,3,FRAME,2)
	_put("plate_6x12",-3,-6,8,FRAME)
	_put("plate_6x12",-3,-6,9,body)
	_put("plate_10x12",-5,-6,10,body)

func _plow() -> Array:
	_crawler(ORANGE,SNOW)
	_put("canopy",-3,-5,11,SKY)
	_put("plate_4x6",-3,-5,18,SNOW,1)
	_put("scanner",-2,-2,19,SNOW)
	_put("beacon",2,-4,19,ORANGE)
	_put("brick_4x6",-3,1,11,ORANGE,1)
	_put("rail_2x6",-3,1,14,FRAME,1)
	for x in [-3,-1,1]: _put("slope_2x2",x,3,14,SNOW)
	for x in [-5,3]:
		_put("brick_2x6",x,-5,11,SNOW)
		_put("port",x,-5,14,FRAME)
		_put("stripe",x,1,11,ORANGE)
		_put("beam_1x5",-5 if x<0 else 4,4,11,ORANGE)
		_put("beam_1x2",-5 if x<0 else 4,7,8,FRAME)
	# Scoop has clearance above the track contact patch on the ground.
	_put("brick_1x14",-7,9,8,ORANGE,1)
	_put("brick_1x14",-7,9,5,SNOW,1)
	_put("brick_2x14",-7,9,2,ORANGE,1)
	_put("plate_1x14",-7,9,11,FRAME,1)
	for x in [-7,6]: _put("brick_1x2",x,10,5,ORANGE)
	for x in range(-6,6,2): _put("slope_2x2",x,10,5,METAL)
	return parts

func _rover() -> Array:
	const VIOLET := "733cd3"
	_crawler(SNOW,VIOLET)
	for x in [-5,2]:
		_put("brick_3x8",x,-5,11,VIOLET)
		_put("plate_4x8",x-1 if x<0 else x,-5,14,METAL)
		for j in 4:
			_put("rail_2x4",x-1 if x<0 else x,-5+j*2,15,BLUE,1)
	for x in [-4,2]:
		_put("servo",x,3,11,GOLD)
		_put("beam_1x6",-4 if x<0 else 3,5,12,SNOW)
		_put("sensor",x,10,10,SKY)
		_put("light",-4 if x<0 else 3,10,15,GOLD)
	_put("brick_4x10",-2,-5,11,SNOW)
	_put("round_4",-2,-5,14,VIOLET)
	_put("round_2",-1,-4,17,FRAME)
	_put("dish_6",-3,-6,20,SNOW)
	_put("dish_4",-2,-5,21,SKY)
	_put("cone_2",-1,-4,22,METAL)
	_put("antenna",-1,-4,25,GOLD)
	_put("brick_4x4",-2,1,14,VIOLET)
	_put("round_2",-1,2,17,FRAME)
	_put("brick_2x4",-2,2,20,SNOW,1)
	_put("sensor",-1,4,20,SKY)
	_put("tile_2x4",-2,2,23,GOLD,1)
	return parts

func _lighthouse() -> Array:
	_put("plate_12x12",-6,-6,0,"21bdd3")
	_put("plate_10x10",-5,-5,1,"f6ce77")
	_put("round_8",-4,-4,2,METAL)
	for j in 10:
		_put("round_6",-3,-3,5+3*j,SNOW if j%4<2 else RED)
	_put("door_2",-1,3,5,BLUE)
	_put("plate_1x2",-1,3,17,BLUE,1)
	_put("plate_8x8",-4,-4,35,FRAME)
	for x in [-4,3]: _put("fence_6",x,-3,36,SNOW,1)
	for z in [-4,3]:
		_put("fence_6",-3,z,36,SNOW)
		for x in [-4,3]: _put("round_1",x,z,36,RED)
	_put("round_4",-2,-2,36,RED)
	_put("round_4",-2,-2,39,"fff265")
	_put("round_4",-2,-2,42,"ffd02c")
	for x in [-3,2]:
		for z in [-3,2]:
			for y in [36,39,42]: _put("brick_1x1",x,z,y,FRAME)
	_put("plate_6x6",-3,-3,45,FRAME)
	_put("dish_6",-3,-3,46,RED)
	_put("round_4",-2,-2,47,RED)
	_put("cone_4",-2,-2,50,RED)
	_put("antenna",0,0,53,GOLD)
	for x in [-5,3]:
		_put("wedge_2x2",x,4,2,METAL)
	return parts

func _cottage() -> Array:
	const TIMBER := "994022"
	const PINE := "09895b"
	const CREAM := "ffca75"
	_put("plate_12x16",-8,-6,0,"62bf50",1)
	_put("tree",-8,-5,1,PINE)
	_put("tree",-8,-1,1,"22ad52")
	_put("plate_8x10",-3,-5,1,TIMBER,1)
	_put("door_2",1,2,2,TIMBER)
	for y in [2,5,8,11]:
		if y in [2,11]: _put("brick_1x10",-3,-5,y,CREAM,1)
		else:
			for x in [-3,4]: _put("brick_1x3",x,-5,y,CREAM,1)
			if y==5: _put("window_4",0,-5,y,SNOW,2)
		for x in [-3,6]:
			if y in [2,11]: _put("brick_1x6",x,-4,y,CREAM)
			else:
				for z in [-4,1]: _put("brick_1x1",x,z,y,CREAM)
				if y==5: _put("window_4",x,-3,y,SNOW,1)
			_put("brick_1x1",x,2,y,TIMBER)
		for x in [-2,3]:
			if y<8: _put("brick_1x3",x,2,y,CREAM,1)
			if y==8: _put("window_3",x,2,y,SNOW)
	_put("plate_8x12",-4,-5,14,TIMBER,1)
	# Two stepped roof slopes share a ridge, with a chimney at the back.
	for j in 2:
		var z := -6+j*2
		var y := 15+j*3
		for x in [-4,-1,2,5]:
			_put("slope_3x3",x,z,y,PINE,2)
			_put("slope_3x3",x,1-j*2,y,PINE)
	for x in [-3,6]:
		_put("brick_1x4",x,-3,15,TIMBER)
	_put("plate_2x12",-4,-2,21,PINE,1)
	_put("plate_2x12",-4,-2,22,"3eb375",1)
	for y in [23,26]: _put("brick_2x2",4,-2,y,"d65d37")
	_put("plate_2x2",4,-2,29,FRAME)
	for z in [3,4,5]: _put("tile_1x2",1,z,1,"e2d1a3",1)
	for x in [-4,3]: _put("fence_5",x,5,1,SNOW)
	for x in [-2,-1,4,5]:
		_put("round_1",x,4,1,PINE)
		_put("dish_1",x,4,4,GOLD if x%2 else RED)
	return parts

func _glider() -> Array:
	_put("plate_4x16",-2,-8,0,FRAME)
	_put("plate_4x16",-2,-8,1,BLUE)
	_put("brick_4x16",-2,-8,2,SNOW)
	_put("plate_4x16",-2,-8,5,SNOW)
	_put("canopy",-3,0,6,SKY)
	for x in [-2,0]:
		_put("slope_2x4",x,6,6,ORANGE)
		_put("slope_2x2",x,-4,6,BLUE,2)
	_put("brick_2x4",-2,-2,6,BLUE,1)
	_put("badge",-1,-2,9,ORANGE)
	# Long wings with stepped leading edges and orange tip markers.
	for side in [-1,1]:
		_put("plate_2x12",2 if side>0 else -14,-2,3,BLUE,1)
		for j in 3:
			var x := 2+4*j if side>0 else -6-4*j
			var z := -2-j
			_put("plate_4x6",x,z,4,SNOW)
			_put("tile_1x4",x,z+5,5,ORANGE,1)
			_put("plate_4x4",x,z+1,5,BLUE if j==1 else SNOW)
			if j==1: _put("badge",x+1,z+2,6,ORANGE)
		var tip := 14 if side>0 else -15
		_put("brick_1x6",tip,-4,4,ORANGE)
		_put("slope_1x6",tip,-4,7,ORANGE)
		_put("plate_3x5",2 if side>0 else -7,-9,5,BLUE,1)
		_put("tile_1x5",2 if side>0 else -7,-7,6,ORANGE,1)
	_put("brick_2x4",-1,-8,6,BLUE)
	_put("slope_2x4",-1,-8,9,BLUE)
	_put("slope_2x2",-1,-8,12,ORANGE)
	return parts

extends RefCounted
## Full-size battlefields. Road junctions line up with the route planner's
## northern and southern waypoints. Buildings keep their actual footprints.
const Sim = preload("res://core/simulation/world_sim.gd")
const N := Sim.DEFAULT_FIELD
const C := N >> 1
const FLANK := N >> 3
# Each landscape keeps its own forest pattern. Leave paths to every
# clearing, including the corners, for squads sent to a rally point.
const SEEDS := [8473, 8516, 8469, 8476, 8471, 8526]

static func build(board: Dictionary, index: int):
	board.marks = [C*N+6, C*N+58, C*N+C]
	var defense: bool = board.mode == Sim.Modes.Id.DEFENSE
	var turn := 11 if defense else 16
	var rng := RandomNumberGenerator.new()
	rng.seed = SEEDS[index]
	for z in N:
		var d := absi(z-C)
		for x in N:
			var r := rng.randf()
			var bank := mini(x, N-x)
			var tile := 1
			# Both keeps, launch areas and the approaches to the outer roads
			# are level. The river battles converge closer to the gate.
			if d <= FLANK and bank >= 4 and bank <= turn:
				tile = 2 if index == 4 else 1
				if d == 0 or bank == turn or (d == FLANK and bank >= 9): tile = 3
			else:
				match index:
					0: tile = _pass(x, z, r)
					1: tile = _farmland(x, z, r)
					2: tile = _river(x, z, r)
					3: tile = _summit(x, z, r)
					4: tile = _spring(x, z, r)
					5: tile = _marsh(x, z, r)
			board.tiles[z*N+x] = tile
	board.scenery = _outposts(index)

# Jingxing. A river bends behind the western gate. Cross the scree in the
# gorge, climb either ridge, or muster at the outer watch posts.
static func _pass(x: int, z: int, r: float) -> int:
	var d := absi(z-C)
	var dx := absi(x-C)
	var bank := 2.0 + maxf(0, d-8)*.38 + sin(z*.38)
	if x < bank: return 0
	if x < bank+1: return 2
	var ridge := clampi(mini((16-dx)/2, (d-2)/2), 0, 3)
	if d <= 9:
		if d == 0: return Sim.GRAVEL if dx in [6,7,8,9] else 3
		if dx == 0 and d in [4,5]: return ridge*20+Sim.GRAVEL
		if d == FLANK or (dx == 0 and d < FLANK): return ridge*20+3
		if d in [3,4] and dx in [4,5,6,7,8,10,11,12]:
			return ridge*20+(9 if dx in [4,8,12] else 10)
		return ridge*20+(Sim.GRAVEL if d <= 2 else 1)
	var peak := minf(Vector2(x-28,z-8).length(), Vector2(x-42,z-54).length())
	var h := maxi(ridge, clampi(floori(6.3-peak*.47), 0, 5))
	if (dx == 16 and d <= 17) or (d == 17 and dx <= 16): return h*20+3
	if h >= 4: return h*20+(9 if r < .15 else Sim.GRAVEL)
	if r < .11 and dx > 4: return h*20+8
	return h*20+(7 if r > .94 else 1)

# Guandu. Two canals, three crossings on the supply front, and two more
# roads joining the granaries behind the fields.
static func _farmland(x: int, z: int, r: float) -> int:
	var d := absi(z-C)
	var dx := absi(x-C)
	if dx in [10,11]:
		if d in [FLANK,18]: return 6
		return Sim.SHALLOW if d <= 1 else 0
	if dx == 0 and d in [4,5]: return Sim.GRAVEL
	if d in [0,FLANK,18] or (dx in [0,16,24] and d <= 25): return 3
	if d < FLANK:
		if d == 3 and dx in [4,5,6,7]: return 10
		if d == 1 and dx > 8: return 5
		if d == 6 and dx in [4,6]: return 7
		return 1
	if d == 25: return 0
	if d == 9 or (dx in [5,15,23] and d < 25): return 7 if r < .21 else 1
	if d == 26: return 1
	if dx >= 29 or d >= 29: return 8 if r < .16 else 1
	if d in [16,20] or dx in [2,8,13,21,26]: return 1
	return 5 if (dx + (d/6)) % 4 == 0 else 2

# Chibi. A chain of fortified islets breaks the three floating bridges
# into separate spans. Watch posts and bays leave room for tower batteries.
static func _river(x: int, z: int, r: float) -> int:
	var d := absi(z-C)
	var dx := absi(x-C)
	var channel := mini(d, absi(d-FLANK))
	if dx <= 20 and d <= 11:
		var island := dx + channel <= 3 or (absi(dx-14) + channel <= 2)
		if channel == 0: return 3 if island or dx == 20 else 6
		if channel == 1 and not island: return 6
		if island: return 1
		return 0
	var cliff := dx - 19.8 - maxf(0, d-11)*.25 + sin(z*.34+x*.15)*1.5
	if cliff < 0: return 0
	if cliff < 1.4: return 2
	var h := clampi(floori(minf(cliff-3, d-13)*.5), 0, 4)
	if dx == 26 and d < 22: return h*20+3
	if d >= 12 and r < .13: return h*20+8
	return h*20+(5 if h >= 2 else 1)

# Dingjun. The steep northern road climbs an extra step. The southern
# route crosses a lower saddle, with another path around the mountain lake.
static func _summit(x: int, z: int, r: float) -> int:
	var d := absi(z-C)
	var dx := absi(x-C)
	var h := clampi((16-dx)/3, 0, 4)
	if z <= C-5 and dx <= 9: h += 1
	if z >= C+5 and dx <= 10: h -= 1
	if d <= 10:
		if d == 0: return h*20+(Sim.GRAVEL if dx in [7,8,9] else 3)
		if dx == 0 and d in [4,5]: return h*20+Sim.GRAVEL
		if d == FLANK or (dx == 0 and d < FLANK): return h*20+3
		if d == 3 and dx in [6,7,8,10,12]: return h*20+(10 if dx in [7,10] else 9)
		return h*20+(Sim.GRAVEL if h >= 3 else 1)
	var lake := Vector2((x-30)*.62, z-53).length()
	if lake < 5.5: return 0
	if lake < 6.8: return 2
	var peak := minf(Vector2(x-23,z-9).length(), Vector2(x-46,z-11).length())
	h = maxi(maxi(0,h-(d-10)/2), clampi(floori(6.1-peak*.48),0,5))
	if (dx == 16 and d <= 14) or (d == 14 and dx <= 16): return h*20+3
	if h >= 4: return h*20+(9 if r < .12 else 4)
	return h*20+(8 if r < .10 else (7 if r < .16 else 1))

# Jieting. A high spring in the north feeds two downward channels and a
# broad reservoir. Use the short, wet crossing or either raised causeway.
static func _spring(x: int, z: int, r: float) -> int:
	var dx := absi(x-C)
	var dy := z-C
	var pool := Vector2((x-C)*.74,dy-7).length()
	var stream := dx >= 8 and dx <= 10 and dy >= -14 and dy <= 5
	if dx <= 2 and absi(dy) <= 1: return 3 if dy == 0 else 1
	if dy == 0 and dx <= 16: return Sim.SHALLOW if stream else 3
	if absi(dy) == FLANK and dx <= 16: return 6 if stream or pool < 7.5 else 3
	if dx == 0 and absi(dy) < FLANK: return 6 if dy >= 2 else 3
	if stream or pool < 7.5 or (dy in [-14,-13] and dx <= 10): return 0
	if pool < 9: return 7 if r < .12 else 1
	if dy >= -10 and dy < 0 and dx < 16: return 5 if dy == -1 else 2
	var hill := minf(Vector2((x-30)*.58,z-6).length(), Vector2(x-49,z-53).length())
	var h := clampi(floori(6-hill*.5), 0, 5)
	if (dx == 16 and dy >= -18 and dy < -8) or (dy == -18 and dx <= 16): return h*20+3
	if h >= 3 and r < .12: return h*20+9
	return h*20+(5 if h in [1,4] else 2)

# Fei River. The northern bridge swings upstream around the west channel.
# The southern one makes the opposite bend. Marsh separates the three paths.
static func _marsh(x: int, z: int, r: float) -> int:
	var d := absi(z-C)
	var dx := absi(x-C)
	if dx <= 20 and d <= 13:
		if d == 0: return Sim.SHALLOW if dx in [6,7,8,9] else 3
		if d == 1 and dx < 4: return 1
		var u := x if z < C else N-x
		if d == 12 and u >= 16 and u <= 28: return 6 if u >= 18 and u <= 26 else 3
		if d >= FLANK and d <= 12 and u in [16,28]: return 3
		if d == FLANK and (u <= 16 or u >= 28): return Sim.SHALLOW if u in [39,40,41] else 3
		if (d >= 3 and d <= 5 and dx < 18) or (u >= 18 and u <= 26) or (u >= 39 and u <= 41): return 0
		if d in [2,6] and dx < 18: return 0
		return 5 if r < .26 else 1
	var bank := absf(x-C-sin((z-C)*.27)*4.1)
	if bank < 9.5: return 0
	if bank < 12: return Sim.SHALLOW
	if bank < 14: return 5
	if d > 10 and cos(x*.41)+sin(z*.37)>0 and r < .21: return 8
	return 7 if r < .09 else 1

static func _outposts(index: int) -> Array:
	var camps := [
		[["tower",19,18,0],["tower",43,44,1],["tent",10,44,0],["tent",52,18,1],
		["tower",25,11,0],["tower",38,51,1],["tent",13,21,0],["tent",49,42,1],
		["banner",19,23,0],["banner",45,41,1],["banner",26,34,0],["banner",38,30,1]],
		[["tower",12,19,0],["tower",51,43,1],["tent",9,43,0],["tent",54,19,1],
		["granary",25,17,0],["granary",37,17,1],["granary",25,45,0],["granary",37,45,1],
		["granary",17,11,0],["granary",46,52,1],["banner",20,26,0],["banner",44,38,1]],
		[["tower",7,19,0],["tower",55,43,1],["tent",5,44,0],["tent",57,18,1],
		["banner",31,22,0],["banner",33,42,1],["banner",18,30,0],["banner",46,34,1],
		["junk",20,12,0],["junk",26,18,0],["junk",37,10,1],["junk",43,16,1],
		["junk",17,47,0],["junk",24,54,0],["junk",30,48,0],["junk",41,52,1],["junk",48,45,1]],
		[["tower",20,19,0],["tower",42,19,1],["tent",11,43,0],["tent",50,44,1],
		["tower",14,12,0],["tower",48,11,1],["banner",25,30,0],["banner",39,30,1],
		["banner",27,34,0],["banner",37,34,1],["tent",13,52,0],["tent",49,55,1]],
		[["tower",11,17,0],["tower",51,17,1],["tent",12,45,0],["tent",51,48,1],
		["granary",4,19,0],["granary",58,19,1],["tent",17,9,0],["tent",45,9,1],
		["banner",19,26,0],["banner",45,42,1],["banner",29,22,0],["banner",35,22,1]],
		[["tower",8,19,0],["tower",54,43,1],["tent",5,44,0],["tent",57,18,1],
		["tent",8,16,0],["tent",52,46,1],["banner",14,37,0],["banner",50,27,1],
		["junk",28,10,0],["junk",35,16,1],["junk",30,49,0],["junk",34,55,1]]
	]
	return camps[index]

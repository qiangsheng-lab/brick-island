extends RefCounted
## One local round. Only view() is public to the seeker. No secret goes into a save.

const WIDTH := 4
const HEIGHT := 3
const CELLS := WIDTH * HEIGHT
const CATS := 3
const SEARCHES := 7
const MOVE_TURN := 4

var _spots := []
var _move := {}
var _moved := false
var _opened := []
var _listen_row: Variant = null
var _status := "idle"

static func neighbors(i:int) -> Array:
	var cells := []
	if i < 0 or i >= CELLS: return cells
	if i >= WIDTH: cells.append(i-WIDTH)
	if i % WIDTH > 0: cells.append(i-1)
	if i % WIDTH < WIDTH-1: cells.append(i+1)
	if i < CELLS-WIDTH: cells.append(i+WIDTH)
	return cells

static func _row(i:int) -> int:
	return floori(float(i)/WIDTH)

static func _random(rng:Callable) -> float:
	return rng.call() if rng.is_valid() else randf()

static func _index(size:int, rng:Callable) -> int:
	# Godot's randf() can return 1.0.
	return clampi(floori(_random(rng)*size),0,size-1)

static func random_plan(rng:Callable=Callable()) -> Dictionary:
	var free := range(CELLS)
	var spots := []
	for cat in CATS:
		spots.append(free.pop_at(_index(free.size(),rng)))
	var routes := []
	for cat in CATS:
		for cell in neighbors(spots[cat]):
			if cell in free: routes.append({"cat":cat,"to":cell})
	var move: Variant = null
	if not routes.is_empty() and _random(rng)<0.8:
		move=routes[_index(routes.size(),rng)]
	return {"spots":spots,"move":move}

static func _valid_index(i:Variant, limit:int) -> bool:
	return typeof(i) in [TYPE_INT,TYPE_FLOAT] and i>=0 and i<limit and i==int(i)

func start(plan:Dictionary) -> bool:
	# Validate before replacing a round. Copy only the fields used by the game.
	if not plan.get("spots") is Array or plan.spots.size()!=CATS: return false
	var spots := []
	for i in plan.spots:
		if not _valid_index(i,CELLS) or int(i) in spots: return false
		spots.append(int(i))
	var move := {}
	var instruction: Variant = plan.get("move")
	if instruction!=null:
		if not instruction is Dictionary: return false
		if not _valid_index(instruction.get("cat"),CATS) or not _valid_index(instruction.get("to"),CELLS):
			return false
		var cat := int(instruction.cat)
		var target := int(instruction.to)
		if target in spots or target not in neighbors(spots[cat]): return false
		move={"cat":cat,"to":target}
	_spots=spots
	_move=move
	_moved=false
	_opened.clear()
	_listen_row=null
	_status="playing"
	return true

func search(i:Variant) -> bool:
	if _status!="playing" or not _valid_index(i,CELLS) or int(i) in _opened: return false
	_opened.append(int(i))
	# The fourth search may catch the mover or block its destination.
	if _opened.size()==MOVE_TURN and not _move.is_empty():
		if _spots[_move.cat] not in _opened and _move.to not in _opened:
			_spots[_move.cat]=_move.to
			_moved=true
	if _spots.all(func(cell): return cell in _opened):
		_status="won"
	elif _opened.size()==SEARCHES:
		_status="lost"
	return true

func listen(row:Variant) -> bool:
	if _status!="playing" or _listen_row!=null or not _valid_index(row,HEIGHT): return false
	_listen_row=int(row)
	return true

func view() -> Dictionary:
	var found := []
	var hidden := []
	var audible := 0
	for cell in _spots:
		if cell in _opened:
			found.append(cell)
		else:
			found.append(null)
			hidden.append(cell)
			if _listen_row!=null and _row(cell)==_listen_row: audible+=1
	# Recompute every open tile, even earlier hits, after movement or a catch.
	var clues := []
	clues.resize(CELLS)
	for cell in _opened:
		var nearby := 0
		for other in neighbors(cell):
			if other in hidden: nearby+=1
		clues[cell]=nearby
	return {
		"opened":_opened.duplicate(),"found":found,"clues":clues,
		"listenRow":_listen_row,"listenCount":audible if _listen_row!=null else null,
		"remaining":SEARCHES-_opened.size(),"status":_status
	}

func reveal() -> Dictionary:
	return {"spots":_spots.duplicate(),"move":null if _move.is_empty() else _move.duplicate(),"moved":_moved}

## Keep the robot beatable by remembering only the latest footprint and the
## listening row. This static function cannot access the private round.
static func choose(board:Dictionary, rng:Callable=Callable()) -> int:
	if board.get("status")!="playing": return -1
	var vacant := []
	for cell in CELLS:
		if cell not in board.opened: vacant.append(cell)
	var votes := []
	votes.resize(CELLS)
	votes.fill(0)
	var near := [] if board.opened.is_empty() else neighbors(board.opened.back())
	_count(vacant,0,board.found.count(null),[],board,near,votes)
	var possible := []
	var best := []
	var peak := int(votes.max())
	if peak==0: return -1
	for cell in vacant:
		if votes[cell]>0: possible.append(cell)
		if votes[cell]==peak: best.append(cell)
	var choices := possible if _random(rng)<0.30 else best
	return choices[_index(choices.size(),rng)]

# Enumerate up to 220 placements, one vote per compatible hidden position.
static func _count(vacant:Array, first:int, left:int, selected:Array, board:Dictionary, near:Array, votes:Array):
	if left==0:
		var nearby := 0
		var audible := 0
		for cell in selected:
			if cell in near: nearby+=1
			if board.listenRow!=null and _row(cell)==board.listenRow: audible+=1
		if board.listenRow!=null and audible!=board.listenCount: return
		if not near.is_empty() and nearby!=board.clues[board.opened.back()]: return
		for cell in selected: votes[cell]+=1
		return
	for i in range(first,vacant.size()-left+1):
		selected.append(vacant[i])
		_count(vacant,i+1,left-1,selected,board,near,votes)
		selected.pop_back()

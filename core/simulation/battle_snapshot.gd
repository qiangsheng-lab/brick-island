extends RefCounted
## Freeze maps, team artwork and compiled programs before the simulation starts.
static func capture(board:Dictionary, artwork:Dictionary, rules:Dictionary, analyze:Callable, compile_program:Callable)->Dictionary:
	var s := artwork.duplicate(true)
	s.map=board.duplicate(true)
	s.solid_scenery=true
	s.integrity=1
	s.seed=4729
	s.rules=rules.duplicate(true)
	for side in s.teams:
		var stats:Dictionary=analyze.call(side.parts)
		side.stats={"speed":stats.speed,"grip":stats.grip,"power":stats.power}
		side.rules=compile_program.call(side.program).duplicate(true)
	return s

static func replay(saved:Dictionary)->Dictionary:
	var copy:=saved.duplicate(true)
	# Replays recorded before damage existed keep their original physics.
	if not copy.is_empty() and not copy.has("integrity"):
		copy.integrity=0
	return copy

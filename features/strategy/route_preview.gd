extends RefCounted
## Paused routes use the same terrain and formation planner as execution.
## A later replacement hides that unit's earlier draft until undo. This
## projection deliberately cannot reserve tiles or alter traffic priority.
const S=preload("res://core/strategy/strategy_sim.gd")
var _tick:=-1
var _batch:=[]
var lines:={}
var replaced:={}

func refresh(sim):
	var pending:Array=sim.logbook.pending
	if pending.is_empty():
		_batch.clear()
		lines.clear()
		replaced.clear()
		return
	if sim.ticks==_tick and pending==_batch:return
	_tick=sim.ticks
	_batch=pending.duplicate()
	lines.clear()
	replaced.clear()
	for cmd in pending:
		if cmd.team!=0 or cmd.action not in S.Orders.MOVE:continue
		var planned:=S.Duties.plan(sim,cmd,[])
		if planned.has("error"):continue
		for id in planned:
			if not cmd.append:
				replaced[id]=true
				lines.erase(id)
			if cmd.action not in S.Duties.GROUND:continue
			var u:Dictionary=sim.units[id]
			var prior:Array=lines.get(id,[])
			var at:=S.Traffic.anchor(u)
			if not prior.is_empty():at=prior.back().end
			elif cmd.append and not replaced.has(id):
				at=int(u.dest)
				for job in u.jobs:
					if job.action in S.Duties.GROUND:at=job.target
			var next:int=planned[id]
			var path:Array=sim.grid.path(at,next,u.broad)
			prior.append({"path":path,"end":next,"action":cmd.action})
			lines[id]=prior

# Only send bends to the renderer. Terrain changes in elevation must
# remain vertices too, or the line would visibly cut through a hill.
static func bends(board:Dictionary,road:Array,first:=0)->Array:
	var result:=[]
	for j in range(first,road.size()):
		var id:int=road[j]
		if j!=first and j+1<road.size() and id-road[j-1]==road[j+1]-id:
			var h:=S.y(board.tiles[id])
			if h==S.y(board.tiles[road[j-1]]) and h==S.y(board.tiles[road[j+1]]):continue
		result.append(id)
	return result

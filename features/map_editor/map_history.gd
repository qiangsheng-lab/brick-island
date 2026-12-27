extends RefCounted
## Reconcile map and deployment undo stacks without referencing UI controls.
const Placement = preload("res://core/maps/world_placement.gd")

static func terrain_key(data:Dictionary)->int:
	return hash([data.name,data.n,data.tiles,data.marks,data.weather,data.get("sites",{}),data.get("blueprints",{}),data.get("strategy_pins",[])])

# Undo records are full boards. After an edit on a different page, carry
# only the relevant layer over and stop at a map switch or a blocked cell.
static func reconcile(board:Dictionary, tab:String, stack:Array, state:Dictionary)->Array:
	var valid:=[]
	if stack.is_empty():return valid
	var base:=board.duplicate(true)
	for i in range(stack.size()-1,-1,-1):
		var old:Dictionary=stack[i]
		var entry:Dictionary
		if tab=="map":
			if old.units!=state.units or int(old.mode)!=state.mode:break
			entry=old.duplicate()
			entry.units=base.units
			entry.mode=base.mode
		else:
			if terrain_key(old)!=state.terrain:break
			entry=base.duplicate()
			entry.units=old.units
			entry.mode=old.mode
		var land:=entry.duplicate()
		land.units=[]
		var blocked:=false
		for unit in entry.units:
			var id:=int(unit[2])
			if id<0 or id>=land.tiles.size() or not Placement.deployment_error(land,id,int(unit[0]),int(unit[1])).is_empty():
				blocked=true
				break
		if blocked:break
		valid.push_front(entry)
	return valid

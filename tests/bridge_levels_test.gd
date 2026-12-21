extends SceneTree
const Levels=preload("res://features/bridge/bridge_levels.gd")
const Rules=preload("res://features/bridge/bridge_rules.gd")
const EXTRA={
	"id":4,"title":"双墩浅滩","n":5,"piers":[2,3],"budget":9,"par":7,
	"target":5,"anchors":[],"tip":"在浅滩上立起两座桥墩，最长一段桥面只剩两格。"
}
var errors:=0

func check(ok:bool,message:String):
	if not ok:
		errors+=1
		push_error("Bridge catalogue: "+message)

func _initialize():
	var levels:=Rules.levels()
	if levels.size()<4:
		check(false,"missing original levels")
		quit(1)
		return
	# These keys and slot layouts are embedded in existing notebooks.
	var legacy:=[
		["溪谷第一桥",4,[2],7,5,5,[]],
		["无墩小河",6,[],17,13,4,[1,4]],
		["双墩货运",8,[2,6],22,17,10,[2,5]],
		["峡谷长桥",8,[],27,23,6,[0,2,5,7]]
	]
	for i in legacy.size():
		var lv:Dictionary=levels[i]
		check(lv.id==i and [lv.title,lv.n,lv.piers,lv.budget,lv.par,lv.target,lv.anchors]==legacy[i],"legacy level %d"%i)
	var entries:=levels.slice(0,4)
	entries.push_front(EXTRA)
	var catalog:={"version":1,"levels":entries}
	var expanded:=Levels.decode(JSON.stringify(catalog))
	check(expanded.size()==5 and expanded.slice(0,4)==levels.slice(0,4),"slot IDs survive reordered data")
	if expanded.size()==5:
		var extra:Dictionary=expanded[4]
		var parts:=Rules.solution(extra)
		check(parts==[0,1,2,3,4,19,20],"new span uses the declared supports")
		check(Rules.scan(extra,parts,extra.target).ok and not Rules.scan(extra,range(extra.n),extra.target).ok,"extra challenge is solvable")
	for bad in ["{","null","[]","{}",'{"version":1,"levels":{}}',JSON.stringify({"version":2,"levels":entries})]:
		check(Levels.decode(bad).is_empty(),"bad document")
	for change in [
		{"id":1},{"id":5},{"id":-1},{"title":""},{"title":"two\nlines"},{"tip":false},
		{"n":"5"},{"n":4.5},{"n":13},{"piers":[0,2]},{"piers":[3,2]},{"piers":[3,3]},
		{"anchors":null},{"anchors":[2]},{"anchors":[0,5]},{"par":8},{"budget":6},
		{"budget":1000},{"target":true},{"target":40},{"script":"unsupported"}
	]:
		entries[0]=EXTRA.merged(change,true)
		check(Levels.decode(JSON.stringify(catalog)).is_empty(),"reject "+str(change))
	levels[0].piers.clear()
	check(Rules.levels()[0].piers==[2],"callers cannot change the catalogue")
	print("Bridge catalogue: ",errors," failures")
	quit(1 if errors else 0)

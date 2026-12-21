extends SceneTree

const Rules=preload("res://features/hide_seek/seek_rules.gd")
var checks:=0
var errors:=0
var _state:=111490

func _initialize():
	_board()
	_copies_and_cost()
	_moving_clues()
	_outcomes()
	_robot_evidence()
	_simulate()
	print("Hide-and-seek: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func check(ok:bool, description:String):
	checks+=1
	if not ok:
		push_error(description)
		errors+=1

func _plan()->Dictionary:
	return {"spots":[0,6,9],"move":{"cat":0,"to":4}}

func _played(cells:Array):
	var g:=Rules.new()
	check(g.start(_plan()),"Accept valid plan")
	for i in cells: check(g.search(i),"Search "+str(i))
	return g

func _board():
	check(Rules.neighbors(0)==[1,4] and Rules.neighbors(3)==[2,7],"Top corners")
	check(Rules.neighbors(5)==[1,4,6,9] and Rules.neighbors(11)==[7,10],"Center and bottom corner")
	check(Rules.neighbors(-1).is_empty() and Rules.neighbors(12).is_empty(),"Outside board")
	for i in 12:
		for j in Rules.neighbors(i): check(i in Rules.neighbors(j),"Neighbors symmetric")
	var g:=Rules.new()
	check(not g.search(0) and not g.listen(1),"No actions before a round")
	for spots in [null,"123",[],[1,1,2],[1,2,12],[-1,2,11],[1,2.2,3],[1,2,"3"],[1,null,3]]:
		check(not g.start({"spots":spots}),"Reject invalid positions")
	for move in [false,[],{},{"cat":3,"to":1},{"cat":0,"to":0},{"cat":0,"to":1},{"cat":1,"to":4},{"cat":1,"to":12},{"cat":1,"to":"2"}]:
		check(not g.start({"spots":[0,1,6],"move":move}),"Reject invalid movement")
	check(g.start(JSON.parse_string(JSON.stringify(_plan()))),"Integral JSON numbers normalize to cells")
	check(g.search(1) and not g.start({}) and g.view().opened==[1],"Invalid restart preserves current round")

func _copies_and_cost():
	var src:=_plan()
	var g:=Rules.new()
	check(g.start(src),"Start with a secret plan")
	src.move.to=1
	src.spots[1]=3
	g.reveal().spots.fill(null)
	g.reveal().move.cat=1
	g.view().opened.append(8)
	check(g.reveal()=={"spots":[0,6,9],"move":{"cat":0,"to":4},"moved":false},"Detached plan and reveal")
	var clues:=[]
	clues.resize(12)
	check(g.view()=={"opened":[],"found":[null,null,null],"clues":clues,
		"listenRow":null,"listenCount":null,"remaining":7,"status":"playing"},"Public view exposes no secrets")
	for i in [null,-1,"1",1.1,12]: check(not g.search(i),"Reject invalid cell")
	for row in ["0",-1,null,2.1,3]: check(not g.listen(row),"Reject invalid row")
	check(g.listen(0) and not g.listen(1),"One use of listening per round")
	check(g.view().remaining==7,"Listening is free")
	check(g.search(1) and not g.search(1) and g.view().remaining==6,"Old clues cost nothing")

func _moving_clues():
	var g=_played([1,5,3])
	check(g.listen(1),"Listen to middle row")
	check(g.view().clues[1]==1 and g.view().clues[5]==2 and g.view().listenCount==1,"Clues before move")
	check(g.search(11),"Fourth search")
	check(g.reveal()=={"spots":[4,6,9],"move":{"cat":0,"to":4},"moved":true},"Move occurs after search")
	check(g.view().clues[1]==0 and g.view().clues[5]==3 and g.view().listenCount==2,"Previous clues and sound refresh")
	check(g.search(4) and g.view().listenCount==1 and g.view().clues[5]==2,"Catch updates all clues")
	check(g.search(6) and g.search(9) and g.view().remaining==0,"All seven turns available")
	check(g.view().status=="won" and Rules.choose(g.view())==-1,"Last search can win")
	check(g.start(_plan()) and g.view().remaining==7 and g.view().listenRow==null and not g.reveal().moved,"New round resets all state")

func _outcomes():
	var g:=Rules.new()
	check(g.start({"spots":[0,1,2]}),"A route is optional")
	for i in [1,0,2]:
		check(g.search(i) and g.view().clues[1]==g.view().found.count(null),"Hit cell clue also refreshes")
	check(g.view().status=="won" and not g.listen(0) and not g.search(8),"Early victory stops play")
	for route in [[0,3,5,11],[4,3,5,11],[1,3,5,0],[1,3,5,4]]:
		var blocked=_played(route)
		check(blocked.reveal()=={"spots":[0,6,9],"move":{"cat":0,"to":4},"moved":false},"Blocked destination or caught mover")
	var lost=_played([1,3,5,4,11,10,8])
	check(lost.view().status=="lost" and Rules.choose(lost.view())==-1,"Seven misses exhaust searches")
	check(not lost.search(0) and not lost.listen(1),"Finished game rejects input")

func _robot_evidence():
	var a=_played([1])
	var b:=Rules.new()
	check(b.start({"spots":[2,7,10]}) and b.search(1),"Different secret arrangement")
	check(a.view()==b.view(),"Equivalent public evidence")
	for r in [0.0,0.25,0.33,0.5,0.77,0.999,1.0]:
		var rng:=func(): return r
		var next:=Rules.choose(a.view(),rng)
		check(next==Rules.choose(b.view(),rng),"Same public evidence yields same choice")
		if r>=0.30: check(next in Rules.neighbors(1),"Likeliest choices adjacent to positive clue")

# Same deterministic stream as the original standalone prototype.
func _lcg()->float:
	_state=(_state*1664525+1013904223)&0xffffffff
	return float(_state)/4294967296.0

func _consistent(board:Dictionary, spots:Array)->bool:
	var hidden:=[]
	for cell in spots:
		if spots.count(cell)!=1: return false
		if cell not in board.opened: hidden.append(cell)
	for cell in board.opened:
		var n:=0
		for other in Rules.neighbors(cell):
			if other in hidden: n+=1
		if board.clues[cell]!=n: return false
	if board.listenRow!=null:
		var audible:=0
		for i in hidden:
			if floori(i/4.0)==board.listenRow: audible+=1
		if board.listenCount!=audible: return false
	return board.remaining==7-board.opened.size() and hidden.size()==board.found.count(null)

func _simulate():
	var wins:=0
	var moves:=0
	var taps:=0
	var g:=Rules.new()
	for round_index in 10000:
		if not g.start(Rules.random_plan(_lcg)):
			check(false,"Random plan must be valid");return
		var board:=g.view()
		while board.status=="playing":
			if board.opened.size()==4:
				if not g.listen(floori(_lcg()*3)): check(false,"Free listen");return
				board=g.view()
			var cell:=Rules.choose(board,_lcg)
			if board.listenCount==0 and floori(cell/4.0)==board.listenRow:
				check(false,"Bot ignores empty listening row");return
			if not board.opened.is_empty() and board.clues[board.opened.back()]==0 and cell in Rules.neighbors(board.opened.back()):
				check(false,"Bot respects latest empty clue");return
			if not g.search(cell):
				check(false,"Bot chooses an unvisited tile");return
			board=g.view()
			if not _consistent(board,g.reveal().spots):
				check(false,"Clues inconsistent in round "+str(round_index));return
		if board.status=="won": wins+=1
		if g.reveal().moved: moves+=1
		taps+=board.opened.size()
	print("10,000 rounds: ",wins," bot wins, ",moves," moves, ",taps," searches")
	check(wins==6385 and moves==3194 and taps==63370,"Deterministic parity with the prototype")

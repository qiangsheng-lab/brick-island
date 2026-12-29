extends RefCounted
## Read one paused, public position. Neither the random stream nor pending
## commands are part of this view, including when studying a replay.
const Battle=preload("res://core/simulation/armor_sim.gd")
enum Choice { WATCH, APPROACH, PUSH, TIE, COUNTER, DEFEND }

# Show the slowest stretch of the two real approaches, not a rating
# inferred from the field name. The opposing lanes use mirrored terrain.
static func slowest(game:Battle,lane:int)->Dictionary:
	var tracks:=Battle.Fields.tracks(game.n)
	var limit:=1.0
	var index:=-1
	for row in [tracks[lane*2],tracks[lane*2+1]]:
		for x in range(Battle.Fields.launch(game.n,true),game.n/2):
			var tile:=int(game.board.tiles[row*game.n+x])%20
			var scale:=Battle.terrain_scale(tile)
			if scale<limit:
				limit=scale
				index=tile
	return {"tile":index,"scale":limit}

static func read(game:Battle)->Dictionary:
	var rows:=[]
	var center:float=(game.n-1)*.5
	for i in 3:
		rows.append({"index":i,"near":[0,0],"active":[0,0],"repair":[0,0],
			"lead":[INF,INF],"owner":game.owners[i],"control":game.control[i],
			"boost":game.active_lane[0]==i,"rival":game.active_lane[1]==i})
	for u in game.units:
		var line:Dictionary=rows[u.lane]
		var side:int=u.team
		if u.repair>0:
			line.repair[side]+=1
			continue
		line.active[side]+=1
		if game.at_beacon(u):line.near[side]+=1
		var distance:=maxf(0.,absf(u.pos.x-center)-Battle.BEACON_RADIUS)
		line.lead[side]=minf(distance,line.lead[side])
	var suggested:=-1
	for row in rows:
		row.delta=Battle.capture_delta(row.near[0]-row.near[1])
		row.trend=trend(row)
		row.choice=priority(row)
		if row.choice==Choice.WATCH:continue
		if suggested<0 or row.choice>rows[suggested].choice:
			suggested=row.index
		elif row.choice==rows[suggested].choice and row.lead[0]<rows[suggested].lead[0]:
			suggested=row.index
	return {"rows":rows,"suggested":suggested}

# The next ownership change, conditional on both counts staying fixed.
# An opponent first has to bring a held beacon back to neutral.
static func trend(row:Dictionary)->Dictionary:
	if row.delta==0:return {}
	var side:=0 if row.delta>0 else 1
	if row.owner==side:return {}
	var neutral:bool=row.owner!=-1
	var target:=0 if neutral else (100 if side==0 else -100)
	var ticks:=ceili(absf(float(target-row.control)/row.delta))
	return {"ticks":ticks,"owner":-1 if neutral else side}

# This is a prompt to look at one interesting choice, never an auto-order.
static func priority(row:Dictionary)->Choice:
	if row.active[0]==0:return Choice.WATCH
	if row.owner==0:
		if row.delta<0:return Choice.DEFEND
		return Choice.COUNTER if row.rival and row.delta==0 else Choice.WATCH
	if row.rival:return Choice.COUNTER
	if row.near[0]>0 and row.delta==0:return Choice.TIE
	if row.delta!=0:return Choice.PUSH
	return Choice.APPROACH

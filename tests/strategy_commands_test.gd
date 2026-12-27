extends SceneTree
const Orders=preload("res://core/strategy/command_log.gd")
const Touch=preload("res://features/strategy/command_input.gd")
const Groups=preload("res://features/strategy/squads.gd")
var ticks:=0
var errors:=0
var checks:=0
var accepted:=[]
var events:=[]
var pointer:=Touch.new()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func finished():return false
func validate_order(cmd, _pending):return "bad" if cmd.target==99 else ""
func execute_order(cmd):accepted.append(cmd)
func note(_label):pass

func finger(id:int,x:int,pressed:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=Vector2(x,20)
	e.pressed=pressed
	pointer.handle(e)

func drag(id:int,x:int):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=Vector2(x,20)
	pointer.handle(e)

func _gestures():
	pointer.tapped.connect(func(_at,twice):events.append("double" if twice else "tap"))
	pointer.pressed_long.connect(func(_at):events.append("long"))
	pointer.panned.connect(func(_a,_b):events.append("pan"))
	pointer.boxed.connect(func(box):events.append(box.size.x))
	pointer.pinched.connect(func(_a,_b,ratio,_d):events.append(ratio))
	for x in [100,102]:
		finger(4,x,true)
		finger(4,x,false)
	check(events==["tap","double"],"Tap and double tap")
	finger(2,40,true)
	drag(2,100)
	pointer.step(.6)
	finger(2,100,false)
	check(events.back()=="pan","Dragging is not a long press")
	events.clear()
	finger(2,100,true)
	pointer.step(.5)
	drag(2,60)
	finger(2,60,false)
	check(events==["long",40.0],"Reverse box selection")
	events.clear()
	finger(3,40,true)
	finger(2,100,true)
	drag(2,160)
	finger(2,160,false)
	drag(3,45)
	finger(3,45,false)
	check(events==[2.0] and pointer.state==Touch.State.IDLE,"Pinch releases do not send any command")
	events.clear()
	finger(0,100,true)
	pointer.step(.46)
	pointer.consume()
	drag(0,130)
	finger(0,130,false)
	check(events==["long"],"Wheel consumes the gesture")

func _initialize():
	_gestures()
	var groups:=Groups.new()
	var army:=[]
	for i in 6:army.append({"team":int(i==1),"kind":i%4,"active":i!=4})
	groups.select(army,[1,2,0,3,3,4,5,65])
	check(groups.ids==[0,3,5],"Only own active units, stable order")
	for i in 3:check(groups.save(i),"Save squad")
	groups.next_form()
	groups.append=true
	var draft:=groups.draft("move",4)
	army[3].active=false
	check(groups.recall(army,2) and groups.ids==[0,5] and not groups.append,"No ghosts")
	check(draft.ids==[0,3,5] and draft.form=="line" and draft.append,"Stable command payload")
	var log:=Orders.new()
	var snap:={}
	log.begin(snap,false)
	check(log.submit(self,draft).is_empty() and log.submit(self,groups.draft("guard")).is_empty(),"Stage orders")
	check(log.undo() and accepted.is_empty() and snap.commands.is_empty(),"Undo while paused")
	ticks=1
	log.advance(self)
	check(snap.commands.size()==1 and accepted[0].tick==1,"Exactly once at next step")
	check(log.submit(self,groups.draft("move",99))=="bad","Reject invalid")
	var original:=accepted.duplicate(true)
	accepted=[]
	var replay:Dictionary=JSON.parse_string(JSON.stringify(snap))
	replay.commands.append_array([[],null,{"tick":1},{"tick":-1}, {"tick":1,"ids":[2],"team":0,"action":"foo"}])
	log.begin(replay,true)
	log.advance(self)
	log.advance(self)
	check(accepted==original and not log.undo() and log.submit(self,draft)!="","Replay and ignore malformed input")
	print("Strategic commands: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

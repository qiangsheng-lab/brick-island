extends RefCounted
## Local canvas coordinates. A second finger owns the whole gesture, including
## both releases. A quick drag pans, only a stationary press can start a box.
signal tapped(at: Vector2, twice: bool)
signal pressed_long(at: Vector2)
signal boxed(rect: Rect2)
signal panned(from: Vector2, to: Vector2)
signal pinched(at: Vector2, offset: Vector2, ratio: float, angle: float)
const HOLD := .42
const SLOP := 10.0
enum State { IDLE, TOUCH, PAN, BOX, MULTI, CONSUMED }
var state := State.IDLE
var start := Vector2.ZERO
var point := Vector2.ZERO
var _fingers := {}
var _duration := 0.0
var _last := Vector2.ZERO
var _since := 1.0

func reset():
	state=State.IDLE
	_fingers.clear()
	_since=1.0

func step(dt: float):
	_since+=dt
	if state!=State.TOUCH: return
	_duration+=dt
	if _duration>=HOLD:
		state=State.BOX
		_since=1.0
		pressed_long.emit(start)

func consume():
	state=State.CONSUMED

func handle(e: InputEvent):
	if e is InputEventScreenTouch:
		if e.canceled: reset()
		elif e.pressed: _down(e.index, e.position)
		else: _up(e.index, e.position)
	elif e is InputEventScreenDrag: _motion(e.index, e.position)
	elif e is InputEventMouse and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouseButton:
			if e.button_index==MOUSE_BUTTON_LEFT:
				if e.pressed: _down(-1,e.position)
				else: _up(-1,e.position)
			elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				pinched.emit(e.position,Vector2.ZERO,1.16 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.16,0.0)
		elif e is InputEventMouseMotion: _motion(-1,e.position)

func _down(id:int,at:Vector2):
	_fingers[id]=at
	if _fingers.size()>1:
		state=State.MULTI
		_since=1
		return
	start=at
	point=at
	_duration=0
	state=State.TOUCH

func _motion(id:int,at:Vector2):
	if not _fingers.has(id):return
	var old:Vector2=_fingers[id]
	_fingers[id]=at
	if state==State.MULTI:
		if _fingers.size()!=2:return
		var ids:=_fingers.keys()
		var pivot:Vector2=_fingers[ids[1] if id==ids[0] else ids[0]]
		if minf(pivot.distance_to(old),pivot.distance_to(at))>14:
			pinched.emit((old+pivot)*.5,(at-old)*.5,pivot.distance_to(at)/pivot.distance_to(old),(old-pivot).angle_to(at-pivot))
		return
	point=at
	if state==State.TOUCH and start.distance_to(at)>SLOP:
		_since=1
		state=State.PAN
	if state==State.PAN:panned.emit(old,at)

func _up(id:int,at:Vector2):
	if not _fingers.has(id):return
	_fingers.erase(id)
	var current:=state
	if _fingers.is_empty():state=State.IDLE
	if current==State.TOUCH and start.distance_to(at)<=SLOP:
		var twice:=_since<.33 and _last.distance_to(at)<28
		_since=1 if twice else 0
		_last=at
		tapped.emit(at,twice)
	elif current==State.BOX and start.distance_to(at)>SLOP:
		boxed.emit(Rect2(start,at-start).abs())

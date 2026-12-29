extends RefCounted
## One trial's numerical state. Distances are in studs, heading in radians.
## A command consumes seconds (wait), degrees (turn) or studs (move).
enum Status { RUNNING, NEXT, STOPPED, SLIPPING, OVERLOADED, TIMEOUT }
const GRIP = [1.0,0.75,0.50,0.87,0.56,0.91]
const DRAG = [0.08,0.17,0.22,0.15,0.14,0.11]

var _stats: Dictionary
var _lane: int
var _payload: int
var elapsed := 0.0
var pos := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var demand := 0.0
# Comparable limits in the simulation's own scale, not forces in newtons.
var torque := 0.0
var traction := 0.0
var peak_demand := 0.0
var steered := false
var remaining := -1.0
var blocked := 0.0

# Frame outputs for wheel animation and motor sound. A driven wheel can
# slip on the surface even while the vehicle body stays in place.
var distance := 0.0
var driven_distance := 0.0
var omega := 0.0
var effort := 0.0

func _init(stats: Dictionary, lane: int, payload: int) -> void:
	_stats = stats
	_lane = lane
	_payload = payload

func restore(state: Dictionary) -> void:
	pos = state.pos
	heading = state.heading
	speed = state.speed
	elapsed = state.elapsed
	remaining = state.remaining
	blocked = state.blocked
	peak_demand = state.get("peak_demand",0.0)
	steered = state.get("steered",false)

func step(delta: float, cmd: Dictionary, slope: float, automatic: bool, steering := 0) -> Status:
	if remaining < 0.0:
		blocked = 0.0
		remaining = absf(cmd.n)
	elapsed += delta
	var old_pos := pos
	var left:float = cmd.left
	var right:float = cmd.right
	var center := (left+right)*0.5
	var rotation_rate := (right-left)*1.25
	if automatic:
		rotation_rate = steering * 1.38
		if steering!=0:steered=true
	elif cmd.op=="wait":
		center = 0
		rotation_rate = 0
	elif cmd.op=="turn":
		center = 0
		rotation_rate = signf(cmd.n)*1.5*maxf(absf(left),absf(right))
	elif cmd.n<0:
		center *= -1
	var tilt := atan(slope) * cos(heading)
	var total_mass:float = _stats.mass + _payload
	var friction := float(GRIP[_lane])
	var rolling_drag := float(DRAG[_lane])
	torque = _stats.power * _stats.ratio * 12.6 / maxf(5.0,total_mass)
	traction = _stats.grip*friction*0.74
	demand = maxf(0.02,rolling_drag+sin(tilt)*signf(center))
	peak_demand = maxf(peak_demand,demand)
	var slipping := traction < demand and torque > traction
	var stalled := torque < demand and not slipping
	var pace:float = cmd.pace
	omega = rotation_rate*delta*pace
	if cmd.op=="turn": omega = signf(omega)*minf(absf(omega),deg_to_rad(remaining))
	heading += omega
	var max_speed:float = 14.0*_stats.speed*friction*pace*sqrt(_stats.mass/maxf(0.05,total_mass))
	var drive_factor := clampf(1.15 - demand*0.7/maxf(0.01,torque),0.1,1.0)
	var target_speed:float = 0 if stalled or slipping else center*max_speed*drive_factor
	if cmd.op=="move":
		speed = move_toward(speed,target_speed,delta*26.0)
	else:
		speed = 0
	distance = signf(speed)*minf(absf(speed*delta),remaining)
	pos += Vector2(sin(heading),cos(heading)*cos(tilt))*distance
	driven_distance = max_speed*delta*signf(center) if slipping else distance
	effort = _payload/40.0 + maxf(0.0,sin(tilt)*signf(center))
	if cmd.op=="wait": remaining -= delta
	elif cmd.op=="turn": remaining -= absf(rad_to_deg(omega))
	else: remaining -= absf(distance)
	if remaining <= 0.0001:
		remaining = -1.0
		return Status.NEXT
	if cmd.op != "wait" and old_pos.distance_to(pos)<0.001 and (cmd.op!="turn" or absf(omega)<0.000001):
		blocked += delta
	else: blocked = 0.0
	if blocked > 1.0:
		if absf(center*pace) < 0.001:
			return Status.STOPPED
		return Status.SLIPPING if slipping else Status.OVERLOADED
	return Status.TIMEOUT if elapsed > 120.0 else Status.RUNNING

func wheel_travel(driven: bool, lateral_offset: float) -> float:
	return (driven_distance if driven else distance) - lateral_offset*omega

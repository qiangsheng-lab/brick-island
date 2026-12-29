extends RefCounted
## Tiny, deterministic instruction set shared by preview, workshop and battle.
## A saved program contains only an opcode and integer arguments. No script
## evaluation, file access, or dependency on the speed of the display.
const Weapons = preload("res://core/weapons/weapons.gd")
const PREVIEW_RULES = ["left","right","pace","goal","wave","time","route","weapon","aim"]
const MAX_STEPS = 512
const MAX_DEPTH = 8
const MAX_LINES = 96
const SCRIPTS = ["start", "a", "b", "m1", "m2"]
const HEADERS = ["当游戏开始", "收到消息 A", "收到消息 B", "定义模块 1", "定义模块 2"]
const CATEGORIES = ["运动", "动力", "人物", "控制", "感知", "数据", "通信", "关卡"]
const COLORS = ["2469E2", "D76116", "8D53D8", "AD700B", "048573", "C2386A", "176FA5", "366747"]
const ACTIONS = ["站立","走路","奔跑","跳跃","攀爬","搬运","驾驶","挥手","跳舞","操作","自定义"]
const EVENTS = ["rain","sun","snow","blue","red","bonus_blue","bonus_red"]
const REACTIONS = ["下雨","放晴","下雪","蓝队增援","红队增援","蓝队加分","红队加分"]
const OPTIONS = {
	"act": ACTIONS, "send":["消息 A","消息 B"], "route":["自动","上路","下路"],
	"if_color":["白色","蓝色","黄色"], "target":["小车","人物"],
	"weapon":Weapons.MODES, "aim":Weapons.AIM
}
# Family, caption, default, min, max, units. Short records have no argument.
const BLOCKS = {
	"move":[0,"前进",4,-12,12,"格"],
	"turn":[0,"右转",90,-180,180,"度"],
	"target":[0,"移动对象",0,0,1,""],
	"pace":[0,"移动速度",100,0,150,"%"],
	"move_arg":[0,"按模块参数前进"],
	"home":[0,"返回起点"],
	"left":[1,"左电机",100,-100,100,"%"],
	"right":[1,"右电机",100,-100,100,"%"],
	"both":[1,"双电机",100,-100,100,"%"],
	"servo":[1,"舵机角度",45,-90,90,"度"],
	"stop":[1,"停止电机"],
	"weapon":[1,"武器模式",0,0,5,""],
	"aim":[1,"瞄准顺序",0,0,1,""],
	"act":[2,"播放动作",7,0,10,""],
	"walk":[2,"人物走",3,-10,10,"格"],
	"face":[2,"人物右转",90,-180,180,"度"],
	"wait":[3,"等待",1,1,10,"秒"],
	"repeat":[3,"重复",3,1,20,"次"],
	"if_score":[3,"如果 A ≥",3,-100,100,""],
	"if_b":[3,"如果 B ≥",5,-100,100,""],
	"if_dist":[4,"如果距离 ≤",3,0,16,"格"],
	"if_hit":[4,"如果碰到边界"],
	"if_color":[4,"如果地面是",1,0,2,""],
	"if_dir":[4,"如果方向 ≥",90,0,359,"度"],
	"read":[4,"将前方距离存入 A"],
	"set":[5,"设 A 为",0,-100,100,""],
	"add":[5,"A 增加",1,-99,99,""],
	"mul":[5,"A 乘以",2,-10,10,""],
	"div":[5,"A 除以",2,1,10,""],
	"set_b":[5,"设 B 为",1,-100,100,""],
	"add_b":[5,"B 增加",1,-99,99,""],
	"copy":[5,"把 A 存入 B"],
	"push":[5,"向列表加入 A"],
	"pop":[5,"取出列表末项到 A"],
	"clear":[5,"清空列表"],
	"send":[6,"广播",0,0,1,""],
	"m1":[6,"调用模块 1",3,1,10,"格"],
	"m2":[6,"调用模块 2",2,1,10,"格"],
	"arg":[6,"将模块参数存入 A"],
	"goal":[7,"水晶目标",10,1,50,"颗"],
	"wave":[7,"出发间隔",15,3,60,"秒"],
	"time":[7,"比赛限时",480,30,900,"秒"],
	"route":[7,"选择路线",0,0,2,""],
	"at":[7,"第",5,1,900,"秒"],
	"score":[7,"总分",1,1,50,"时"],
	"else":[3,"否则"],
	"end":[3,"结束"]
}
const EXAMPLES = {
	"履带巡游":{"start":[["repeat",4],["move",4],["turn",90],["add",1],["end"],["act",7]]},
	"机器人剧场":{"start":[["act",7],["wait",1],["send",0],["act",8],["wait",2],["act",0]],"a":[["repeat",2],["walk",2],["act",3],["face",180],["end"]]},
	"感应停车":{"start":[["repeat",5],["read"],["if_dist",2],["stop"],["act",7],["else"],["move",2],["end"],["end"]]},
	"模块接力":{"start":[["m1",5],["m1",3],["m1",5],["m1",3],["send",1]],"m1":[["move_arg"],["turn",90]],"b":[["act",3],["wait",1],["act",8]]},
	"水晶竞赛":{"start":[["goal",5],["time",180],["wave",8],["route",1],["pace",120],["act",7]]},
	"武器护航":{"start":[["weapon",0],["aim",1]]},
	"及时雨":{"start":[["at",5,0],["score",1,3],["at",20,1]]},
	"空白程序":{"start":[]}
}
static func evaluate(raw:Dictionary)->Dictionary:
	var vm := new()
	var output := vm.run(raw)
	# Invalid drafts never commit a partially calculated game configuration.
	if output.error != "":
		var safe := new().result
		safe.error = output.error
		return safe
	return output

static func block(key:String) -> Array:
	if key=="at" or key=="score":
		return [key, BLOCKS[key][2], 0 if key=="at" else 3]
	return [key, BLOCKS[key][2] if BLOCKS[key].size()>2 else 0]

static func normalize(raw:Dictionary) -> Dictionary:
	var result := {}
	var source:Dictionary = raw if raw.has("start") else EXAMPLES["履带巡游"]
	for script_name in SCRIPTS:
		var rows := []
		var source_rows = source.get(script_name,[])
		if source_rows is Array:
			for row in source_rows:
				if not row is Array or row.is_empty() or not BLOCKS.has(row[0]):
					continue
				var op:String = row[0]
				var b := block(op)
				if row.size()>1 and BLOCKS[op].size()>2 and (row[1] is int or row[1] is float):
					b[1] = clampi(int(row[1]), BLOCKS[op][3], BLOCKS[op][4])
				if row.size()>2 and b.size()>2 and (row[2] is int or row[2] is float):
					b[2] = clampi(int(row[2]),0,EVENTS.size()-1)
				rows.append(b)
				if rows.size() == MAX_LINES:
					break
		result[script_name] = rows
	return result

static func opens(op:String) -> bool:
	return op == "repeat" or op.begins_with("if_")

static func caption(row:Array) -> String:
	var def:Array = BLOCKS[row[0]]
	if def.size() < 3:
		return def[1]
	var arg = OPTIONS[row[0]][row[1]] if OPTIONS.has(row[0]) else str(row[1])+def[5]
	return def[1]+"  "+arg+("  "+REACTIONS[row[2]] if row.size()>2 else "")

# State for a single bounded compile/run.
var result := {"goal":10, "wave":15, "time":480, "pace":1.0, "action":"挥手", "left":1.0, "right":1.0, "route":0, "weapon":0, "aim":0, "commands":[], "events":[], "error":""}
var trace := []
var repeated_action:=false
var state := {"a":0,"b":0,"size":0, "xy":Vector2.ZERO,"angle":0,"hit":false, "dist":8,
	"person_xy":Vector2(-4,-4),"person_angle":0, "target":0, "color":0, "servo":0, "action":"站立"}
var stack := []
var program:Dictionary
var paths := {}
var depth := 0
var steps := 0
var record := false

func run(raw:Dictionary, debug:bool=false) -> Dictionary:
	program = normalize(raw)
	record = debug
	_compile()
	if result.error == "":
		_call("start",0)
	return result

# Pair each bracket once so jumps skip whole subtrees, including nested else.
func _compile():
	for script_name in SCRIPTS:
		var brackets := []
		var jumps := {}
		var rows:Array = program[script_name]
		for i in rows.size():
			var op:String = rows[i][0]
			if opens(op):
				brackets.push_back(i)
			elif op == "else" or op == "end":
				if brackets.is_empty():
					result.error = "第 %d 行缺少开头" % (i+1)
					return
				var start:int = brackets.pop_back()
				if op == "else":
					if not rows[start][0].begins_with("if_"):
						result.error = "第 %d 行的「否则」需要条件" % (i+1)
						return
					brackets.push_back(i)
				jumps[start] = i
				if op == "end":
					jumps[i] = start
		if not brackets.is_empty():
			result.error = "第 %d 行缺少结束积木" % (brackets[0]+1)
			return
		paths[script_name] = jumps

func _call(script_name:String, arg:int):
	if depth >= MAX_DEPTH:
		result.error = "调用太深，检查有没有循环广播或模块互相调用"
		return
	depth += 1
	var rows:Array = program[script_name]
	var jump:Dictionary = paths[script_name]
	var repeats := {}
	var actions:={}
	var i := 0
	while i < rows.size() and result.error == "":
		if steps >= MAX_STEPS:
			result.error = "已安全停止，请把重复次数调小（最多 512 步）"
			break
		steps += 1
		var op:String = rows[i][0]
		var n:int = rows[i][1]
		var next := i + 1
		var invoke := ""
		match op:
			"repeat":
				repeats[i] = n
			"end":
				var start:int = jump[i]
				if repeats.has(start):
					repeats[start] -= 1
					if repeats[start] > 0:
						next = start + 1
					else:
						repeats.erase(start)
			"else":
				next = jump[i] + 1
			"if_score","if_b","if_dist","if_hit","if_color","if_dir":
				var test:bool
				match op:
					"if_score": test = state.a >= n
					"if_b": test = state.b >= n
					"if_dist": test = state.dist <= n
					"if_hit": test = state.hit
					"if_color": test = state.color == n
					"if_dir": test = posmod(int(state.angle),360) >= n
				if not test:
					next = jump[i] + 1
			"send":
				invoke = "a" if n == 0 else "b"
			"m1","m2": invoke = op
			"arg": state.a = arg
			"left","right": result[op] = n * 0.01
			"both","stop":
				result.left = n * 0.01
				result.right = n * 0.01
			"servo": state.servo = n
			"target": state.target = n
			"pace": result.pace = n * 0.01
			"goal","wave","route","time","weapon","aim": result[op] = n
			"at","score":
				if result.events.size()>=12:
					result.error = "关卡事件太多了，请保留 12 个以内"
				else:
					result.events.append({"when":"time" if op=="at" else "score","n":n,"action":EVENTS[rows[i][2]]})
			"act":
				result.action = ACTIONS[n]
				state.action = result.action
			"home":
				state.xy = Vector2.ZERO
				state.angle = 0
				state.person_xy = Vector2(-4,-4)
				state.person_angle = 0
				state.hit = false
				_sense()
			"move","turn","move_arg","walk","face","wait":
				var action:String = "move" if op=="move_arg" or op=="walk" else ("turn" if op=="face" else op)
				if op=="move_arg": n = arg
				if (state.target==1 or op=="walk" or op=="face") and op!="wait":
					if action == "move":
						state.person_xy = _project(state.person_xy,state.person_angle,n)
						state.action = "走路"
					else:
						state.person_angle += n
				else:
					if action == "move" and result.pace>0:
						var factor:float = signf(result.left + result.right)
						state.angle += roundi((result.right-result.left)*absf(n)*6)
						var proposed:Vector2 = state.xy + Vector2.DOWN.rotated(deg_to_rad(-state.angle))*n*factor
						state.xy = proposed.clamp(Vector2(-8,-8),Vector2(8,8))
						state.hit = maxf(absf(state.xy.x),absf(state.xy.y))>=7.99
					elif action == "turn" and result.pace>0 and (result.left!=0 or result.right!=0):
						state.angle += n
					_sense()
					result.commands.append({"op":action, "n":n, "left":result.left, "right":result.right, "pace":result.pace})
			"set": state.a = n
			"add": state.a += n
			"mul": state.a *= n
			"div": state.a = int(float(state.a)/n)
			"set_b": state.b = n
			"add_b": state.b += n
			"copy": state.b = state.a
			"read": state.a = state.dist
			"push": stack.push_back(state.a)
			"clear": stack.clear()
			"pop":
				if not stack.is_empty():
					state.a = stack.pop_back()
		state.a = clampi(state.a,-99999,99999)
		state.b = clampi(state.b,-99999,99999)
		state.size = stack.size()
		if record:
			# Count only a motion block that was actually reached twice in
			# this invocation. A skipped branch or an empty loop is not one.
			if not repeats.is_empty() and op in ["move","turn","walk","face","act","move_arg"]:
				if actions.has(i):repeated_action=true
				actions[i]=true
			var snap := state.duplicate()
			for key in PREVIEW_RULES:
				snap[key] = result[key]
			snap.merge({"script_name":script_name,"index":i,"op":op,"n":n,"arg":arg})
			trace.append(snap)
		if invoke != "":
			_call(invoke, n if op!="send" else 0)
		i = next
	depth -= 1

func _project(from:Vector2, degrees:int, distance:int) -> Vector2:
	return (from+Vector2.DOWN.rotated(deg_to_rad(-degrees))*distance).clamp(Vector2(-8,-8),Vector2(8,8))

func _sense():
	var ray := Vector2.DOWN.rotated(deg_to_rad(-state.angle))
	var d := 32.0
	for axis in [0,1]:
		if absf(ray[axis])>0.0001:
			d = minf(d,(signf(ray[axis])*8.0-state.xy[axis])/ray[axis])
	state.dist = floori(d+0.0001)
	state.color = 1 if state.xy.x < -2.5 else (2 if state.xy.x > 2.5 else 0)

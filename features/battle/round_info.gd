extends HBoxContainer
## Reuse the header space in a classic round for an objective and a camera
## shortcut. Locations are captured when the event occurs, not at click time.
const UI=preload("res://shared/ui/ui.gd")
const S=preload("res://core/simulation/world_sim.gd")
const Fields=preload("res://core/maps/armor_fields.gd")
const M=S.Modes
var page
var goal:Label
var jump:Button
var lesson:Button
var _cell:=-1
var _tick:=-1
var _session:=0

func setup(p):
	page=p
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation",14)
	add_child(UI.spacer())
	goal=UI.label("",18,"45698f",true)
	add_child(goal)
	add_child(UI.spacer())
	jump=UI.action("search",_visit,"前往目标","soft",21,17)
	jump.custom_minimum_size=Vector2(308,54)
	jump.clip_text=true
	add_child(jump)
	lesson=p._button(self,"战场课堂",p.study.open.bind(p),"dark",164,54,17)
	lesson.name="FieldClass"
	add_child(p.host._margin(16))
	_process(0)

func _process(_dt):
	if not is_instance_valid(page) or page.sim==null:return
	var s=page.sim
	if _tick==s.ticks and _session==s.get_instance_id():
		if page.study.watch.experiment.started>=0 or not lesson.text.begins_with("战场课堂"):lesson.text=page.study.watch.caption(s)
		return
	_tick=s.ticks
	_session=s.get_instance_id()
	lesson.text=page.study.watch.caption(s)
	var key:int=s.events.size()-1
	goal.text=("回放    ·    " if page.replaying else "")+_objective(s)
	_cell=s.board.marks[2]
	jump.text="前往中央目标"
	if s.board.get("armor",false):
		var flank:int=s.owners.find(1)
		if flank<0:flank=s.owners.find(-1)
		if flank<0:flank=1
		_cell=Fields.lanes(s.n)[flank]*int(s.n)+int(s.n)/2
		jump.text="查看"+s.LANES[flank]
	elif s.mode==M.Id.DEFENSE:
		_cell=s.board.marks[0]
		jump.text="查看蓝营"
	if s.event_cells.has(key) and _tick-int(s.events[key][0])<60:
		_cell=s.event_cells[key]
		jump.text=str(s.events[key][1])
	jump.tooltip_text="定位 · "+jump.text

static func _objective(s)->String:
	if s.finished():return s.result
	if s.board.get("armor",false):
		return "蓝队控制 %d / 3 处信标    ·    占领得分，击退对手加 1 分"%s.owners.count(0)
	if s.stalled>0:return "%d 个单位路线中断，检查河道和桥梁"%s.stalled
	if s.paused_units>0:return "%d 个单位没有动力，检查电机与程序"%s.paused_units
	match int(s.mode):
		M.Id.CRYSTAL:return "护送物资返回己方营地    ·    蓝队还需送达 %d 次"%maxi(0,s.goal-s.score[0])
		M.Id.CAPTURE:return "派人驻守中央据点    ·    蓝队还需 %d 分"%maxi(0,s.goal-s.score[0])
		M.Id.DEFENSE:
			if s.waves_sent>=s.goal:return "守住最后一波，漏过 5 只云团将失守"
			return "保护蓝营    ·    距下一波 %d 秒    ·    最多还能漏过 %d 只"%[maxi(0,ceili((s.next_wave-s.ticks)/10.0)),maxi(0,4-s.score[1])]
		M.Id.TRANSPORT:return "把建材送回蓝营造桥    ·    还需 %d 批"%maxi(0,s.goal-s.score[0])
	return "自由观察    ·    点单位跟随，拖动地图切换视角"

func _visit():
	if not is_instance_valid(page._modal):page.locate(_cell)

static func history(p,col):
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(564,352)
	col.add_child(scroll)
	var rows:=UI.vbox(5)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for j in range(p.sim.events.size()-1,maxi(-1,p.sim.events.size()-81),-1):
		var event:Array=p.sim.events[j]
		var desc:="%s     %s"%[p._format_time(int(event[0])/10),event[1]]
		if p.sim.event_cells.has(j):
			var b=p._button(rows,desc+"    ›",p._inspect_event.bind(p.sim.event_cells[j]),"soft",0,48,17)
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text=true
			b.tooltip_text="定位事件 · "+event[1]
		else:p._label(rows,desc,17,"527092").custom_minimum_size.y=42

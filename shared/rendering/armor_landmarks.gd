extends Node3D
## Headquarters and scenery share the world's batched meshes. Only the
## three beacon rings and the billboard letters change during the battle.
const Fields=preload("res://core/maps/armor_fields.gd")
const Sim=preload("res://core/simulation/world_sim.gd")
const UI=preload("res://shared/ui/ui.gd")
const INK="263853"
const STEEL="566883"
const LIGHT="d3e7fa"
const GOLD="ffbc22"
const WHITE="fffcdf"
const SIGNALS=[Color("238aff"),Color("ff5046")]
const NEUTRAL=Color("ffce47")
const SEGMENTS=20
var _lights:MultiMesh
var _labels:Array[Label3D]=[]
var _states:Array[Vector2i]=[]

func setup(stage):
	# One instance per battlefield, released by WorldStage.redraw_marks.
	var box:=BoxMesh.new()
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	box.material=paint
	var lamps:=MultiMeshInstance3D.new()
	lamps.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lights=MultiMesh.new()
	_lights.transform_format=MultiMesh.TRANSFORM_3D
	_lights.use_colors=true
	_lights.mesh=box
	_lights.instance_count=3*SEGMENTS
	lamps.multimesh=_lights
	add_child(lamps)
	var n:=int(stage.n)
	var large:=n>=Sim.DEFAULT_FIELD
	var expedition:=n==Sim.EXPEDITION_FIELD
	var mid:=(n-1)*.5
	var lanes:=Fields.lanes(n)
	var dividers:=Fields.dividers(n)
	for lane in lanes.size():
		_beacon(stage,lane,Vector3(mid,0,lanes[lane]))
	for team in 2:
		var dir:=1 if team==0 else -1
		var home:Vector3=stage.cell(stage.board.marks[team])-Vector3.RIGHT*.52*dir
		_headquarters(stage,home,team,dir)
		if expedition:
			_outposts(stage,dir,team,lanes,dividers)
			continue
		for z in lanes:
			_chevrons(stage,Vector3(mid-dir*(23.5 if large else 10.8),0,z),team,dir)
		for z in dividers:
			_barricade(stage,Vector3(mid-dir*(22.5 if large else 10),0,z),team)
		match int(stage.board.armor_index):
			0:_causeway(stage,dir,large)
			1:
				_derrick(stage,Vector3(mid-dir*(19 if large else 9),0,7.5 if large else 1.65),dir)
				for z in dividers:_pipe(stage,Vector3(mid-dir*(10 if large else 6),0,z))
				for i in 2:
					var x:=mid-dir*((6.5 if large else 2.2)+i*1.72)
					_tank(stage,Vector3(x,0,55.0 if large else 30.0),i)
			2:
				_crane(stage,Vector3(mid-dir*(19.5 if large else 8.8),0,7.5 if large else 1.5),dir)
				for i in 2:
					var p:=Vector3(mid-dir*(20.5 if large else 8.9),0,(55.0 if large else 29.25)+i*1.19)
					_crate(stage,p,"dd5123" if i else "149391")
					if i==1:_crate(stage,p+Vector3(.34*dir,.82,0),"f8ad18")
	stage.finish(self)
	sync([-1,-1,-1],[0,0,0])

func _outposts(stage,dir:int,team:int,lanes:Array,dividers:Array):
	var hub:=float(Fields.Expedition.REAR if team==0 else stage.n-1-Fields.Expedition.REAR)
	for z in lanes:_chevrons(stage,Vector3(hub,0,z),team,dir)
	for z in dividers:_barricade(stage,Vector3(hub-dir*4.,0,z),team)
	var north:=Vector3(hub,0,Fields.Expedition.QUAY)
	var south:=Vector3(hub,0,stage.n-Fields.Expedition.QUAY)
	match int(stage.board.armor_index):
		0:_causeway(stage,dir,true)
		1:
			_derrick(stage,north,dir)
			for z in dividers:_pipe(stage,Vector3(hub+dir*22.,0,z))
			for i in 3:_tank(stage,south+Vector3.RIGHT*dir*(i-1)*1.72,i%2)
		2:
			_crane(stage,north,dir)
			for i in 3:
				var p:=south+Vector3(0,0,(i-1)*1.19)
				_crate(stage,p,"dd5123" if i else "149391")
				if i==1:_crate(stage,p+Vector3(.34*dir,.82,0),"f8ad18")

func _beacon(stage,lane:int,p:Vector3):
	_states.append(Vector2i(-2,0))
	stage.piece(p+Vector3.UP*.096,Vector3(1.78,.2,1.78),STEEL,4)
	stage.piece(p+Vector3.UP*.206,Vector3(1.74,.09,1.74),INK,4)
	for i in SEGMENTS:
		var angle:=(i+.5)*TAU/SEGMENTS
		var rot:=Basis(Vector3.UP,angle)
		var pos:=p-rot.z*.765+Vector3.UP*.265
		_lights.set_instance_transform(lane*SEGMENTS+i,Transform3D(rot.scaled_local(Vector3(.203,.046,.18)),pos))
	# A pair of compact segmented aprons makes the objective distinct even
	# when the terrain and team colors are similar (ice or a red sunset).
	for side in [-1,1]:
		var at:Vector3=p+Vector3.RIGHT*side*1.36
		stage.piece(at+Vector3.UP*.065,Vector3(.65,.06,1.35),INK)
		for i in [-1,0,1]:
			stage.piece(at+Vector3(0,.11,i*.43),Vector3(.57,.045,.19),GOLD,0,.26*side)
	var mark:=Label3D.new()
	mark.text=["A","B","C"][lane]
	mark.font=UI.BOLD
	mark.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	mark.font_size=120
	mark.outline_size=22
	mark.pixel_size=.01
	mark.position=p+Vector3.UP*.74
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	_labels.append(mark)

func sync(owners,control):
	for lane in 3:
		var owner:=int(owners[lane])
		var amount:=clampf(control[lane],-100,100)
		var lit:=ceili(absf(amount)*SEGMENTS*.01)
		var team:=0 if amount>0 else 1
		var key:=Vector2i(owner,lit if team==0 else -lit)
		if key==_states[lane]:continue
		_states[lane]=key
		var ink:Color=NEUTRAL if owner==-1 else SIGNALS[owner]
		_labels[lane].modulate=ink.lightened(.26)
		_labels[lane].outline_modulate=Color(INK)
		for i in SEGMENTS:
			var progress:=i if team==0 else SEGMENTS-1-i
			var color:Color=SIGNALS[team] if progress<lit else (ink if lit==0 else Color("718297"))
			_lights.set_instance_color(lane*SEGMENTS+i,color)

# Keep the concrete bunker completely behind the tank line. The two
# observation decks and antenna tips identify the teams from either side.
func _headquarters(stage,p:Vector3,team:int,dir:int):
	var ink:String=Sim.HUES[team]
	stage.piece(p+Vector3.UP*.2,Vector3(1.66,.4,3.72),STEEL)
	stage.piece(p+Vector3.UP*.63,Vector3(1.45,.58,3.39),LIGHT)
	stage.piece(p+Vector3.UP*.99,Vector3(1.58,.22,3.54),ink)
	for sign_ in [-1,1]:
		var tower:=p+Vector3(0,0,1.18*sign_)
		stage.piece(tower+Vector3.UP*1.34,Vector3(1.2,.54,.89),INK)
		stage.piece(tower+Vector3.UP*1.62,Vector3(1.48,.23,1.12),ink)
		stage.piece(tower+Vector3(dir*.61,1.36,0),Vector3(.035,.21,.79),"7bedff")
		stage.piece(tower+Vector3.UP*1.76,Vector3(.68,.08,.68),LIGHT,stage._socket_index)
		for j in 3:
			stage.piece(tower+Vector3(dir*.75,.68,(j-1)*.28),Vector3(.09,.32,.14),STEEL)
	var mast:=p-Vector3.RIGHT*dir*.46
	stage.piece(mast+Vector3.UP*2.13,Vector3(.11,2.09,.11),INK,1)
	stage.piece(mast+Vector3.UP*3.22,Vector3(.21,.22,.21),GOLD,1)
	var yaw:=dir*.61
	var fly:=Basis(Vector3.UP,yaw).x*dir
	stage.piece(mast+fly*.58+Vector3.UP*2.68,Vector3(1.18,.74,.11),ink,0,yaw)
	stage.piece(mast+fly*.54+Vector3.UP*2.68,Vector3(.37,.42,.14),WHITE,0,yaw)
	stage.piece(p+Vector3(dir*.74,.63,0),Vector3(.13,.62,1.11),INK)
	for j in [-1,0,1]:
		stage.piece(p+Vector3(dir*.82,.65,j*.36),Vector3(.09,.37,.18),GOLD)

func _chevrons(stage,p:Vector3,team:int,dir:int):
	stage.piece(p+Vector3.UP*.081,Vector3(3.54,.027,.86),STEEL)
	for i in [-1,0,1]:
		for side in [-1,1]:
			var pos:=p+Vector3(i*.84,.109,side*.188)
			stage.piece(pos,Vector3(.62,.029,.18),Sim.HUES[team] if i else WHITE,0,dir*side*.71)

func _barricade(stage,p:Vector3,team:int):
	stage.piece(p+Vector3.UP*.13,Vector3(2.67,.26,.76),STEEL)
	stage.piece(p+Vector3.UP*.375,Vector3(2.47,.29,.56),INK)
	for i in [-2,-1,0,1,2]:
		stage.piece(p+Vector3(i*.44,.55,0),Vector3(.26,.12,.65),GOLD,0,.27)
	for side in [-1,1]:
		stage.piece(p+Vector3(side*1.27,.47,0),Vector3(.22,.78,.64),Sim.HUES[team])

func _causeway(stage,dir:int,large:bool):
	var offset:=29.5 if stage.n==Sim.EXPEDITION_FIELD else (12. if large else 5.98)
	var p:=Vector3((stage.n-1)*.5-dir*offset,0,stage.n/2)
	# The roadbed is flush with the approaches. Kerbs sit outside the
	# three-cell passage on either side of the objective.
	for side in [-1,1]:
		var curb:=p+Vector3(0,.12,side*(4.56 if large else 3.56))
		stage.piece(curb-Vector3.UP*.09,Vector3(5.82,.51,.25),STEEL)
		for i in range(-3,4):
			stage.piece(curb+Vector3(i*.816,.23,0),Vector3(.79,.22,.29),WHITE if i%2 else GOLD)
	for i in range(-2,3):
		stage.piece(p+Vector3(i*1.05,.096,0),Vector3(.64,.032,.129),WHITE)

func _derrick(stage,p:Vector3,dir:int):
	stage.piece(p+Vector3.UP*.14,Vector3(3.52,.28,2.76),STEEL)
	for i in 4:
		var span:=1.07-i*.22
		var at:=p+Vector3.UP*(.28+i*.84)
		for dx in [-1,1]:
			for dz in [-1,1]:
				stage.piece(at+Vector3(dx*span,.42,dz*span),Vector3(.23,.87,.23),INK)
			stage.piece(at+Vector3(dx*span,.82,0),Vector3(.26,.21,2*span+.2),GOLD)
			stage.piece(at+Vector3(0,.82,dx*span),Vector3(2*span+.25,.22,.22),"c85524")
	stage.piece(p+Vector3.UP*3.79,Vector3(1.36,.23,1.32),INK)
	stage.piece(p+Vector3.UP*4.11,Vector3(.62,.48,.62),GOLD,1)
	for i in 2:
		stage.piece(p+Vector3(dir*1.46,.56,i-.5),Vector3(.44,1.11,.44),"ca5233",1)
		stage.piece(p+Vector3(dir*1.46,.94,i-.5),Vector3(.46,.17,.46),WHITE,1)

func _tank(stage,p:Vector3,i:int):
	stage.piece(p+Vector3.UP*.15,Vector3(1.7,.3,1.79),STEEL)
	stage.piece(p+Vector3.UP*.85,Vector3(1.53,1.27,1.53),LIGHT,4)
	stage.piece(p+Vector3.UP*.85,Vector3(1.55,.38,1.55),"e64f28",4)
	stage.piece(p+Vector3.UP*1.49,Vector3(1.58,.16,1.58),STEEL,4)
	stage.piece(p+Vector3.UP*1.68,Vector3(.71,.25,.71),GOLD if i else LIGHT,stage._socket_index)

func _pipe(stage,p:Vector3):
	for side in [-1,1]:
		stage.piece(p+Vector3(side*1.53,.24,0),Vector3(.51,.48,.71),STEEL)
		stage.piece(p+Vector3(side*1.53,.61,0),Vector3(.57,.29,.57),INK,1)
		stage.piece(p+Vector3(side*1.53,.85,0),Vector3(.38,.21,.38),"de491b",1)
		stage.piece(p+Vector3(.79*side,.415,0),Vector3(.22,.45,.45),LIGHT)
	stage.piece(p+Vector3.UP*.415,Vector3(3.06,.34,.34),"c95720")

func _crane(stage,p:Vector3,dir:int):
	stage.piece(p+Vector3.UP*.21,Vector3(2.19,.43,2.19),STEEL)
	for dx in [-1,1]:
		for dz in [-1,1]:
			stage.piece(p+Vector3(dx*.66,1.52,dz*.66),Vector3(.25,2.35,.25),GOLD)
	stage.piece(p+Vector3.UP*2.54,Vector3(1.81,.32,1.83),INK)
	stage.piece(p+Vector3(0,3.12,0),Vector3(1.32,.91,1.32),GOLD)
	stage.piece(p+Vector3(0,3.24,0),Vector3(1.33,.37,1.33),"216688")
	for y in [3.71,4.28]:
		stage.piece(p+Vector3(1.78*dir,y,0),Vector3(6.94,.19,.68),GOLD)
	for i in range(-2,8):
		stage.piece(p+Vector3(.7*i*dir,4,0),Vector3(.13,.59,.58),"d68d22")
	stage.piece(p+Vector3(-1.3*dir,3.5,0),Vector3(.92,.85,1.32),STEEL)
	for side in [-1,1]:
		stage.piece(p+Vector3(4.52*dir,2.37,side*.32),Vector3(.055,2.51,.055),INK)
	stage.piece(p+Vector3(4.52*dir,1.18,0),Vector3(.51,.19,1.01),GOLD)
	stage.piece(p+Vector3(4.52*dir,.93,0),Vector3(.19,.45,.25),STEEL)
	stage.piece(p+Vector3(4.52*dir,.57,0),Vector3(2.19,.69,1.18),"ef6434")
	for side in [-1,1]:
		stage.piece(p+Vector3((4.52+.72*side)*dir,.57,0),Vector3(.16,.76,1.26),INK)

func _crate(stage,p:Vector3,ink:String):
	stage.piece(p+Vector3.UP*.43,Vector3(3.68,.84,1.09),ink)
	for i in range(-4,5):
		stage.piece(p+Vector3(i*.41,.46,0),Vector3(.1,.86,1.13),Color(ink).darkened(.22).to_html(false))
	for side in [-1,1]:
		stage.piece(p+Vector3(side*1.8,.47,0),Vector3(.13,.93,1.19),STEEL)
		stage.piece(p+Vector3(side*1.3,.88,0),Vector3(.55,.08,.53),WHITE)

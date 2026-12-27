extends RefCounted
## Freeze the team catalogue at launch. A later workshop edit cannot change
## the chassis, weapons, cost or drive program used by a replay.
const Presets=preload("res://core/building/model_presets.gd")
const Armor=preload("res://core/building/armor_blueprint.gd")
const Physics=preload("res://core/physics/vehicle_physics.gd")
const Grid=preload("res://core/building/assembly_grid.gd")
const VM=preload("res://core/programming/code_vm.gd")
const Weapons=preload("res://core/weapons/weapons.gd")
const Modes=preload("res://core/simulation/game_modes.gd")
const MOBILES=16
const BUILDINGS=8
const QUEUE=5
const HQ=["worker","bot"]
const FACTORY=["truck","scout","light","medium","heavy"]
const SITES=["factory","station","tower"]
const NAMES={"worker":"工程队员","bot":"机器人","truck":"运输车","scout":"侦察车",
	"light":"轻型战车","medium":"均衡坦克","heavy":"重型坦克","custom":"自制战车",
	"hq":"指挥部","factory":"车辆工厂","station":"维修站","tower":"防御塔","cloud":"云团"}
const COST={"worker":25,"bot":40,"truck":45,"scout":45,"light":60,"medium":85,"heavy":110,
	"factory":100,"station":75,"tower":60}
const TIME={"worker":60,"bot":100,"truck":100,"scout":80,"light":120,"medium":170,"heavy":230,"custom":160,
	"factory":150,"station":120,"tower":90}
const KIND={"worker":1,"bot":3,"truck":0,"scout":0,"light":0,"medium":0,"heavy":0,"custom":0,
	"hq":2,"factory":2,"station":2,"tower":2,"cloud":4}
const SPEED={"worker":2.5,"bot":3.1,"truck":3.45,"scout":5.0,"light":3.8,"medium":2.8,"heavy":2.15,"cloud":2.2}
const GUN={"light":[6.5,18,14],"medium":[7.5,23,19],"heavy":[8.5,30,24]}
const HEALTH={"tower":145,"station":200,"factory":260,"hq":500,"scout":70,"light":110,"medium":155,"heavy":205}

static func _blueprint(name:String,parts:Array,team:int,actor:Dictionary,program:Dictionary)->Dictionary:
	var stats:=Physics.analyze(parts) if KIND[name]==0 else {}
	var instructions:=VM.evaluate(program)
	var tank:=GUN.has(name)
	var loadout:Array=Weapons.active(Weapons.equipped(parts),instructions.weapon,Modes.Id.CAPTURE) if KIND[name]==0 else []
	var width:=1
	if name in ["medium","heavy"] or (name=="custom" and Grid.bounds(parts).size.x>16):width=3
	return {"name":name,"parts":parts,"actor":actor,"rules":instructions,
		"stats":{"speed":stats.get("speed",0),"grip":stats.get("grip",1),"power":stats.get("power",0),"mass":stats.get("mass",0)},
		"tank":tank,"width":width,"guns":loadout,"team":team,"cost":COST.get(name,0),"fault":stats.get("reason","") if stats.get("code","ok")!="ok" else ""}

static func personal(work:Dictionary)->Dictionary:
	var parts:Array=work.get("parts",[]).duplicate(true)
	var result:=_blueprint("custom",parts,0,work.get("actor",{}).duplicate(true),work.get("program",{}))
	result.title=work.get("title","我的作品")
	result.cost=clampi(32+roundi(parts.size()*.7+result.stats.mass*1.2)+result.guns.size()*12,40,180)
	if result.fault.is_empty():
		if result.rules.get("error","")!="":result.fault="请先修正积木程序"
		elif result.rules.pace<=0 or absf(result.rules.left)+absf(result.rules.right)<.01:result.fault="程序关闭了动力，请检查电机和速度"
	return result

static func catalogue(team:int,custom:Dictionary={})->Dictionary:
	var all:={}
	var actor:={"role":"工程师","suit":"eb5b42" if team else "2879eb"}
	for name in KIND:
		if name=="custom":continue
		var parts:=[]
		if name in GUN:
			parts=Armor.parts(team)
			for part in parts:
				if part.kind in ["plate_8x12","stripe"] and name!="medium":
					part.c="ffbe34" if name=="light" else "46546e"
		elif name=="truck":parts=Presets.starter()
		elif name=="scout":parts=Presets.presets()["闪电越野车"]
		if team and name in ["truck","scout"]:
			for p in parts:
				if p.c in ["2368d1","0ac3a3"]:p.c="e34b38"
		all[name]=_blueprint(name,parts,team,actor,{"start":[]})
	if team==0 and not custom.is_empty() and custom.fault.is_empty():all.custom=custom.duplicate(true)
	return all

static func options(producer:String,roster:Dictionary)->Array:
	if producer=="hq":return HQ
	if producer!="factory":return []
	return FACTORY+(["custom"] if roster.has("custom") else [])

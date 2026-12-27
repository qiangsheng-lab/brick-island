extends RefCounted
## View state only. Groups never silently acquire a replacement produced
## at the same factory, even when a numbered member is no longer active.
const Orders=preload("res://core/strategy/command_log.gd")
var ids: Array=[]
var slots: Array=[[],[],[]]
var form:=0
var append:=false

static func eligible(units:Array, id:int)->bool:
	return id>=0 and id<units.size() and units[id].active and units[id].team==0 and units[id].kind in [0,1,3]

func prune(units:Array):
	for group in [ids]+slots:
		for i in range(group.size()-1,-1,-1):
			if not eligible(units,group[i]):group.remove_at(i)

func select(units:Array, candidates:Array):
	ids=[]
	for id in candidates:
		if eligible(units,id) and id not in ids:ids.append(id)
	ids.sort()
	append=false

func save(index:int)->bool:
	if ids.is_empty():return false
	slots[index]=ids.duplicate()
	return true

func recall(units:Array,index:int)->bool:
	prune(units)
	if slots[index].is_empty():return false
	select(units,slots[index])
	return true

func next_form():
	form=(form+1)%Orders.FORMS.size()

func draft(action:String,target:=-1)->Dictionary:
	return Orders.order(0,action,ids,target,"",append,Orders.FORMS[form])

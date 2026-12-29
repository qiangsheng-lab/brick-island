extends RefCounted
## Mirrored half of each 128-cell front. Keep six three-cell vehicle
## envelopes, two cross-roads per side and central exits for free command.
const Sim=preload("res://core/simulation/world_sim.gd")
const LANES:=[32,64,96]
const C:=Sim.EXPEDITION_FIELD/2
const REAR:=18
const DEPOT:=48
const QUAY:=12

static func tile(index:int,x:int,z:int)->int:
	var d:=absi(z-C)
	var lane:=mini(d,absi(d-32))
	var file:=absi(lane-3)<=1
	var lateral:=(absi(x-REAR)<=1 or absi(x-DEPOT)<=1 or x>=62) and d<=36
	var noise:=(x*19+z*13+x*z*7)%43
	# Gate, launch marshalling areas, divider barriers and beacon platforms.
	if x>=4 and x<=12 and d<=5:return 3
	if lane<=4 and ((x>=9 and x<=22) or x>=59):return 3
	if x>=12 and x<=18 and absi(d-16)<=1:return 3
	if index>0 and (absi(z-QUAY)<=4 or absi(z-(128-QUAY))<=4) and x>=10 and x<=26:return 3
	if index==1 and absi(d-16)<=1 and absi(x-40)<=4:return 3
	if lateral:return 3
	if d<=4:
		if d<=1 or d==3:return 3
		if index==1:return Sim.GRAVEL if x%11>=6 else 5
		if index==2:return 4
		return Sim.GRAVEL if x in [25,26,41,53] else 1
	if d>=38:
		if (x in [17,18,19] and d<=53) or (d in [51,52,53] and x>=18):
			return 6 if index==0 and absf(x-34.-sin(z*.18)*3)<4 else (Sim.ICE if index==2 and x>26 else 3)
		return _rim(index,x,z,d,noise)
	match index:
		0:
			var stream:=absf(x-34.-sin(z*.18)*3.)
			if stream<3.4:return Sim.SHALLOW if lane<=4 else 0
			if stream<4.5:return 2
			if file:
				if x in [24,25,26,43,44,52]:return 5
				return 3 if lane==3 else 1
			if lane<=1:return 3
			if lane>=6 and noise<6 and cos(x*.34-z*.24)>.18:return 8
			return 7 if noise<5 else 1
		1:
			if file:
				if x in [24,25,26,34,35,36,45,52,53]:return Sim.GRAVEL
				return 5 if sin(x*.36+z*.21)<-.61 else 2
			if lane<=1:return 3
			var hill:=clampi(mini((lane-5)/2,(7-absi(x-29))/2),0,3)
			return hill*20+(5 if hill%2 or noise<5 else 2)
		2:
			if x<23 or x>=56:return 4
			if lane<=4:return Sim.ICE if x>25+roundi(sin(z*.6)*2.) else 4
			if x>=44 and x<=51:return 4
			return 0
	return 1

static func _rim(index:int,x:int,z:int,d:int,noise:int)->int:
	var ridge:=clampi(mini((d-38)/2,(absi(d-52)-2)/2),0,5)
	ridge=mini(ridge,clampi((absi(x-18)-2)/2,0,5))
	match index:
		0:
			var stream:=absf(x-34.-sin(z*.18)*3.)
			if stream<3.4:return 0
			ridge=mini(ridge,maxi(0,floori((stream-4)*.5)))
			if ridge>=3:return ridge*20+(9 if noise<5 else 4)
			return ridge*20+(8 if noise<8 and cos(x*.2+z*.19)>-.2 else 1)
		1:
			if x<28 and x>=8:ridge=mini(ridge,maxi(0,absi(d-52)-5))
			return ridge*20+(5 if ridge%2==1 or noise<6 else 2)
		2:
			if x>26:
				if absi(d-52)<=2 or d>=60 or x in [45,46,47,48,49]:return Sim.ICE
				return 0
			return ridge*20+(9 if ridge>=3 and noise<6 else 4)
	return 1

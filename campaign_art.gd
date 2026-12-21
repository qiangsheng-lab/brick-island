extends RefCounted
## Small landscape illustrations for the six campaign cards. Reuse the
## textures when returning from a mission, without keeping six 3D views.

static var _cache:Dictionary={}

static func texture(index:int)->Texture2D:
	if not _cache.has(index):
		var image:=Image.new()
		if image.load_svg_from_string(_svg(index),2.0)!=OK:return null
		image.generate_mipmaps()
		_cache[index]=ImageTexture.create_from_image(image)
	return _cache[index]

static func _svg(index:int)->String:
	var scene:String
	match index:
		0:scene=_pass()
		1:scene=_granaries()
		2:scene=_fleet()
		3:scene=_fort()
		4:scene=_spring()
		_:scene=_crossing()
	return '<svg xmlns="http://www.w3.org/2000/svg" width="340" height="134" viewBox="0 0 340 134">'+scene+'</svg>'

static func _at(x:int,y:int,s:float,art:String)->String:
	return '<g transform="translate(%d %d) scale(%s)">'%[x,y,str(s)]+art+'</g>'

static func _path(color:String,d:String)->String:
	return '<path fill="#'+color+'" d="'+d+'"/>'

static func _oval(x:int,y:int,rx:int,ry:int,color:String)->String:
	return '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="#%s"/>'%[x,y,rx,ry,color]

static func _rect(x:int,y:int,w:int,h:int,color:String)->String:
	return '<rect x="%d" y="%d" width="%d" height="%d" fill="#%s"/>'%[x,y,w,h,color]

static func _sky(top:String,base:String,x:int,y:int,r:int)->String:
	var sky:='<defs><linearGradient id="sky" x2="0" y2=".58"><stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>'%[top,base]
	sky+='<rect width="340" height="134" fill="url(#sky)"/>'
	sky+=_oval(x,y,r,r,"fff7c4")
	var cloud:=_path("fff5dd","M0 9h11Q15 3 22 5Q33 -6 45 4L53 5L58 8H73L69 10H0Z")
	sky+=_at(28,13,.76,cloud)+_at(213,27,.55,cloud)+_at(261,7,.83,cloud)
	return sky

static func _ridge(far_:String,near_:String)->String:
	return _path(far_,"M0 32L29 28L53 40L77 35L83 29L102 28L125 48L157 40L164 30L177 28L208 53L217 46L225 46L241 29L251 28L273 43L298 37L318 33L340 25V96H0Z")+_path(near_,"M0 43L42 35L50 44L67 48L78 46L106 50L126 42L139 42L159 56L167 57L180 49L204 42L212 42L225 54L262 50L283 33L303 36L319 52L340 48V94H0Z")

static func _flag(blue:bool,reverse:=false)->String:
	var bright:="309dfd" if blue else "ff503c"
	var shade:="1756cb" if blue else "be253c"
	var s:=_path(shade,"M1 -42C11 -46 19 -36 33 -41L28 -29L34 -19C20 -14 14 -25 1 -20Z")
	s+=_path(bright,"M1 -42C10 -46 18 -38 25 -40L23 -23C14 -25 10 -28 1 -24Z")
	s+=_path("fff4ae","M12 -39L18 -33L12 -27L6 -33Z")
	s+=_path("804737","M-2 0V-45H2V0Z")+_rect(-2,-43,1,42,"ffd586")
	s+=_oval(0,-46,3,3,"f8a837")+_oval(-1,-47,2,1,"fff29c")
	return '<g transform="scale(-1 1)">'+s+'</g>' if reverse else s

static func _pine()->String:
	return _rect(-2,-10,4,10,"764342")+_path("17645d","M0 -32L8 -20H5L11 -13H7L14 -5H-14L-7 -13H-11L-5 -20H-8Z")+_path("44a566","M0 -32L-8 -20H-5L-11 -13H-7L-14 -5H-4L1 -14H-3L1 -22H-2Z")

static func _water(y:int,base:String,shine:String)->String:
	var s:=_rect(0,y,340,134-y,base)
	for j in 32:
		s+=_rect((j*103)%337,y+2+(j*11)%(131-y),4+(j*19)%22,1+j%2,shine)
	return s

# Foreshortened hex socket, matching the raised rim on the 3D pieces.
static func _stud(x:int,y:int,light:String,shadow:String,scale_factor:=1.0)->String:
	var cap:=_path(shadow,"M-4 0H4V2L2 4H-2L-4 2Z")
	cap+=_path(light,"M-4 0L-2 -2H2L4 0L2 2H-2Z")
	cap+=_path(shadow,"M-2.2 0L-1.1 -1.1H1.1L2.2 0L1.1 1.1H-1.1Z")
	return _at(x,y,scale_factor,cap)

static func _cliff(x:int,y:int,w:int,stone:Array)->String:
	# The tall columns overlap. Their two side faces have a shared top bevel.
	var s:=_rect(0,0,w,142,stone[0])+_rect(w-12,0,12,142,stone[1])
	s+=_path(stone[2],"M0 0l10 -6h%dL%d 0Z"%[w-4,w])
	s+=_path(stone[1],"M%d 0l6 -6v135l-6 6Z"%w)
	s+=_rect(0,0,w,6,stone[3])+_rect(w-12,0,12,6,stone[4])
	for j in range(10,w-3,11):s+=_stud(j,-4,stone[5],stone[4])
	for i in 4:
		s+=_rect(0,i*21+16,w,2,stone[1])+_rect(i%2*12+6,18+i*21,2,19,stone[1])
	return _at(x,y,1,s)

static func _pass()->String:
	var s:=_sky("71d6fc","fffcc7",184,30,17)+_ridge("a5ddce","61b5b5")
	s+=_water(62,"3ebee0","80ecff")
	s+=_path("f4d083","M0 64H132L184 76L85 113L131 134H0ZM340 63H246L195 69L225 80L134 111L186 134H340Z")
	s+=_path("9ccf55","M0 61H127L159 74L81 97L0 105ZM340 59H265L212 69L251 81L174 111L227 136H340Z")
	var hills:=["648198","43527a","c0ef6f","81bb4c","40905e","e0f978"]
	for pt in [[68,38,45],[32,11,49],[-6,31,55],[95,61,34],[229,45,46],[262,16,64],[307,27,39]]:
		s+=_cliff(pt[0],pt[1],pt[2],hills)
	for pt in [[95,35,.64],[113,58,.66],[238,41,.8],[278,10,.5],[312,12,.57]]:
		s+=_at(pt[0],pt[1],pt[2],_pine())
	# A sandy spit in front of the river carries the blue banners.
	s+=_path("efad58","M0 78L80 79L148 93L123 109L206 134H0Z")
	s+=_path("ffdf91","M0 81L79 79L144 92L122 105L178 122L142 129L0 131Z")
	s+=_rect(179,72,16,2,"8be6ec")+_rect(151,91,10,1,"82ddfe")+_rect(170,85,15,2,"b1fcff")
	for pt in [[150,117,.72],[117,102,.78],[68,117,1.23]]:
		s+=_oval(pt[0]-6,pt[1],11,2,"d68e4a")+_at(pt[0],pt[1],pt[2],_flag(true))
	s+=_at(211,85,.67,_flag(false))+_at(251,111,.96,_flag(false))
	s+=_path("439556","M184 112l5 -9v6l6 -3l-3 6ZM213 119l-4 -9l7 5l4 -7v11Z")
	s+=_cliff(-15,91,65,hills)+_cliff(277,85,77,hills)+_cliff(240,121,59,hills)
	s+=_at(29,86,1.35,_pine())+_at(270,126,1.2,_pine())+_at(319,82,1.4,_pine())
	return s

static func _wheel()->String:
	var s:=_oval(0,0,13,13,"4e343c")+_oval(0,0,10,10,"bb692a")+_oval(0,0,8,8,"714030")
	for a in 4:s+='<g transform="rotate(%d)">'%(45*a)+_rect(-1,-10,2,20,"eaa044")+'</g>'
	return s+_oval(0,0,4,4,"613632")+_oval(-1,-1,3,3,"ffcb56")

static func _bucket()->String:
	var s:=_path("a14c27","M-13 -21L-10 0H10L13 -21Z")+_rect(-8,-21,10,21,"db832e")
	s+=_rect(-12,-17,24,3,"64373a")+_rect(-11,-6,22,3,"64373a")
	s+=_oval(0,-21,13,4,"f9ba58")+_oval(0,-21,11,3,"257d98")+_oval(2,-21,8,2,"52ecf9")
	return s+'<path d="M-10 -18C-13 -38 13 -38 10 -18" fill="none" stroke="#70422e" stroke-width="2"/>'

static func _cart(water:bool)->String:
	var s:=_oval(-6,-2,56,6,"ab633b")+_at(26,-17,.85,_wheel())
	s+=_path("703032","M-34 -31H39L41 -15H-35L-91 -24L-90 -28L-35 -21Z")
	if water:
		for x in [-19,11]:s+=_at(x,-24,1.1,_bucket())
	else:
		for p in [[-4,-49],[-20,-31],[11,-31]]:
			s+=_at(p[0],p[1],1,_rect(-15,-17,31,19,"d47924")+_rect(-15,-17,24,14,"ffcb55")+_rect(-5,-17,4,18,"aa4c26")+_stud(-10,-18,"ffe094","c66a2b")+_stud(4,-18,"ffe094","c66a2b"))
	s+=_rect(-38,-28,79,7,"ca682e")+_rect(-38,-28,79,2,"ffc349")+_rect(-40,-36,6,21,"8c4528")+_rect(31,-36,6,21,"8c4528")
	return s+_at(-7,-14,1.18,_wheel())

static func _granary()->String:
	var s:=_oval(0,-3,44,8,"b96f2f")+_rect(-33,-46,66,42,"9b4425")+_rect(-32,-45,51,40,"ed8931")
	for x in range(-25,26,12):s+=_rect(x,-46,4,44,"933d2c")
	s+=_rect(-33,-26,66,4,"753730")+_rect(-34,-5,68,5,"c66126")
	s+=_rect(-16,-25,20,24,"5a3430")+_rect(-14,-22,15,21,"74392a")
	s+=_oval(0,-46,42,9,"762d2d")+_path("d56b20","M-42 -48L-6 -75H5L42 -48Q0 -33 -42 -48")
	s+=_path("ffb323","M-42 -48L-6 -75H3L15 -42Q-14 -40 -42 -48")
	s+=_path("ffdb42","M-42 -48L-6 -75H-3L-21 -44ZM-12 -43L0 -75L-3 -42Z")
	return s+_stud(0,-79,"ffbe40","a44a26",1.75)

static func _granaries()->String:
	var s:=_sky("ffb94f","fffcd1",198,39,24)+_ridge("f8b260","ce784f")
	s+=_rect(0,59,340,75,"9eae42")
	for j in range(-5,6):
		var x:=180+j*42
		s+=_path("ffce33" if j%2 else "ffe766","M%d 60h22l%d 74h-35Z"%[180+j*24,x-165-j*24])
	s+=_path("c08234","M0 67L160 73L340 63V70L219 82L340 95V134H0Z")
	s+=_path("f4b748","M0 69L139 81L276 68L340 68L205 83L340 102V134H0Z")
	for i in range(8):s+=_rect((i*89)%328,91+i*5,11+i,3,"ffe276")
	s+=_at(133,78,.63,_granary())+_at(40,82,.77,_granary())+_at(84,104,1.06,_granary())
	s+=_at(158,85,.9,_flag(false))+_at(294,72,.98,_flag(true))
	for x in range(110,200,16):
		s+=_rect(x,113,10,18,"c4832e")+_stud(x+5,113,"ffcf51","a8682f")
	s+=_rect(110,119,94,5,"eca128")
	s+=_at(251,125,1.16,_cart(false))
	s+=_at(324,108,1.4,_pine())+_at(2,116,1.54,_pine())
	for x in range(-3,125,17):
		s+=_rect(x,116+x%9,16,20,"d5881a")+_rect(x,116+x%9,16,8,"ffde30")+_stud(x+8,115+x%9,"fff679","d59c1e")
	return s

static func _roof()->String:
	# Upturned tiled eaves with a narrow, gold ridge cap.
	var s:=_path("183457","M-42 -16Q-30 -9 -15 -29H15Q30 -9 42 -16L32 -1H-32Z")
	s+=_path("3881a2","M-42 -16Q-30 -9 -15 -29H12L23 -9H-31Z")
	s+=_path("ffad37","M-42 -16L-31 -10H31L42 -16L39 -8L29 -5H-29L-39 -8Z")
	for x in range(-3,3):
		s+=_path("245376","M%d -27h2l%d 17h-4Z"%[x*5,x*3])
	s+=_rect(-18,-30,36,5,"ffc336")
	return s+_stud(-18,-31,"fff2a0","d6662c")+_stud(18,-31,"fff2a0","d6662c")

static func _pavilion()->String:
	var s:=_rect(-27,-28,54,32,"ad3527")+_rect(-24,-22,39,25,"ffde84")
	for x in range(-21,22,12):s+=_rect(x,-21,4,22,"aa372a")
	return s+_rect(-28,-5,56,7,"692c32")+_at(0,-19,1,_roof())

static func _ship()->String:
	var s:=_oval(0,-1,72,5,"544061")
	s+=_path("4a2541","M-80 -25L-44 -17H60L84 -28L57 -1H-54Z")
	s+=_path("ac352d","M-77 -23L-45 -16H57L82 -26L68 -15L50 -9H-52Z")
	s+=_path("ffac29","M-80 -29L-45 -20H57L84 -32L80 -24L56 -16H-46L-79 -24Z")
	for x in range(-53,54,14):s+=_oval(x,-11,3,3,"ffd065")
	s+=_at(31,-21,.75,_pavilion())+_at(30,-57,.52,_flag(false))
	s+='<path d="M-69 -23L-26 -103L21 -22L-77 -25" fill="none" stroke="#903634" stroke-width="1.5"/>'
	s+=_rect(-29,-106,5,87,"553047")+_at(-26,-91,.39,_flag(false))
	s+=_path("aa2c2b","M-52 -87L-11 -97L1 -31L-61 -26Z")
	s+=_path("ff5432","M-52 -87L-23 -94L-18 -31L-61 -26Z")
	for j in 5:s+=_path("ffb62b","M%d %dl%d %dv3l%d %dZ"%[-52-2*j,-86+13*j,41+4*j,-10+j,-41-4*j,10-j])
	for x in range(-51,13,12):s+=_rect(x,-26,3,7,"8b3035")
	return s+_rect(-55,-27,74,3,"ffb338")

static func _fleet()->String:
	var s:=_sky("e64369","ffce37",230,49,34)+_ridge("eb6b52","ad3b5a")
	s+=_water(68,"454b91","8776a1")
	for i in 11:s+=_rect(193+(i*19)%43,69+i*6,51-i*3,3,"ff9441")
	s+=_at(42,71,.43,_ship())+_at(265,72,.32,_ship())
	s+=_rect(101,126,44,1,"a65b76")+_rect(155,128,29,2,"a65b76")+_rect(67,117,12,1,"c5979e")
	s+=_at(151,122,1.04,_ship())+_at(322,126,.76,_ship())
	s+=_at(14,142,1.40,_flag(true))
	return s+_path("31395f","M0 116L64 140H0ZM340 119L296 134H340Z")

static func _fort()->String:
	var s:=_sky("6fa5f5","fdd5ea",104,48,23)+_ridge("a99fd9","6b7fb5")
	s+=_path("476599","M0 39L30 18L61 51L87 78L116 57L168 78L212 50L237 67L296 15L340 57V136H0Z")
	s+=_path("eff6ff","M11 31L30 18L49 38L26 28L28 38L19 29ZM260 47L296 15L319 39L293 28L278 45L278 36Z")
	s+=_path("344670","M0 66L46 54L90 86L203 88L290 56L315 62L340 45V134H0Z")
	s+=_at(163,58,.80,_pavilion())+_at(163,76,1.13,_pavilion())
	s+=_at(104,79,1.12,_flag(false,true))+_at(221,79,1.12,_flag(false))
	s+=_at(63,89,.64,_pavilion())+_at(269,89,.64,_pavilion())
	var rock:=["748aa3","445078","d8edfd","a8ced7","6788a6","ffffff"]
	for pt in [[40,89,56],[84,77,61],[173,77,67],[233,89,61],[127,77,72]]:
		s+=_cliff(pt[0],pt[1],pt[2],rock)
	for x in range(41,285,18):
		var y:=89 if x<80 or x>234 else 77
		s+=_rect(x,y-10,12,12,"a3c2d4")+_rect(x+9,y-10,3,12,"526286")+_stud(x+5,y-11,"e9fbff","688fa8")
	s+=_path("344165","M144 123V99A19 19 0 1 1 182 99V123Z")
	s+=_path("8c322c","M149 122V99A14 14 0 1 1 177 99V122Z")+_rect(162,86,2,36,"451d38")
	for x in [154,172]:
		for y in [97,105,113]:s+=_oval(x,y,2,2,"ffc439")
	s+=_path("344365","M0 108L47 105L102 113L133 108L163 124L206 111L242 106L311 112L340 93V135H0Z")
	s+=_path("90bdd3","M104 134L145 119H181L216 134Z")+_rect(130,125,65,3,"507599")
	for x in [0,18,51,90,253,307,330]:s+=_at(x,132,.9+(x%5)*.3,_pine())
	return s+_at(60,134,1.06,_flag(true))

static func _spring()->String:
	var s:=_sky("52c5f5","ffdab3",131,32,23)+_ridge("f9c580","f39252")
	s+=_rect(0,62,340,72,"ffdc80")
	s+=_path("f5ac46","M0 82L134 65L103 77L223 72L340 60V134H0Z")
	var rock:=["dc6d36","a54a39","ffe88e","ffb23e","ce612a","fff3ac"]
	for pt in [[-6,13,60],[44,32,40],[64,66,43],[235,38,76],[219,58,54],[270,10,78]]:
		s+=_cliff(pt[0],pt[1],pt[2],rock)
	s+=_path("f7bd5d","M0 80L77 73L113 84L209 81L221 71L292 67L340 92V134H0Z")
	s+=_path("aa802f","M0 99L71 91L127 101L234 91L340 72V134H0Z")
	s+=_path("ffda78","M0 100L59 98L135 110L262 89L340 80V134H0Z")
	s+=_at(203,82,.68,_flag(false,true))+_at(52,82,.87,_flag(true))
	s+=_oval(100,114,95,20,"a8c657")+_oval(100,114,83,16,"29abe1")+_oval(100,116,77,12,"49e2e8")
	s+=_path("64faff","M32 55L51 55L53 76L74 83L76 95L99 103L74 114L48 88L33 78Z")
	s+=_path("e4ffff","M42 55H50L54 76L72 82L77 96L102 104L75 102L66 87L43 79Z")
	s+=_oval(80,110,19,4,"efffff")+_oval(116,118,11,1,"fffac5")
	s+=_rect(16,56,46,5,"924635")+_path("e88629","M24 51L58 52L56 59H23Z")
	s+=_oval(66,105,5,3,"effcff")+_oval(92,106,3,2,"effcff")+_oval(74,101,2,2,"effcff")
	s+=_at(270,116,1.17,_cart(true))+_at(150,130,1.23,_bucket())
	s+=_path("76a54f","M43 134l-8 -16l8 6l6 -13l1 15l7 -5l-4 13Z")
	for x in [307,321,335]:s+=_rect(x,124,14,10,"c7672f")+_stud(x+7,123,"fff8af","a3552b")
	return s+_at(24,109,1.24,_pine())+_at(334,129,1.32,_pine())

static func _crossing()->String:
	var s:=_sky("65c9c5","effad7",226,33,20)+_ridge("a5d9be","74b6a7")
	s+=_water(68,"3e9fad","84d8ce")
	s+=_path("def5dd","M0 54H160L73 57H0ZM132 39H340V44H200ZM0 62H84L110 64H0ZM160 68H340V71H230Z")
	s+=_at(194,71,.46,_ship())
	s+=_path("385b72","M0 64H340V111H266C243 74 208 84 198 107H132C119 82 87 76 64 111H0Z")
	s+=_path("7590a2","M0 57H340V107H272C251 65 201 70 189 104H139C118 63 68 75 55 107H0Z")
	for x in [57,189]:
		s+=_at(x,106,1,'<path d="M-2 1Q32 -63 84 -3" fill="none" stroke="#abcabb" stroke-width="4"/>')
		for j in 7:
			s+='<g transform="translate(%d 118) rotate(%d)">'%[x+40,j*20-60]+_rect(-1,-54,2,9,"50738a")+'</g>'
	s+=_rect(0,56,340,6,"c6e0cb")+_rect(0,65,340,6,"4c7387")
	for x in range(-1,340,19):
		s+=_rect(x,49,12,9,"abcabb")+_rect(x+9,49,3,9,"62838d")+_stud(x+5,49,"d6f2d7","588084")
	for x in [17,164,315]:
		s+=_rect(x-10,75,25,33,"50738a")+_rect(x-9,77,15,29,"96b7b0")+_rect(x-14,103,33,7,"44677e")
	s+=_rect(144,111,32,2,"236d88")+_rect(158,115,26,2,"236d88")
	s+=_at(63,49,.89,_flag(true))+_at(114,49,.67,_flag(true))+_at(251,49,.81,_flag(false,true))
	s+=_at(297,58,.94,_pavilion())+_at(14,57,.74,_pavilion())
	s+=_path("246163","M0 107L45 116L116 134H0ZM340 102L287 123L221 134H340Z")
	for side in 2:
		for j in 12:
			var reed:=_path("a9bd57","M0 0L-9 -23L-2 -15L-1 -39L1 -40L2 -12L11 -24L3 0Z")
			reed+=_rect(-2,-43,4,12,"ffc051")
			s+=_at((1-2*side)*8*j+340*side,135,.61+float((j*5)%9)*.09,reed)
	return s

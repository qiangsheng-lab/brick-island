extends RefCounted
## Lightweight menu art. Reuse the same toy illustrations, campaign card
## and an in-game tank frame without loading a separate 3D world on startup.
const UI=preload("res://shared/ui/ui.gd")
const Campaign=preload("res://shared/ui/campaign_art.gd")
const TONES=["2075e8","e87d16","8650d8","028978"]
const PALE=["e2f3ff","fff0cd","f3e7ff","dcf8f0"]
const LIPS=["9accf1","ffce8d","ceb7f0"]
const HILLS=[
	["86ddff","d8fff1","54d28c","32bb9a"],
	["ffdb89","fff0b8","ffb748","ff9735"],
	["c5b2ff","ffe3ff","ad92f1","9973e5"]]
const ICONS={
	"map":UI.PATHS.map,"code":UI.PATHS.code,
	"bridge":"M2 17h20M3 17 9 7l6 10 5-10M9 7h11M4 17v4m16-4v4M20 7l2 10",
	"range":"M12 2v6m0 8v6M2 12h6m8 0h6M12 4a8 8 0 1 1-.01 0",
	"task0":"M3 8l4-5h10l4 5-9 13zM3 8h18m-13 0 4 13 4-13M8 8l4-5 4 5",
	"task1":UI.PATHS.battle,
	"task2":"M5 21h14l-2-10 3-3V3h-3v3h-3V3h-4v3H7V3H4v5l3 3zM11 21v-5h2v5",
	"task3":"M2 17V6h12v11m0-8h4l4 5v3M8 17h8M8 18a2 2 0 1 0-4 0 2 2 0 1 0 4 0M20 18a2 2 0 1 0-4 0 2 2 0 1 0 4 0",
	"task4":UI.PATHS.map}
const TOYS={"build":"house","people":"cat1","lab":"rover","seek":"cat0","custom":"castle"}
static var _cache:Dictionary={}

static func _svg(key:String,width:int,height:int,content:String,scale_factor:=1.0)->Texture2D:
	var img:=Image.new()
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'%[width,height,width,height]
	if img.load_svg_from_string(svg+content+'</svg>',scale_factor)!=OK:return null
	img.generate_mipmaps()
	_cache[key]=ImageTexture.create_from_image(img)
	return _cache[key]

static func sky()->Texture2D:
	if _cache.has("sky"):return _cache.sky
	return _svg("sky",1440,812,"""
	<defs>
	 <linearGradient id="air" x2="0" y2="1"><stop stop-color="#ccefff"/><stop offset=".52" stop-color="#e6f9ff"/><stop offset="1" stop-color="#ecfbff"/></linearGradient>
	</defs>
	<rect width="1440" height="812" fill="url(#air)"/>
	<g fill="#fff" opacity=".69">
	 <path d="M0 89Q54 75 70 110Q125 97 123 128H130C157 128 157 169 129 169H0Z"/>
	 <path d="M1235 105V94C1235 68 1302 64 1307 92Q1351 81 1350 105H1354C1377 105 1377 138 1354 138H1228C1206 138 1206 105 1228 105Z"/>
	 <path d="M0 327Q37 339 38 355Q109 332 115 381C169 376 166 439 123 439H0Z"/>
	 <path d="M1440 263Q1377 218 1310 264Q1250 245 1245 302C1198 304 1198 368 1242 368H1440Z"/>
	</g>
	<g transform="translate(0 480)">
	 <path fill="#b1e6ff" d="M0 70L64 102 122 77 198 122 276 109 410 175 504 130 692 224 1130 150 1200 74 1292 128 1370 65 1440 30V332H0Z"/>
	 <path fill="#8ed9fa" d="M0 120L124 152 300 130 489 216 721 203 875 244 1120 180 1298 179 1440 81V332H0Z"/>
	 <path fill="#81d3f3" d="M0 215L180 220 542 257 889 233 1280 213 1440 167V332H0Z"/>
	 <path fill="#80d8be" d="M0 159L115 197 271 288 336 332H0ZM1440 142L1311 201 1180 239 1070 332H1440Z"/>
	 <path fill="#62ccad" d="M0 194L229 332H0ZM1440 196L1197 332H1440Z"/>
	 <path fill="none" stroke="white" opacity=".52" stroke-width="5" stroke-linecap="round" d="M312 263h67m18 0h16m-40 35h130m472-18h61m-324 27h63m225-62h44"/>
	</g>""")

static func _hills(index:int)->Texture2D:
	var key:="hills"+str(index)
	if _cache.has(key):return _cache[key]
	var colors:Array=HILLS[index]
	return _svg(key,360,268,"""
	<defs>
	 <linearGradient id="sky" x2=".22" y2="1"><stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>
	</defs>
	<rect width="360" height="268" fill="url(#sky)"/>
	<g fill="white" opacity=".73">
	 <path d="M-5 76h87q17-18-9-20-2-28-31-13-26-22-36 11-21 3-11 22"/>
	 <path d="M279 63h90V41q-21-25-37 0-17-13-30 8-21-4-23 14Z"/>
	</g>
	<circle cx="261" cy="59" r="29" fill="#fff8cc" opacity=".8"/>
	<path d="M43 92l4 11 11 4-11 4-4 11-4-11-11-4 11-4zM306 88l4 9 9 4-9 3-4 10-3-10-10-3 10-4z" fill="white"/>
	<path d="M0 180L50 150 120 188 156 163 194 186 275 157 303 170 360 128V270H0Z" fill="#%s" opacity=".52"/>
	<path d="M0 213Q170 158 360 204V270H0Z" fill="#%s"/>
	<path d="M0 227Q170 177 360 221V270H0Z" fill="#%s"/>
	<path stroke="#fff" stroke-width="4" opacity=".44" stroke-linecap="round" fill="none" d="M10 241h24m2 11h20m247-3h35m-6-15h14"/>
	"""%[colors[0],colors[1],colors[2],colors[2],colors[3]],2)

static func _graphic(parent:Control,texture:Texture2D,rect:Rect2,mode:=TextureRect.STRETCH_SCALE)->TextureRect:
	var pic:=TextureRect.new()
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic.texture=texture
	pic.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=mode
	pic.position=rect.position
	pic.size=rect.size
	parent.add_child(pic)
	return pic

static func _frame(parent:Control,rect:Rect2,color:String,radius:int,clip:bool)->Panel:
	var box:=Panel.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.position=rect.position
	box.size=rect.size
	box.add_theme_stylebox_override("panel",UI.box(color,radius))
	# Only edge-to-edge art needs the rounded mask and its screen copy.
	if clip:box.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	parent.add_child(box)
	return box

# Only the six small, fixed menu illustrations live between visits. Pages,
# saved builds and the full-size launch cover are never retained here.
static func _illustration(id:String)->Texture2D:
	var key:="toy/"+id
	if not _cache.has(key):_cache[key]=load("res://assets/seek/"+id+".png")
	return _cache[key]

static func _toy(box:Panel,id:String,x:float,bottom:float,width:float):
	var pic:=_illustration(id)
	var w:=width*box.size.x
	var h:=w*pic.get_height()/pic.get_width()
	_graphic(box,pic,Rect2(x*box.size.x,(1.0-bottom)*box.size.y-h,w,h))

static func scene(parent:Control,index:int,rect:Rect2):
	var box:=_frame(parent,rect,PALE[index],25,true)
	_graphic(box,_hills(index),Rect2(Vector2.ZERO,box.size))
	match index:
		0:
			_toy(box,"pine",.55,.23,.48)
			_toy(box,"house",.05,.06,.84)
		1:_toy(box,"rover",.08,.05,.84)
		2:
			_toy(box,"castle",.02,.09,.83)
			_toy(box,"cat0",.62,.04,.34)

static func picture(parent:Control,id:String,index:int,rect:Rect2,chip:=false):
	var full:=id in ["armor","campaign"]
	var box:=_frame(parent,rect,PALE[index],15 if chip else 18,full)
	var area:=Rect2(Vector2.ZERO,box.size)
	if id in ICONS:
		if not _cache.has(id):
			var path:='<path fill="none" stroke="white" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" d="%s"/>'%ICONS[id]
			_svg(id,24,24,path,8)
		var pic:=_graphic(box,_cache[id],area.grow(-.23*minf(area.size.x,area.size.y)),TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		pic.modulate=Color(TONES[index])
	elif full:
		var cover:Texture2D=Campaign.texture(2) if id=="campaign" else load("res://assets/armor_menu.png")
		_graphic(box,cover,area,TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	else:
		var texture:=_illustration(TOYS.get(id,"house"))
		_graphic(box,texture,area,TextureRect.STRETCH_KEEP_ASPECT_CENTERED)

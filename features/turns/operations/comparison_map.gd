extends Control
## Twin maps align on the same terrain. Accent only the changed routes.
## Do not plot red orders or invisible red vehicles in a comparison.
const Arena=preload("res://core/turns/operations/arena.gd")
const LAND=["509ecf","acd88d","ecca84","f7e4b8","e8f4fc","b49272","b58652","b7dc90","4d9977",
	"848e98","778497","b78769","ddb573","d2b27a","966853","8393ad","79c6df","bec5c8","bde3f1"]
var a:Arena
var t:Dictionary
var highlight:Array
var ink:Color
var terrain:Texture2D

static func chart(area:Arena)->Texture2D:
	var n:=area.n
	var image:=Image.create(n,n,false,Image.FORMAT_RGB8)
	var palette:=LAND.map(func(hex):return Color(hex))
	for i in n*n:
		var tile:=int(area.board.tiles[i])
		var tint:Color=palette[tile%20] if tile%20<palette.size() else Color("cfcfcf")
		image.set_pixel(i%n,i/n,tint.darkened(.055*(tile/20)))
	return ImageTexture.create_from_image(image)

func _init(map:Arena,texture:Texture2D,turn:Dictionary,changes:Array,trial:bool):
	a=map
	terrain=texture
	t=turn
	highlight=changes
	ink=Color("007d61" if trial else "1056b8")
	custom_minimum_size.y=147
	size_flags_horizontal=SIZE_EXPAND_FILL
	texture_filter=TEXTURE_FILTER_NEAREST
	mouse_filter=MOUSE_FILTER_IGNORE

func _pos(cell:int)->Vector2:
	return (Vector2(a.grid.xy(cell))+Vector2.ONE*.5)*size/a.n

func _dot(pos:Vector2,tint:Color,r:float):
	draw_circle(pos,r+1.5,Color.WHITE)
	draw_circle(pos,r,tint)

func _draw():
	draw_texture_rect(terrain,Rect2(Vector2.ZERO,size),false)
	if a.transport():
		for cell in a.bays[0]:draw_rect(Rect2(_pos(cell)-size/(2.*a.n),size/a.n),Color("06cbd7c0"))
	for side in 2:
		var pos:=_pos(a.board.marks[side])
		draw_rect(Rect2(pos-Vector2.ONE*6,Vector2.ONE*12),Color("124da3" if side==0 else "ce4431"))
	for j in 3:
		var where:=_pos(a.posts[j])
		var owner:int=t.after.owners[j]
		var hue:=Color("e3a120" if owner<0 else ("195bc2" if owner==0 else "cb4329"))
		draw_arc(where,10,0,TAU,24,Color.WHITE,5,true)
		draw_arc(where,10,0,TAU,24,hue,2.5,true)
	for id in t.after.seen[0]:_dot(_pos(t.after.cells[id]),Color("e54c33"),3.7)
	for id in 5:
		if id not in highlight and t.after.life[id]:_dot(_pos(t.after.cells[id]),Color("537486"),3.)
	for id in highlight:
		var path:=PackedVector2Array()
		var last:=-1
		for cell in t.paths[id]:
			if cell!=last:path.append(_pos(cell))
			last=cell
		if path.size()>1:
			draw_polyline(path,Color.WHITE,6,true)
			draw_polyline(path,ink,3,true)
			_dot(path[0],Color("ffb022"),3.6)
		_dot(path[-1],ink,6.)
		if not t.after.life[id]:
			for pole in [-1,1]:
				var v:=Vector2(pole,1)*3
				draw_line(path[-1]-v,path[-1]+v,Color.WHITE,2.,true)

extends RefCounted
## Shared, touch-sized choices. The atlases are baked from the playable models
## and landscapes so opening a picker costs no extra 3D viewports on a tablet.
const UI=preload("res://shared/ui/ui.gd")
const Bricks=preload("res://core/building/model_presets.gd")
const MODEL_ART="res://assets/models.png"
const LAND_ART="res://assets/landscapes.png"
const ROAD_ART="res://assets/tracks.png"
const DECOR=["双塔城门","海角灯塔","松林小屋","飞翼滑翔机"]
const MODEL_INFO={
	"极地探险车":["双履带","e6f3ff"],"闪电越野车":["轻型轮式","fff0e8"],
	"双塔城门":["建筑","e9edf8"],"齿轮实验车":["齿轮减速","def8f5"],
	"云梯消防车":["六轮救援","ffedeb"],"矿山运载车":["重型轮式","fff3d6"],
	"青蛙迷你车":["小轮短车身","e6f7df"],"雪豹推土机":["履带工程","e7f4fd"],
	"星际探测车":["履带探险","eee9ff"],"海角灯塔":["建筑","e5f5ff"],
	"松林小屋":["建筑","eef6e2"],"飞翼滑翔机":["静态展示","e8edff"]
}

static func preview(path:String,slot:int)->AtlasTexture:
	var frame:=AtlasTexture.new()
	if not ResourceLoader.exists(path):return frame
	frame.atlas=load(path)
	var dimensions:=Vector2(320,240) if path==MODEL_ART else Vector2(384,216)
	var columns:=3 if path==ROAD_ART else 4
	frame.region=Rect2(Vector2(slot%columns,floori(float(slot)/columns))*dimensions,dimensions)
	frame.filter_clip=true
	return frame

static func grid(parent:Control,count:int,gap:=12)->GridContainer:
	var g:=GridContainer.new()
	g.columns=count
	g.add_theme_constant_override("h_separation",gap)
	g.add_theme_constant_override("v_separation",gap)
	parent.add_child(g)
	return g

static func card(parent:Control,title:String,detail:String,art:Texture2D,callback:Callable,
		dim:Vector2,bg:="edf5ff",active:=false,side:=false)->Button:
	var b:=UI.btn(title,callback,"white",20)
	b.custom_minimum_size=dim
	b.add_theme_font_override("font",UI.BOLD)
	parent.add_child(b)
	var left:=122 if side else 0
	var bottom:=58
	for state in ["normal","hover","pressed"]:
		var s:=UI.box(bg,16)
		if state!="normal" or active:
			s.border_color=Color(UI.BLUE if active or state=="pressed" else "9bc3ff")
			s.set_border_width_all(3)
		s.set_content_margin_all(0)
		s.content_margin_left=left
		s.content_margin_top=12 if side else dim.y-bottom
		s.content_margin_bottom=29
		b.add_theme_stylebox_override(state,s)
	var pic:=TextureRect.new()
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic.texture=art
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.add_child(pic)
	if side:UI.place(pic,10,8,112,dim.y-16)
	else:UI.place(pic,8,8,dim.x-16,dim.y-bottom-10)
	var note:=UI.label(detail,15,"3d5874")
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(note)
	UI.place(note,left,dim.y-30,dim.x-left,23)
	return b

static func models(parent:Control,pick:Callable,group:="all"):
	var items:=Bricks.presets()
	var rows:=grid(parent,4,14)
	# Keep all driveable models together even when atlas slots follow the
	# older catalogue order. Hiding an item must not shift the other images.
	for prop in [false,true]:
		if (prop and group=="cars") or (not prop and group=="decor"): continue
		var names:=items.keys()
		for i in names.size():
			var key:String=names[i]
			if (key in DECOR)!=prop:continue
			var info:Array=MODEL_INFO[key]
			var tip:="%s    ·    %d 颗"%[info[0],items[key].size()]
			card(rows,key,tip,preview(MODEL_ART,i),pick.bind(key,items[key]),Vector2(237,183),info[1])

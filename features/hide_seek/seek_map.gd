extends RefCounted
## Per-profile hide-and-seek scenery. Only pictures are shared with the board:
## neither a live reference to a saved work nor any hidden cat positions.
const UI=preload("res://shared/ui/ui.gd")
const Assembly=preload("res://shared/rendering/assembly.gd")
const Bricks=preload("res://shared/rendering/bricks.gd")
const LAND=["pine","house","rover","castle"]
const ORIGINAL=[1,0,2,3,2,3,0,1,0,1,3,2]
const COLORS=["dfeaf5","fd5d61","ffa630","ffe052","32bc8c","3181ef","9554ec","f9fcff","303f61"]
const HEART=[0,1,1,0,1,1,0, 1,1,7,1,1,1,1, 1,1,1,1,1,1,1, 0,1,1,1,1,1,0, 0,0,1,1,1,0,0, 0,0,0,1,0,0,0]
const FRAME=Vector2i(320,224)
const FIRST_WORK=5
# A translucent relief sits on the chosen color in the editor and board.
# The same paths are embedded in the player's custom tile thumbnail.
const SOCKET="""
<path fill="#14294d" opacity=".26" d="M-6 0l3 5h6l3-5v2L3 7h-6l-3-5Z"/>
<path fill="white" opacity=".37" fill-rule="evenodd" d="M-6 0l3-5h6l3 5-3 5h-6ZM-3 0l1.5-2.5h3L3 0 1.5 2.5h-3Z"/>
<path fill="white" opacity=".57" d="M-6 0l3-5h6l.5.9h-6L-5.4 1Z"/>
<path fill="#13254a" opacity=".38" d="M-3 0l1.5-2.5h3L3 0 1.5 2.5h-3Z"/>
<path fill="#10244b" opacity=".3" d="M-3 0l1.5-2.5h3L3 0 2.5 1 1.3-1h-2.6L-2.5 1Z"/>
"""
static var _socket:Texture2D
var host
var tiles:Array
var pattern:Array
var _pictures:Array
var _textures:Dictionary={}
var _editing:=false

func setup(controller):
	host=controller
	discard()

static func _indices(data:Variant,maximum:int,fallback:Array)->Array:
	if not data is Array or data.size()!=fallback.size(): return fallback.duplicate()
	var result:=[]
	for value in data:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value<0 or value>maximum or int(value)!=value:
			return fallback.duplicate()
		result.append(int(value))
	return result

func begin_edit():
	discard()
	_editing=true

func discard():
	_editing=false
	_textures.clear()
	_pictures=[]
	var saved=host.progress("seek_map")
	if not saved is Dictionary: saved={}
	pattern=_indices(saved.get("pattern"),COLORS.size()-1,HEART)
	if pattern.count(0)==pattern.size(): pattern=HEART.duplicate()
	var images=saved.get("pictures")
	if images is Array and images.size()<=ORIGINAL.size():
		for record in images:
			_pictures.append(record if _valid(record) else {})
	tiles=_indices(saved.get("tiles"),FIRST_WORK+_pictures.size()-1,ORIGINAL)
	for i in tiles.size():
		if tiles[i]>=FIRST_WORK and _pictures[tiles[i]-FIRST_WORK].is_empty():
			tiles[i]=ORIGINAL[i]

func set_tile(index:int,kind:int):
	if _editing and index>=0 and index<tiles.size() and kind>=0 and kind<FIRST_WORK+_pictures.size():
		tiles[index]=kind

func reset_tiles():
	if _editing: tiles=ORIGINAL.duplicate()

func commit():
	if not _editing: return
	# Keep only the distinct pictures actually stamped on the twelve squares.
	var used:=[]
	var packed:=[]
	for kind in tiles:
		if kind>=FIRST_WORK:
			var record:Dictionary=_pictures[kind-FIRST_WORK]
			if not used.has(record): used.append(record)
			kind=FIRST_WORK+used.find(record)
		packed.append(kind)
	host.save_progress("seek_map",{"tiles":packed,"pattern":pattern.duplicate(),"pictures":used})
	discard()

static func _valid(record:Variant)->bool:
	if not record is Dictionary or record.size()!=2 or not record.get("png") is String or not record.get("hash") is String: return false
	var encoded:String=record.png
	# PNG signature and IHDR dimensions (320 by 224), checked before decoding.
	return encoded.length()>=40 and encoded.length()<=400000 and encoded.begins_with("iVBORw0KGgoAAAANSUhEUgAAAUAAAADg") and encoded.sha256_text()==record.hash

func texture(kind:int)->Texture2D:
	if _textures.has(kind): return _textures[kind]
	var tex:Texture2D
	if kind>=0 and kind<LAND.size():
		tex=load("res://assets/seek/"+LAND[kind]+".png")
	elif kind==4:
		tex=ImageTexture.create_from_image(_pattern_image(pattern))
	elif kind>=FIRST_WORK and kind<FIRST_WORK+_pictures.size():
		var pic:Dictionary=_pictures[kind-FIRST_WORK]
		if not pic.is_empty():
			var img:=Image.new()
			if img.load_png_from_buffer(Marshalls.base64_to_raw(pic.png))==OK and img.get_size()==FRAME:
				tex=ImageTexture.create_from_image(img)
	if not tex: return texture(0)
	_textures[kind]=tex
	return tex

static func socket()->Texture2D:
	if not _socket:
		var img:=Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="-6 -5 12 12">'+SOCKET+'</svg>')
		img.fix_alpha_edges()
		img.generate_mipmaps()
		_socket=ImageTexture.create_from_image(img)
	return _socket

static func _pattern_image(pixels:Array)->Image:
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="160" height="112"><ellipse cx="81" cy="103" rx="53" ry="7" fill="#174862" opacity=".16"/>'
	# Neighboring blocks meet flush. Draw every front face over the side
	# walls so no rear bevel covers the socket in an adjacent column or row.
	var faces:=""
	for i in 42:
		if not pixels[i]: continue
		var group:='<g transform="translate(%d %d)" fill="#%s">'%[21+(i%7)*16,10+floori(i/7.0)*16,COLORS[pixels[i]]]
		svg+=group+'<path d="M0 2 7 -5H20L22 -3V10L15 16H2L0 14Z"/>'
		svg+='<path fill="white" opacity=".4" d="M0 2 7 -5H20L22 -3 16 2 14 0H2Z"/>'
		svg+='<path fill="#222b49" opacity=".28" d="M16 2 22 -3V10L16 15Z"/></g>'
		faces+=group+'<path d="M0 2 2 0H14L16 2V14L14 16H2L0 14Z"/>'
		faces+='<g transform="translate(8 7) scale(.9)">'+SOCKET+'</g></g>'
	var img:=Image.new()
	img.load_svg_from_string(svg+faces+"</svg>",2.0)
	return img

func _paint_cell(b:Button,color:int):
	var tone:=Color(COLORS[color])
	var style:=UI.box(COLORS[color],10,"c5d9ec",1)
	style.border_width_bottom=5
	style.border_color=tone.darkened(.17)
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,style)
	b.get_child(0).visible=color>0

func _ink_button(b:Button,color:int,chosen:bool):
	var style:=UI.box(COLORS[color],14,"215ccc" if chosen else "c7d9ea",4 if chosen else 1)
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,style)
	b.icon=UI.icon("close" if not color else "ok",22) if chosen or not color else null
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color"]:
		b.add_theme_color_override(state,Color.WHITE if color in [1,4,5,6,8] else Color(UI.NAVY))

func edit_pattern(callback:Callable):
	if not _editing: return
	var column:VBoxContainer=host.popup("拼一块专属积木",628)
	column.add_child(UI.label("先选颜色，再点格子。选叉号可以擦掉一颗积木。",18,"53708d"))
	var pixels:=pattern.duplicate()
	var pen:={"color":1}
	var grid:=GridContainer.new()
	grid.columns=7
	grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	column.add_child(grid)
	var palette:=UI.hbox(8)
	palette.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	column.add_child(palette)
	var actions:=UI.hbox(12)
	column.add_child(actions)
	var done:=UI.btn("完成",func():
		pattern=pixels.duplicate()
		_textures.erase(4)
		host.close_dialog()
		callback.call(4),"primary")
	for i in pixels.size():
		var b:=UI.btn("",Callable())
		b.name="Pixel"+str(i)
		b.accessibility_name="积木格 "+str(i+1)
		b.custom_minimum_size=Vector2(60,56)
		grid.add_child(b)
		var cap:=TextureRect.new()
		cap.texture=socket()
		cap.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(cap)
		UI.place(cap,13,9,34,34)
		_paint_cell(b,pixels[i])
		b.pressed.connect(func():
			pixels[i]=pen.color
			_paint_cell(b,pen.color)
			done.disabled=pixels.count(0)==pixels.size())
	for i in COLORS.size():
		var b:=UI.btn("",func():
			pen.color=i
			for j in COLORS.size():
				_ink_button(palette.get_child(j),j,j==i))
		b.name="Ink"+str(i)
		b.accessibility_name=["橡皮","红色","橙色","黄色","青绿","蓝色","紫色","白色","深蓝"][i]
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size=Vector2(54,54)
		_ink_button(b,i,i==1)
		palette.add_child(b)
	actions.add_child(UI.btn("清空",func():
		pixels.fill(0)
		for b in grid.get_children(): _paint_cell(b,0)
		done.disabled=true,"soft"))
	actions.add_child(UI.btn("取消",host.close_dialog,"soft"))
	actions.add_child(done)
	for b in actions.get_children():
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=54

# Render only one selected work at a time, and freeze it as a transparent image
# before dropping the temporary scene. The board itself is entirely 2D.
func _render(parts:Array,holder:Control)->Image:
	if DisplayServer.get_name()=="headless" or parts.size()>420:
		return _silhouette(parts)
	var vp:=SubViewport.new()
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.size=FRAME
	vp.msaa_3d=Viewport.MSAA_2X
	holder.add_child(vp)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("edf6ff")
	camera.environment.ambient_light_energy=.82
	vp.add_child(camera)
	var key:=DirectionalLight3D.new()
	key.light_energy=1.0
	key.rotation_degrees=Vector3(-58,12,0)
	vp.add_child(key)
	var dims:=Assembly.bounds(parts).size*Vector3(1,Assembly.UNIT,1)+Vector3.UP*.22
	var target:=Vector3.UP*dims.y*.5
	camera.look_at_from_position(target+Vector3(115,70,88),target)
	camera.size=1.06*maxf(camera.basis.x.abs().dot(dims)*.7,camera.basis.y.abs().dot(dims))
	vp.add_child(Assembly.make(parts))
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp) or not vp.is_inside_tree(): return null
	var image:=vp.get_texture().get_image()
	vp.queue_free()
	if image==null or image.is_invisible(): return _silhouette(parts)
	image.convert(Image.FORMAT_RGBA8)
	return image

# Dense builds retain their colors and silhouette without thousands of meshes.
static func _silhouette(parts:Array)->Image:
	var svg:=PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="320" height="224">'])
	var bounds:=Assembly.bounds(parts)
	var origin:=bounds.get_center()
	var extent:=bounds.size
	var scale:=minf(296/(extent.x+extent.z),208/((extent.x+extent.z)*.42+extent.y*Assembly.UNIT))
	var draw:=[]
	for p in parts:
		var box:=Assembly.grid(p)
		var mid:=box.get_center()-origin
		var x:=160+(mid.x-mid.z)*scale
		var y:=112+((mid.x+mid.z)*.42-mid.y*Assembly.UNIT)*scale
		var a:=box.size.x*scale
		var b:=box.size.z*scale
		var h:=box.size.y*scale*Assembly.UNIT
		var c:=Color(p.c)
		var px:=x+.5*(b-a)
		var py:=y-.21*(a+b)-.5*h
		var s:='<g transform="translate(%.2f %.2f)">'%[px,py]
		s+='<path fill="#%s" d="M0 0l%f %f %f %f %f %fZ"/>'%[c.lightened(.18).to_html(false),a,.42*a,-b,.42*b,-a,-.42*a]
		s+='<path fill="#%s" d="M%f %fl%f %fv%fl%f %fZ"/>'%[c.to_html(false),-b,.42*b,a,.42*a,h,-a,-.42*a]
		s+='<path fill="#%s" d="M%f %fl%f %fv%fl%f %fZ"/></g>'%[c.darkened(.25).to_html(false),a,.42*a,-b,.42*b,h,b,-.42*b]
		draw.append([mid.x+mid.z+mid.y*Assembly.UNIT,s])
	draw.sort_custom(func(a,b): return a[0]<b[0])
	for row in draw: svg.append(row[1])
	svg.append("</svg>")
	var image:=Image.new()
	image.load_svg_from_string("".join(svg))
	return image

func _remember(image:Image)->int:
	var encoded:=Marshalls.raw_to_base64(image.save_png_to_buffer())
	var record:={"png":encoded,"hash":encoded.sha256_text()}
	var slot:=_pictures.find(record)
	if slot<0:
		for i in _pictures.size():
			if not tiles.has(FIRST_WORK+i):
				slot=i
				break
		if slot<0:
			slot=_pictures.size()
			_pictures.append(record)
		else: _pictures[slot]=record
	var kind:=FIRST_WORK+slot
	_textures[kind]=ImageTexture.create_from_image(image)
	return kind

func _show_work(state:Dictionary,work:Dictionary,index:int):
	state.index=index
	state.image=null
	state.done.disabled=true
	state.preview.texture=null
	for i in state.list.get_child_count():
		UI.skin(state.list.get_child(i),"primary" if i==index else "soft",18)
	var parts=work.get("parts")
	state.title.text=str(work.get("title","当前作品")).left(13)
	if not parts is Array or parts.is_empty():
		state.note.text="这个作品还没有积木"
		return
	state.note.text="正在生成预览…"
	var picture:=await _render(parts,state.preview)
	if not is_instance_valid(state.preview) or not state.preview.is_inside_tree() or state.index!=index: return
	if not picture:
		state.note.text="无法预览，请换一件作品"
		return
	state.image=picture
	state.preview.texture=ImageTexture.create_from_image(picture)
	state.note.text="%d 颗零件"%parts.size()
	state.done.disabled=false

func pick_work(callback:Callable):
	if not _editing: return
	var column:VBoxContainer=host.popup("用我的作品做藏身处",850)
	column.add_child(UI.label("选一件作品，再点地图放置。以后修改原作不会改变这里的图片。",18,"53708d"))
	var row:=UI.hbox(20)
	column.add_child(row)
	var card:=UI.panel("e6f4ff",14,18)
	row.add_child(card)
	var left:=UI.vbox(8)
	card.add_child(left)
	var preview:=TextureRect.new()
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.custom_minimum_size=FRAME
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(preview)
	var title:=UI.label("",20,UI.NAVY,true)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(title)
	var note:=UI.label("",17,"587792")
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(note)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var list:=UI.vbox(8)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var state:={"index":-1,"image":null,"title":title,"note":note,"preview":preview,"list":list}
	var done:=UI.btn("用这个作品",func():
		if not state.image: return
		var kind:=_remember(state.image)
		host.close_dialog()
		callback.call(kind),"primary")
	state.done=done
	done.custom_minimum_size.y=56
	column.add_child(done)
	var entries:Array=host.saved_versions()
	for i in range(entries.size()+1):
		var work:Dictionary=host.data if i==0 else entries[i-1].work
		var label:="工坊当前作品" if i==0 else str(entries[i-1].name).left(11)+"  "+str(entries[i-1].stamp).substr(5,11)
		var b:=UI.btn(label,_show_work.bind(state,work,i),"soft",18)
		b.clip_text=true
		b.custom_minimum_size.y=53
		list.add_child(b)
	_show_work(state,host.data,0)

extends RefCounted
## The same recessed hex fitting seen head-on in a girder or from above
## on a cargo block. Keep the caller's local projection and rotation.

static func _hex(c:Vector2,r:float,h:float)->PackedVector2Array:
	return PackedVector2Array([
		c+Vector2(-r,0),c+Vector2(-r*.5,-h),c+Vector2(r*.5,-h),
		c+Vector2(r,0),c+Vector2(r*.5,h),c+Vector2(-r*.5,h)])

static func paint(canvas:CanvasItem,c:Vector2,r:float,tint:Color,tilted:=false):
	var h:=r*(.48 if tilted else .866)
	var depth:=r*.44 if tilted else 1.8
	var shadow:=tint.darkened(.34)
	var rim:=tint.lightened(.42)
	var face:=tint.lightened(.08)
	var hole:=tint.darkened(.56)
	canvas.draw_colored_polygon(_hex(c+Vector2(0,depth),r,h),shadow)
	canvas.draw_polygon(_hex(c,r,h),PackedColorArray([rim,rim,rim,face,face,face]))
	canvas.draw_polygon(_hex(c,r*.52,h*.52),PackedColorArray([hole,hole,hole,shadow,shadow,shadow]))

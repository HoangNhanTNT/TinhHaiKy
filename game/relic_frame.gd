extends StyleBox

var enamel := Color("#23344c")
var metal := Color("#cdab72")
var panel := false

static func make(fill: Color, rim: Color, padding := 9, large := false) -> StyleBox:
	var style := new()
	style.enamel = fill
	style.metal = rim
	style.panel = large
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style

static func contour(r: Rect2, cut: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a+Vector2(0,cut)])

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 4 or rect.size.y < 4: return
	var cut := minf(11 if panel else 7, minf(rect.size.x,rect.size.y)*.2)
	var points := contour(rect.grow(-1),cut)
	var upper := enamel.lightened(.12)
	var lower := enamel.darkened(.28)
	RenderingServer.canvas_item_add_polygon(canvas,points,PackedColorArray([upper,upper,upper,lower,lower,lower,lower,upper]))
	points.append(points[0])
	RenderingServer.canvas_item_add_polyline(canvas,points,PackedColorArray([metal]),1.5,true)
	var fine := contour(rect.grow(-3),maxf(1,cut-2))
	fine.append(fine[0])
	RenderingServer.canvas_item_add_polyline(canvas,fine,PackedColorArray([Color(metal,.28)]),1,true)
	for sign_x in [-1,1]:
		var x: float = rect.get_center().x + sign_x*(rect.size.x*.5-6)
		var y: float = rect.get_center().y
		RenderingServer.canvas_item_add_polygon(canvas,PackedVector2Array([Vector2(x-1.5,y),Vector2(x,y-3),Vector2(x+1.5,y),Vector2(x,y+3)]),PackedColorArray([metal]))

static func heading(label: Label) -> void:
	var typeface := SystemFont.new()
	typeface.font_names = PackedStringArray(["Times New Roman","Noto Serif","DejaVu Serif","serif"])
	typeface.font_weight = 700
	label.add_theme_font_override("font",typeface)


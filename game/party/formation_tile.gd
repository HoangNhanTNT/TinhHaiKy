extends Button

signal dropped(id: String, target: int)
var hero_id := ""
var slot := -1
var board: Control

func _get_drag_data(_at: Vector2) -> Variant:
	if hero_id=="": return null
	var preview := Label.new()
	preview.text=text
	set_drag_preview(preview)
	return {"crew_board":board,"hero":hero_id}

func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
	return slot>=0 and payload is Dictionary and payload.get("crew_board")==board and payload.has("hero")

func _drop_data(at: Vector2, payload: Variant) -> void:
	if _can_drop_data(at,payload): dropped.emit(payload.hero,slot)

var selected_slot := false

func _draw() -> void:
	if slot<0: return
	var middle:=Vector2(size.x*.5,size.y-23)
	var half:=minf(43,size.x*.43)
	var points:=PackedVector2Array([middle+Vector2(-half,0),middle+Vector2(-half+7,-8),
		middle+Vector2(half-7,-8),middle+Vector2(half,0)])
	var lit:=selected_slot or is_hovered() or has_focus()
	draw_colored_polygon(points,Color("#ad824d65") if lit else Color("#38253265"))
	points.append(points[0])
	draw_polyline(points,Color("#fff2ac") if lit else Color("#cba666"),2 if lit else 1,true)

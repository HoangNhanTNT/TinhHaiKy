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

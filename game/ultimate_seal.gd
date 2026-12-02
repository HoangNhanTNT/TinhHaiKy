extends Button

var glyph: Texture2D
var charge := 0.0
var automatic := false
var interrupting := false

func _ready() -> void:
	custom_minimum_size = Vector2(72,68)
	flat = true
	accessibility_name = "Tuyệt kỹ"
	tooltip_text = "Kích hoạt tuyệt kỹ khi đủ năng lượng ở chế độ thủ công"
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())

func update_meter(amount: float, auto_cast: bool, boss_warning := false) -> void:
	if not is_equal_approx(charge,amount) or automatic!=auto_cast or interrupting!=boss_warning:
		charge = amount
		automatic = auto_cast
		interrupting = boss_warning
		accessibility_name = "Ngắt chiêu" if boss_warning else "Tuyệt kỹ"
		tooltip_text = "Dùng tuyệt kỹ đang sẵn sàng để ngắt đòn boss" if boss_warning else "Tích năng lượng để dùng tuyệt kỹ"
		queue_redraw()

func _draw() -> void:
	var center := Vector2(size.x*.5,29)
	var ring := Color("#ffe496") if not disabled else Color("#bb985c")
	if interrupting and not disabled: ring = Color("#ff885e")
	draw_circle(center,27,Color("#192233"),true,-1,true)
	draw_arc(center,27,0,TAU,48,ring,2,true)
	draw_arc(center,24,0,TAU,48,Color("#5b504a"),3,true)
	if charge > 0: draw_arc(center,24,-PI/2,-PI/2+TAU*charge,48,Color("#86eadb") if automatic else Color("#ffe094"),3,true)
	if glyph:
		draw_texture_rect(glyph,Rect2(center-Vector2(18,18),Vector2(36,36)),false,Color.WHITE if not disabled else Color("#c1b49e"))
	var pos := Vector2(0,size.y-2)
	draw_string_outline(ThemeDB.fallback_font,pos,accessibility_name,HORIZONTAL_ALIGNMENT_CENTER,size.x,13,4,Color("#131a29"))
	draw_string(ThemeDB.fallback_font,pos,accessibility_name,HORIZONTAL_ALIGNMENT_CENTER,size.x,13,Color("#fff1cf"))
	if has_focus(): draw_arc(center,29,0,TAU,48,Color.WHITE,1,true)


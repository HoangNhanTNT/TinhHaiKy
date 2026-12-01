extends RefCounted

const Rim = preload("res://game/relic_frame.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const GOLD := Color("#f5cc83")
const MINT := Color("#86e0d1")
const SOFT := Color("#aec4ce")
const INK := Color("#eef3f5")
const PANEL := Color("#142937")

static func frame(fill: Color, edge: Color, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		s.set_content_margin(side, pad)
	return s

static func label(parent: Control, value: String, pt := 16, tint := INK, centered := false) -> Label:
	var l := Label.new()
	l.text = value
	if pt>=20: Rim.heading(l)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", pt)
	l.add_theme_color_override("font_color", tint)
	if centered: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

static func column(parent: Control, gap := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	return box

static func action(parent: Control, title: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", Rim.make(Color("#78532e") if primary else Color("#24374a"), GOLD if primary else Color("#ac9368"), 9))
	b.add_theme_stylebox_override("hover", Rim.make(Color("#375061"), GOLD, 9))
	b.add_theme_stylebox_override("pressed", Rim.make(Color("#58462e"), GOLD, 9))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func picture(parent: Control, id: String, height: float) -> TextureRect:
	var texture := TextureRect.new()
	texture.texture = Catalog.portrait(id)
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.custom_minimum_size.y = height
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(texture)
	return texture

static func card(parent: Control, entry: Dictionary, level: int, height: float, status := "") -> PanelContainer:
	var rim := Catalog.tint(entry.rank)
	var panel := PanelContainer.new()
	var style := frame(PANEL.lerp(rim, .11), rim.darkened(.2), 7)
	if int(Catalog.initial(entry.rank)) >= 4:
		style.set_border_width_all(2)
		style.shadow_color = Color(rim, .48)
		style.shadow_size = 5
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var body := column(panel, 1)
	label(body, "◆  " + entry.rank, 14, rim, true)
	picture(body, entry.id, height)
	label(body, entry.name, 18, INK, true)
	label(body, entry.job, 13, SOFT, true)
	label(body, Catalog.badge(level) + "  " + Catalog.evolution(level), 14, Catalog.badge_color(level), true)
	if not status.is_empty(): label(body, status, 13, MINT, true)
	var rim_art:=NinePatchRect.new()
	rim_art.texture=preload("res://art/guild/legend-frame.png") if Catalog.initial(entry.rank)>=4 else preload("res://art/guild/frame.png")
	rim_art.draw_center=false
	rim_art.modulate=Color(rim,.82)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: rim_art.set_patch_margin(side,9)
	rim_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(rim_art)
	return panel

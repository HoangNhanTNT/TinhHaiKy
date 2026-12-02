extends RefCounted

const ROOT := "res://art/citadel/"
static var cache := {}

static func image(path: String) -> Texture2D:
	if not cache.has(path): cache[path]=load(ROOT+path+".webp")
	return cache[path]

static func picture(parent: Control, texture: Texture2D, fill := false) -> TextureRect:
	var pic:=TextureRect.new()
	pic.texture=texture
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_SCALE if fill else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(pic)
	return pic

static func label(parent: Control, pt: int, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l:=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",Color("#fff0cd"))
	l.add_theme_constant_override("outline_size",4)
	l.add_theme_color_override("font_outline_color",Color("#211427"))
	parent.add_child(l)
	return l

static func touch(parent: Node, title: String, action: Callable) -> TextureButton:
	var button:=TextureButton.new()
	button.ignore_texture_size=true
	button.stretch_mode=TextureButton.STRETCH_SCALE
	button.accessibility_name=title
	button.tooltip_text=title
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	button.pressed.connect(action)
	var shine:=func(): button.self_modulate=Color(1.27,1.19,1.10)
	var normal:=func(): button.self_modulate=Color.WHITE
	button.mouse_entered.connect(shine)
	button.focus_entered.connect(shine)
	button.mouse_exited.connect(normal)
	button.focus_exited.connect(normal)
	button.button_down.connect(func(): button.self_modulate=Color("#c8afd1"))
	button.button_up.connect(normal)
	return button

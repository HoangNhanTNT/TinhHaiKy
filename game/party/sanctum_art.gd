extends RefCounted

const DAIS = preload("res://art/sanctum/astral-dais.webp")
const ICONS = preload("res://art/sanctum/reliquary-icons.webp")
const EDGE = preload("res://art/sanctum/filigree.png")

static func icon(index: int) -> Texture2D:
	var part := AtlasTexture.new()
	part.atlas = ICONS
	part.region = Rect2(index%4*128,floori(index/4.0)*128,128,128)
	return part

static func rim(tint := Color.WHITE, margin := 5) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = EDGE
	style.modulate_color = tint
	style.draw_center = false
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,11)
		style.set_content_margin(side,margin)
	return style

static func picture(parent: Control, texture: Texture2D, covered := false) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if covered else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pic)
	return pic

static func overlay(parent: Control, accent := Color.WHITE) -> Panel:
	var edge := Panel.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.add_theme_stylebox_override("panel",rim(accent))
	parent.add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return edge

static func crest(index: int) -> Texture2D:
	var part := AtlasTexture.new()
	part.atlas = preload("res://art/sanctum/crests.webp")
	part.region = Rect2(index%4*128,floori(index/4.0)*128,128,128)
	return part

static func panel(tint := Color.WHITE, margin := 6) -> StyleBoxTexture:
	var style := rim(tint,margin)
	style.texture = preload("res://art/sanctum/engraved-panel.webp")
	style.draw_center = true
	return style

static var plates:Dictionary={}

static func plate(index: int, pad := 7, tint := Color.WHITE) -> StyleBoxTexture:
	var key: Array=[index,pad,tint]
	if plates.has(key): return plates[key]
	var style := StyleBoxTexture.new()
	style.texture = preload("res://art/sanctum/menu-plates.webp")
	style.region_rect = Rect2(index%2*160+1,floori(index/2.0)*160+1,158,158)
	style.modulate_color=tint
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,12)
		style.set_content_margin(side,pad)
	plates[key]=style
	return style

static func dress_button(button: Button, tab := false) -> void:
	button.add_theme_stylebox_override("normal",plate(0 if tab else 1,5))
	button.add_theme_stylebox_override("hover",plate(1,5,Color(1.18,1.18,1.18)))
	button.add_theme_stylebox_override("pressed",plate(1 if tab else 3,5))
	button.add_theme_stylebox_override("disabled",plate(2,5,Color("#aea2aa")))
	button.add_theme_color_override("font_color",Color("#422823") if tab else Color("#fff4ce"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE if tab else Color("#472a15"))
	button.add_theme_color_override("font_hover_pressed_color",Color.WHITE if tab else Color("#472a15"))

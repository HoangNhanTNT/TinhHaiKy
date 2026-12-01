extends RefCounted

const W=preload("res://game/guild/widgets.gd")
const C=preload("res://game/guild/catalog.gd")
const ATLAS=preload("res://art/guild/recruitment-atlas.png")
const GOLD=preload("res://art/guild/gold-button.png")
const JADE=preload("res://art/guild/jade-button.png")

static func icon(job: String) -> Texture2D:
	var index:=int(C.rules.recruitment.jobs[job].icon)
	var tx:=AtlasTexture.new()
	tx.atlas=ATLAS
	tx.region=Rect2((index%4)*317,floori(index/4.0)*310,317,310)
	return tx

static func summon_button(parent: Control,label: String,callable: Callable,gold: bool) -> Button:
	var b:=W.action(parent,label,callable,gold)
	var style:=StyleBoxTexture.new()
	style.texture=GOLD if gold else JADE
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_texture_margin(side,18)
		style.set_content_margin(side,8 if side in [SIDE_TOP,SIDE_BOTTOM] else 16)
	b.custom_minimum_size=Vector2(133,48)
	b.add_theme_stylebox_override("normal",style)
	b.add_theme_color_override("font_color",Color("#301e13") if gold else Color("#fff0c7"))
	b.add_theme_font_size_override("font_size",17)
	return b

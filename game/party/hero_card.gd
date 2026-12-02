extends PanelContainer

const Profession = preload("res://game/party/profession_art.gd")

const Art = preload("res://game/party/sanctum_art.gd")
const W = preload("res://game/guild/widgets.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")

func caption(parent: Control, value: String, pt: int, tint: Color, centered := false) -> Label:
	var label:=W.label(parent,value,pt,tint,centered)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_constant_override("outline_size",3)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	label.tooltip_text=value
	return label

func bar(parent: Control, top: bool, height: int, accent: Color) -> VBoxContainer:
	var plate:=PanelContainer.new()
	parent.add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_TOP_WIDE if top else PRESET_BOTTOM_WIDE)
	plate.offset_left=5
	plate.offset_right=-5
	if top:
		plate.offset_top=5
		plate.offset_bottom=height+5
	else:
		plate.offset_top=-height-5
		plate.offset_bottom=-5
	plate.add_theme_stylebox_override("panel",Art.plate(2,2))
	plate.mouse_filter=MOUSE_FILTER_IGNORE
	return W.column(plate,0)

func setup(desk, id: String, width: int, height: int) -> void:
	var h:Dictionary=desk.profile.crew.display_hero(id)
	var owned:bool=not desk.profile.crew.hero(id).is_empty()
	var rank:String=h.get("quality",h.get("adventure_rank","F"))
	var accent:=Catalog.tint(rank)
	custom_minimum_size=Vector2(width,height)
	add_theme_stylebox_override("panel",W.frame(Color("#251e2a"),accent,2))
	var canvas:=Control.new()
	canvas.clip_contents=true
	add_child(canvas)
	var scene:=Art.picture(canvas,Art.DAIS,true)
	scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scene.modulate=Color("#b8a5ae")
	var face:=Art.picture(canvas,desk.portrait(id),true)
	face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.offset_top=18
	face.offset_bottom=-46
	if not owned: face.modulate=Color("#9d91a5")
	var top:=bar(canvas,true,22,accent)
	var name_row:=HBoxContainer.new()
	top.add_child(name_row)
	name_row.add_theme_constant_override("separation",1)
	var level:=caption(name_row,"Lv%d" % h.level if owned else "—",11,accent,true)
	level.custom_minimum_size.x=29
	var name_label:=caption(name_row,h.name,13,W.INK)
	name_label.size_flags_horizontal=SIZE_EXPAND_FILL
	var state:=Label.new()
	canvas.add_child(state)
	state.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	state.grow_horizontal=GROW_DIRECTION_BEGIN
	state.offset_top=25
	state.offset_right=-4
	state.add_theme_constant_override("outline_size",4)
	state.add_theme_color_override("font_color",W.MINT)
	state.text="✓" if id in desk.profile.formations.active() else ""
	if owned and (desk.profile.crew.evolvable(id) or desk.profile.crew.training(id,1).ok or desk.profile.has_recipe(int(h.get("color_grade",0)))): state.text+=" ↑"
	var foot:=bar(canvas,false,54,accent)
	var profession_row:=HBoxContainer.new()
	profession_row.alignment=BoxContainer.ALIGNMENT_CENTER
	foot.add_child(profession_row)
	Art.picture(profession_row,Profession.crest(h)).custom_minimum_size=Vector2(15,15)
	var profession:=caption(profession_row,Jobs.title(h)+" · J%d" % h.tier,11,W.SOFT,true)
	profession.size_flags_horizontal=SIZE_EXPAND_FILL
	profession.tooltip_text="%s · %s · Job %d" % [h.job,Jobs.title(h),h.tier]
	var lc:=caption(foot,"%d LC" % Catalog.power(h) if owned else "Chưa sở hữu",13,W.INK,true)
	lc.tooltip_text="%d lực chiến cơ sở" % Catalog.power(h)
	var rating:=HBoxContainer.new()
	rating.alignment=BoxContainer.ALIGNMENT_CENTER
	foot.add_child(rating)
	var seal:=Art.picture(rating,Art.crest(maxi(0,Catalog.rules.ranks.keys().find(rank))))
	seal.custom_minimum_size=Vector2(14,14)
	var tier:=caption(rating,rank,11,accent)
	tier.autowrap_mode=TextServer.AUTOWRAP_OFF
	tier.clip_text=false
	tier.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var stars:=caption(rating,"★".repeat((int(h.evolution)-1)%5+1) if h.has("evolution") else "Chủ tướng",11,Catalog.badge_color(h.get("evolution",1)))
	stars.clip_text=false
	stars.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	if h.has("evolution"): stars.tooltip_text=Catalog.evolution(h.evolution)
	var border:=Art.overlay(canvas,accent.lightened(.4))
	if rank in ["S","SS","SSS"]:
		var shine:=border.create_tween().set_loops()
		shine.tween_property(border,"modulate",accent.lightened(.3),1.2)
		shine.tween_property(border,"modulate",Color.WHITE,1.2)
	var hit:=Button.new()
	hit.flat=true
	hit.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	hit.tooltip_text="Mở hồ sơ "+str(h.name)
	hit.accessibility_name=hit.tooltip_text
	hit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover",W.frame(Color(1,1,1,.07),accent,0))
	hit.add_theme_stylebox_override("pressed",W.frame(Color(1,1,1,.14),W.GOLD,0))
	add_child(hit)
	hit.pressed.connect(desk.open_detail.bind(id))

extends Control

const Jobs = preload("res://game/jobs.gd")
const Progress = preload("res://game/progress.gd")
const Battle = preload("res://game/battle.gd")
const HeroArt = preload("res://game/hero_art.gd")

const Guild = preload("res://scenes/guild/Guild.tscn")
const Catalog = preload("res://game/guild/catalog.gd")
var guild_screen: Control
var harbor:Control
var top_hud:Control
var crew_badges:Array=[]
var creator_scale:=Vector2i.ZERO
var journal:ScrollContainer
var nav:HBoxContainer
var section_tab:=""
const Frame=preload("res://game/mobile_frame.gd")

const INK := Color("#e8edf5")
const MUTED := Color("#9daec5")
const TEAL := Color("#86e0d1")
const GOLD := Color("#f5cc83")

var profile := Progress.new()
var page: VBoxContainer
var content: VBoxContainer
var resources: Label
var notice: Label
var battle: Battle
var activity_kind := ""
var map_chapter:=0
var voyage_region := 0
var activity_level := 1
var dungeon_level := 1
var battle_page: BoxContainer
var battle_title: Label
var hero_summary: Label
var speed_button: Button
var skill_button: Button
var cast_button: Button
var current_tab := "battle"
var next_round := -1.0
var farming := false
var save_timer := 0.0
var message := ""

func _ready() -> void:
	get_window().title="Tinh Hải Ký"
	theme = _theme()
	if profile.load_profile():
		var reward := profile.claim_offline()
		_build_game()
		if not reward.is_empty():
			_offline_report(reward)
	else:
		_build_creator()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		profile.save_profile()

func _process(delta: float) -> void:
	if not is_instance_valid(battle):
		return
	save_timer += delta
	if save_timer >= 12.0:
		save_timer = 0.0
		profile.save_profile()
	if next_round >= 0.0:
		next_round -= delta
		if next_round < 0.0:
			_begin_round()
	if current_tab=="battle" and page.visible:
		for i in crew_badges.size():
			var pair:Array=crew_badges[i]
			pair[0].visible=i<battle.allies.size()
			if pair[0].visible:
				var actor:Dictionary=battle.allies[i]
				pair[0].texture=actor.portrait
				pair[0].modulate=Color.WHITE if actor.hp>0 else Color("#78818b")
				pair[1].value=100.0*actor.hp/actor.max_hp
	cast_button.disabled = not battle.active or battle.auto_skill or not battle.allies.any(battle.ultimate_ready)

func _build_shell() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var backdrop := TextureRect.new()
	backdrop.texture = load("res://art/arenas/meridian-harbor.webp")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.modulate = Color(.46, .53, .58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := MarginContainer.new()
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Frame.pad(inset,8)
	inset.resized.connect(func(): Frame.pad(inset,8))
	page = _column(inset, 16)

func _creator_scale() -> void:
	Frame.fit(get_window())

func _build_creator() -> void:
	creator_scale=get_window().content_scale_size
	get_window().size_changed.connect(_creator_scale)
	_creator_scale()
	_build_shell()
	var inset := page.get_parent() as MarginContainer
	Frame.pad(inset,8)
	page.add_theme_constant_override("separation", 8)
	_label(page, "TINH HẢI KÝ", 16, TEAL)
	_label(page, "Tạo nhân vật", 30)
	var scroll := ScrollContainer.new()
	scroll.name = "CreatorScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var layout := BoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	scroll.add_child(layout)
	var form := _panel(layout)
	_label(form, "Nhân vật chính", 23)
	_label(form, "Tên nhân vật", 15, MUTED)
	var hero_name := LineEdit.new()
	hero_name.placeholder_text = "Nhập tên (tối đa 20 ký tự)"
	hero_name.max_length = 20
	form.add_child(hero_name)
	_label(form, "Giới tính", 15, MUTED)
	var gender := OptionButton.new()
	gender.add_item("Nam")
	gender.add_item("Nữ")
	form.add_child(gender)
	var selected := {"job": "Swordsman"}
	var avatar := _avatar(form, HeroArt.starter_texture(selected["job"], "Nam"), 145)
	gender.item_selected.connect(func(index: int) -> void:
		avatar.texture = HeroArt.starter_texture(selected["job"], gender.get_item_text(index))
	)
	var preview := _label(form, "", 19, GOLD)
	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 8)
	form.add_child(skill_row)
	var skill_icon := _avatar(skill_row, HeroArt.skill_icon(selected["job"], true), 34)
	skill_icon.custom_minimum_size = Vector2(34, 34)
	var paths := _label(skill_row, "", 15, MUTED)
	paths.name = "BranchPreview"
	paths.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paths.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var techniques: Array = Jobs.JOBS[selected["job"]]["paths"]
	preview.text = selected["job"]
	paths.text = "%s  /  %s" % [techniques[0][0], techniques[1][0]]
	var error := _label(form, "", 14, Color("#ff99a5"))
	error.hide()
	var start := _button(page, "Bắt đầu viễn chinh", func() -> void:
		var player_name := hero_name.text.strip_edges()
		if player_name.is_empty():
			error.show()
			error.text = "Hãy nhập tên nhân vật."
			hero_name.grab_focus()
			return
		if profile.create_profile(player_name, selected["job"], gender.get_item_text(gender.selected)) != OK:
			error.show()
			error.text = "Chưa lưu được nhân vật. Hãy thử lại."
			return
		_build_game()
	)
	start.add_theme_color_override("font_color", TEAL)
	start.name = "StartJourney"
	hero_name.text_submitted.connect(func(_name: String) -> void: start.pressed.emit())
	var right := _panel(layout)
	_label(right, "Nghề khởi đầu", 23)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	right.add_child(grid)
	var job_group := ButtonGroup.new()
	for job in Jobs.JOBS:
		var spec: Dictionary = Jobs.JOBS[job]
		var option := _button(grid, "%s\n%s" % [job, spec["role"]], func() -> void:
			selected["job"] = job
			avatar.texture = HeroArt.starter_texture(job, gender.get_item_text(gender.selected))
			avatar.visible = avatar.texture != null
			skill_icon.texture = HeroArt.skill_icon(job, true)
			skill_icon.visible = skill_icon.texture != null
			preview.text = job
			preview.add_theme_color_override("font_color", Color(spec["color"]))
			paths.text = "%s  /  %s" % [spec["paths"][0][0], spec["paths"][1][0]]
		)
		option.icon = HeroArt.skill_icon(job, true)
		option.expand_icon = true
		option.custom_minimum_size.y = 80
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.toggle_mode = true
		option.button_group = job_group
		option.set_pressed_no_signal(job == selected["job"])
	var fit := func() -> void:
		var narrow := size.x < 640
		layout.vertical = narrow
		form.custom_minimum_size.x = 0 if narrow else 225
		grid.columns = 1 if size.x < 350 else 2
		avatar.custom_minimum_size.y = 90 if narrow else 126
		if narrow: layout.move_child(right.get_parent().get_parent(), 0)
		else: layout.move_child(form.get_parent().get_parent(), 0)
	resized.connect(fit)
	scroll.tree_exiting.connect(func(): if resized.is_connected(fit): resized.disconnect(fit), CONNECT_ONE_SHOT)
	fit.call()

func _build_game() -> void:
	if get_window().size_changed.is_connected(_creator_scale):
		get_window().size_changed.disconnect(_creator_scale)
		get_window().content_scale_size=creator_scale
	_build_shell()
	if not get_window().size_changed.is_connected(_creator_scale): get_window().size_changed.connect(_creator_scale)
	_creator_scale()
	page.add_theme_constant_override("separation",4)
	var hud:=HBoxContainer.new()
	var trim:=PanelContainer.new()
	top_hud=trim
	trim.add_theme_stylebox_override("panel",_style(Color("#102230e6"),Color("#a28a5c"),6))
	page.add_child(trim)
	trim.add_child(hud)
	var player:Dictionary=profile.data.hero
	var portrait:=_avatar(hud,HeroArt.starter_texture(player.job,player.gender),44)
	portrait.custom_minimum_size.x=44
	var badge:=_label(hud,"%s · %s" % [player.name,player.job],17,GOLD)
	badge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	badge.autowrap_mode=TextServer.AUTOWRAP_OFF
	badge.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	badge.tooltip_text=badge.text
	resources=_label(hud,"",15,INK)
	resources.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resources.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var menu:=MenuButton.new()
	menu.text="Hành trang"
	menu.custom_minimum_size.y=44
	hud.add_child(menu)
	var actions:=[_show_tab.bind("profile"),_show_tab.bind("jobs"),_open_guild.bind("player","gear"),_open_arena]
	for title in ["Nhân vật","Chuyển chức","Trang bị","Đấu trường"]: menu.get_popup().add_item(title)
	menu.get_popup().id_pressed.connect(func(i): actions[i].call())
	journal=ScrollContainer.new()
	journal.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	journal.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.add_child(journal)
	content=_column(journal,6)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	notice=_label(page,"",14,GOLD)
	notice.autowrap_mode=TextServer.AUTOWRAP_OFF
	notice.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nav=HBoxContainer.new()
	page.add_child(nav)
	var destinations:=[_show_tab.bind("harbor"),_open_activities,_open_guild.bind("","list"),_open_guild.bind("","formation"),_open_guild]
	var names:=["Bến cảng","Hải đồ","Đồng đội","Đội hình","Công hội"]
	for i in names.size():
		var btn:=_button(nav,names[i],destinations[i])
		var motifs:=[HeroArt.skill_icon("Swordsman",false),preload("res://art/skills/orin-ult.png"),Catalog.portrait("lyra"),Catalog.portrait("kael"),preload("res://art/skills/lyra-skill.png")]
		btn.icon=motifs[i]
		btn.expand_icon=true
		btn.add_theme_constant_override("icon_max_width",30)
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.clip_text=true
		btn.tooltip_text=names[i]
		btn.add_theme_font_size_override("font_size",14)
		btn.add_theme_stylebox_override("normal",_style(Color("#152d3bf5"),Color("#9a8058"),8))
		var compact:=func():
			btn.icon=null if size.x<535 else motifs[i]
			btn.add_theme_font_size_override("font_size",12 if size.x<535 else 14)
		resized.connect(compact)
		btn.tree_exiting.connect(func(): if resized.is_connected(compact): resized.disconnect(compact),CONNECT_ONE_SHOT)
		compact.call()
	_build_battle()
	harbor=preload("res://game/harbor_hub.gd").new()
	add_child(harbor)
	harbor.setup(profile)
	harbor.destination.connect(_port_destination)
	_show_tab("harbor")
	_begin_round()

func _port_destination(key:String) -> void:
	match key:
		"routes": section_tab="routes"; _open_activities()
		"tower": section_tab="tower"; _open_activities()
		"guild": _open_guild()
		"crew": _open_guild("","list")
		"formation": _open_guild("","formation")
		"gear": _open_guild("player","gear")
		_: _show_tab(key)


func _open_guild(detail_id := "", landing := "home") -> void:
	if is_instance_valid(guild_screen): return
	guild_screen = Guild.instantiate()
	guild_screen.profile = profile
	guild_screen.detail_id = detail_id
	guild_screen.landing = landing
	guild_screen.closed.connect(func() -> void:
		guild_screen.queue_free()
		guild_screen = null
		page.show()
		_show_tab(current_tab), CONNECT_ONE_SHOT)
	page.hide()
	harbor.hide()
	add_child(guild_screen)

func _open_activities() -> void:
	_show_tab("activities")

func _open_arena() -> void:
	if profile.data.has("hero"):
		profile.save_profile()
	get_tree().change_scene_to_file("res://scenes/combat/CombatArena.tscn")

func _build_battle() -> void:
	battle_page = BoxContainer.new()
	battle_page.vertical=true
	battle_page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	battle_page.add_theme_constant_override("separation",2)
	content.add_child(battle_page)
	battle=Battle.new()
	battle.custom_minimum_size.y=160
	battle.clip_contents=true
	battle.size_flags_vertical=Control.SIZE_EXPAND_FILL
	battle.speed=profile.data.speed
	battle.auto_skill=profile.data.auto_skill
	battle.resolved.connect(_battle_result)
	battle_page.add_child(battle)
	var command:=HBoxContainer.new()
	battle.add_child(command)
	command.position=Vector2(6,4)
	_button(command,"‹ Cảng",_show_tab.bind("harbor"))
	battle_title=_label(command,"",16,GOLD)
	battle_title.autowrap_mode=TextServer.AUTOWRAP_OFF
	battle_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	battle_title.add_theme_constant_override("outline_size",5)
	battle_title.add_theme_color_override("font_outline_color",Color("#13282f"))
	var controls:=HBoxContainer.new()
	battle.add_child(controls)
	speed_button=_button(controls,"",_change_speed)
	skill_button=_button(controls,"",_toggle_skill)
	cast_button=_button(controls,"Tuyệt kỹ",func(): battle.cast_ready())
	for btn in [speed_button,skill_button,cast_button]:
		btn.add_theme_stylebox_override("normal",_style(Color("#15303fea"),GOLD.darkened(.25),14))
		btn.add_theme_stylebox_override("disabled",_style(Color("#22313eda"),Color("#667b83"),14))
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	controls.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	controls.grow_vertical=Control.GROW_DIRECTION_BEGIN
	controls.offset_right=-6
	controls.offset_bottom=-6
	var strip:=HBoxContainer.new()
	battle.add_child(strip)
	strip.add_theme_constant_override("separation",3)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	strip.grow_vertical=Control.GROW_DIRECTION_BEGIN
	strip.offset_left=8
	strip.offset_bottom=-26
	for i in 6:
		var face:=TextureRect.new()
		face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size=Vector2(36,36)
		face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		strip.add_child(face)
		var hp:=ProgressBar.new()
		hp.show_percentage=false
		hp.mouse_filter=Control.MOUSE_FILTER_IGNORE
		face.add_child(hp)
		hp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hp.max_value=100
		hp.add_theme_stylebox_override("background",StyleBoxEmpty.new())
		var meter:=StyleBoxFlat.new()
		meter.bg_color=Color("#72dfbb")
		hp.add_theme_stylebox_override("fill",meter)
		hp.offset_top=-3
		crew_badges.append([face,hp])
	battle.resized.connect(func(): strip.visible=battle.size.x>600)
	hero_summary=Label.new()
	page.add_child(hero_summary)
	hero_summary.hide()
	cast_button.icon=HeroArt.skill_icon(profile.data.hero.job,true)
	cast_button.expand_icon=true
	cast_button.add_theme_constant_override("icon_max_width",30)

func _show_tab(tab: String) -> void:
	current_tab = tab
	harbor.visible=tab=="harbor"
	page.visible=tab!="harbor"
	if tab=="harbor":
		harbor.refresh_party()
		return
	top_hud.visible=tab!="battle"
	nav.visible=tab!="battle"
	journal.scroll_vertical=0
	journal.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if tab=="battle" else ScrollContainer.SCROLL_MODE_AUTO
	for i in nav.get_child_count(): nav.get_child(i).modulate=Color.WHITE if (tab=="battle" and i==0) or (tab=="activities" and i==1) else Color("#b9cbd3")
	for child in content.get_children():
		if child != battle_page:
			content.remove_child(child)
			child.queue_free()
	battle_page.visible = tab == "battle"
	match tab:
		"profile":
			var card:=_panel(content)
			_avatar(card,HeroArt.starter_texture(profile.data.hero.job,profile.data.hero.gender),130)
			_label(card,hero_summary.text,18,GOLD)
			_label(card,"Thưởng AFK tích lũy tối đa 8 giờ theo ải cao nhất đã vượt.",15,MUTED)
		"jobs": _build_jobs()
		"activities": _build_activities()
	_refresh()

func _build_jobs() -> void:
	var panel := _panel(content)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hero: Dictionary = profile.data["hero"]
	var spec: Dictionary = Jobs.JOBS[hero["job"]]
	var tier: int = hero["tier"]
	_label(panel, "Cây nghề · %s" % hero["job"], 26, TEAL)
	var job_head := HBoxContainer.new()
	job_head.add_theme_constant_override("separation", 10)
	panel.add_child(job_head)
	var job_icon := _avatar(job_head, HeroArt.skill_icon(hero["job"], tier >= 2), 36)
	job_icon.custom_minimum_size = Vector2(36, 36)
	var job_info := _label(job_head, "%s  ·  Bậc %d/4  ·  Kỹ năng %s" % [Jobs.title(hero), tier, Jobs.skill(hero)], 19, GOLD)
	job_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	job_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var columns := BoxContainer.new()
	columns.resized.connect(func(): columns.vertical=columns.size.x<620)
	columns.add_theme_constant_override("separation", 13)
	panel.add_child(columns)
	for branch in 2:
		var path := _panel(columns)
		_label(path, "Nhánh %d" % (branch + 1), 18, TEAL)
		for index in 3:
			_label(path, "Cấp %d  ·  %s" % [Jobs.PROMOTION_LEVELS[index], spec["paths"][branch][index]], 18)
			_label(path, spec["techniques"][branch][index], 14, MUTED)
		var promotion_label: String
		if tier == 4:
			promotion_label = "Đã đạt bậc cuối" if hero["branch"] == branch else "Nhánh đã khóa"
		elif tier > 1 and hero["branch"] != branch:
			promotion_label = "Nhánh đã khóa"
		else:
			promotion_label = "Chuyển chức · Cấp %d" % Jobs.PROMOTION_LEVELS[tier - 1]
		var apply := _button(path, promotion_label, _promote.bind(branch))
		apply.disabled = tier >= 4 or (tier > 1 and hero["branch"] != branch) or hero["level"] < Jobs.PROMOTION_LEVELS[tier - 1]

func _begin_round() -> void:
	var stage: int = profile.data["best_stage"] if farming else profile.data["stage"]
	var team := profile.party()
	if not profile.map_ready("normal",stage):
		message="Chiến dịch tạm nghỉ · Hết lượt hoặc thể lực."
		next_round=5.0
		_refresh()
		return
	if team.is_empty():
		message = "Hãy lưu một đội hình hợp lệ để ra trận."
		_refresh()
		return
	battle.begin(team,stage,false,-1,"normal")
	_refresh()

func _battle_result(victory: bool) -> void:
	if activity_kind!="":
		message="Đội đã rút lui. Có thể thử lại."
		if victory:
			var outcome:=profile.activity_reward(activity_kind,activity_level,battle.allies.map(func(a): return a.character_id))
			message="Chiến thắng · "+loot_label(outcome) if not outcome.is_empty() else "Chưa lưu được thưởng."
		activity_kind=""
		farming=false
		_begin_round()
		_show_tab("activities")
		return
	var participants := battle.allies.map(func(actor): return actor.character_id)
	if farming:
		farming = false
		if victory:
			var reward := profile.farm_stage(battle.stage,participants)
			if reward.is_empty():
				_reward_failed()
				return
			message = "Quét ải %d  ·  +%d EXP  +%d vàng  +%d nguyên liệu" % [battle.stage, reward["xp"], reward["gold"], reward["materials"]]
		else:
			message = "Đội hình sẽ thử lại ải %d." % profile.data["stage"]
		next_round = 2.2
	elif victory:
		var reward := profile.clear_stage(participants)
		if reward.is_empty():
			_reward_failed()
			return
		message = "Vượt ải %d  ·  +%d EXP  +%d vàng  +%d nguyên liệu" % [battle.stage, reward["xp"], reward["gold"], reward["materials"]]
		if reward.has("drop"): message+=" · "+str(reward.drop)
		if not reward["gear"].is_empty():
			message += "  ·  %s" % reward["gear"][0]
		next_round = 2.2
	else:
		farming = profile.data["best_stage"] > 0
		message = "Đội sẽ quét ải %d để kiếm tài nguyên trước khi thử lại." % profile.data["best_stage"] if farming else "Đội sẽ thử lại ải %d sau 4 giây." % profile.data["stage"]
		next_round = 4.0
	if current_tab in ["battle","harbor"] or is_instance_valid(guild_screen):
		_refresh()
	else:
		_show_tab(current_tab)

func _reward_failed() -> void:
	message = "Chưa lưu được phần thưởng. Đội sẽ thử lại."
	next_round = 4.0
	_refresh()

func _refresh() -> void:
	var data: Dictionary = profile.data
	var hero: Dictionary = data["hero"]
	var active_tier: int = hero["tier"]
	profile.refresh_energy()
	resources.text = "Vàng %d · NL %d · Thể lực %d/%d" % [data.gold,data.materials,data.stamina,profile.MAPS.stamina_cap]
	resources.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	battle_title.text = "Ải %02d  ·  Vịnh Triều Đen" % battle.stage
	if activity_kind in ["voyage", "voyage_elite"]:
		var route := Progress.Routes.encounter(activity_kind, activity_level)
		battle_title.text = "%s · %s" % [ACT_NAMES[activity_kind], route.stage.name]
	elif activity_kind!="": battle_title.text="%s · %d" % [ACT_NAMES[activity_kind],activity_level]
	elif battle.active and battle.stage < data["stage"]:
		battle_title.text += "  ·  Quét ải"
	hero_summary.text = "%s  ·  %s\n%s\nCấp %d  ·  Bậc %d/4\nEXP %d / %d\nKỹ năng  ·  %s\nĐội hình  ·  %d/%d" % [hero["name"], hero["gender"], Jobs.title(hero), hero["level"], active_tier, data["xp"], profile.xp_goal(), Jobs.skill(hero), profile.formations.active().size()-profile.formations.active().count(""), profile.formations.active().size()]
	if active_tier < 4 and hero["level"] >= Jobs.PROMOTION_LEVELS[active_tier - 1]:
		hero_summary.text += "\nCó thể chuyển chức"
	speed_button.text = "×%d" % battle.speed
	skill_button.text = "Tự động · %s" % ("Bật" if battle.auto_skill else "Tắt")
	notice.text = message
	notice.tooltip_text=message
	notice.visible=message!="" and current_tab!="battle"

func _change_speed() -> void:
	battle.speed = battle.speed % 3 + 1
	profile.data["speed"] = battle.speed
	profile.save_profile()
	_refresh()

func _toggle_skill() -> void:
	battle.auto_skill = not battle.auto_skill
	profile.data["auto_skill"] = battle.auto_skill
	if battle.auto_skill:
		battle.cast_ready()
	profile.save_profile()
	_refresh()

func _promote(branch: int) -> void:
	if profile.promote(branch):
		message = "Đã chuyển chức thành %s. Kỹ năng mới áp dụng từ trận kế tiếp." % Jobs.title(profile.data["hero"])
	_show_tab("jobs")

func _offline_report(reward: Dictionary) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Phần thưởng AFK"
	var minutes := floori(float(reward["seconds"]) / 60.0)
	dialog.dialog_text = "Đã nhận thưởng cho %d giờ %02d phút offline.\n\n+%d EXP   +%d vàng   +%d nguyên liệu" % [floori(minutes / 60.0), minutes % 60, reward["xp"], reward["gold"], reward["materials"]]
	if not reward["gear"].is_empty():
		dialog.dialog_text += "\nTrang bị  ·  %s" % reward["gear"][0]
	dialog.ok_button_text = "Tiếp tục"
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(490, 215))

func _avatar(parent: Control, texture: Texture2D, height: float) -> TextureRect:
	var avatar := TextureRect.new()
	avatar.custom_minimum_size.y = height
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.texture = texture
	avatar.visible = texture != null
	parent.add_child(avatar)
	return avatar

func _panel(parent: Control, expand := true) -> VBoxContainer:
	var box := PanelContainer.new()
	if expand:
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", _style(Color("#102631ed"), Color("#536565"), 6))
	parent.add_child(box)
	var margin := MarginContainer.new()
	_margins(margin, 16)
	box.add_child(margin)
	return _column(margin, 11)

func _margins(container: MarginContainer, inset: int) -> void:
	for side in ["left", "top", "right", "bottom"]:
		container.add_theme_constant_override("margin_" + side, inset)

func _column(parent: Control, separation: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", separation)
	parent.add_child(col)
	return col

func _label(parent: Control, value: String, text_size := 16, tint := INK) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(parent: Control, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 16
	for node_type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", node_type, _style(Color("#18333e"), Color("#47616a"), 5))
		result.set_stylebox("hover", node_type, _style(Color("#263d51"), TEAL.darkened(0.42), 8))
		result.set_stylebox("pressed", node_type, _style(Color("#20443f"), TEAL.darkened(0.26), 8))
		result.set_stylebox("disabled", node_type, _style(Color("#172130"), Color("#273547"), 8))
		var focus := _style(Color.TRANSPARENT, GOLD, 8)
		focus.draw_center = false
		result.set_stylebox("focus", node_type, focus)
		result.set_color("font_color", node_type, INK)
		result.set_color("font_hover_color", node_type, Color.WHITE)
		result.set_color("font_pressed_color", node_type, TEAL)
		result.set_color("font_disabled_color", node_type, Color("#78889e"))
	result.set_stylebox("normal", "LineEdit", _style(Color("#0d1624"), Color("#334761"), 8))
	result.set_stylebox("focus", "LineEdit", _style(Color("#111c2b"), TEAL, 8))
	return result

const ACT_NAMES={"voyage":"Thường","voyage_elite":"Tinh anh","normal":"Hải trình thường","shrine":"Điện thờ","tower":"Tháp Bóng Tối","archive":"Thư viện thủy triều","elite":"Hải trình tinh anh","forge":"Điện truyền thừa","vault":"Kho vàng hải tặc"}

func loot_label(r:Dictionary) -> String:
	var pieces:=PackedStringArray()
	for key in ["gold","exp_books","rank_books","xp","materials"]:
		if r.get(key,0)>0: pieces.append("%d %s" % [r[key],{"xp":"EXP","materials":"nguyên liệu","gold":"vàng","exp_books":"sách EXP","rank_books":"sách bậc"}[key]])
	if r.has("drop"): pieces.append(r.drop)
	return " · ".join(pieces)

func _build_activities() -> void:
	var box:=_panel(content)
	var categories:=HFlowContainer.new()
	box.add_child(categories)
	if section_tab=="": section_tab="routes"
	for pair in [["routes","Hải trình"],["voyages","Hải vực mới"],["tower","Tháp Bóng Tối"],["dungeons","Phó bản ngày"]]:
		var choice:=_button(categories,pair[1],func(): section_tab=pair[0]; _show_tab("activities"))
		if pair[0]==section_tab: choice.add_theme_color_override("font_color",GOLD)
	var illustration:=TextureRect.new()
	var paintings:={"routes":"meridian-harbor","tower":"blacktide-observatory","dungeons":"meridian-guild"}
	if section_tab == "voyages":
		illustration.texture = load(Progress.Routes.REGIONS.data[voyage_region].arena)
	else:
		illustration.texture=load("res://art/arenas/%s.webp" % paintings[section_tab])
	illustration.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.custom_minimum_size.y=clampf(size.y*.22,64,148)
	illustration.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(illustration)
	if section_tab == "voyages":
		var regions: Array = Progress.Routes.REGIONS.data
		var selector := OptionButton.new()
		box.add_child(selector)
		for region in regions: selector.add_item(region.name)
		selector.select(voyage_region)
		selector.item_selected.connect(func(i): voyage_region = i; _show_tab("activities"))
		var leader := Progress.Routes.enemy_rating(profile.data.hero, 0)
		_label(box, "Chủ tướng %s · Thường +0–1 bậc · Tinh anh +1–3 bậc" % Progress.Routes.badge(leader), 15, GOLD)
		for stage in regions[voyage_region].stages:
			var kind: String = stage.kind
			var level := int(stage.level)
			var unlocked := profile.activity_allowed(kind, level)
			var title := "%s · %s · %s" % [ACT_NAMES[kind], stage.name, profile.map_item(kind, level)]
			if not unlocked:
				var required := level - 1 if kind == "voyage" else (voyage_region + 1) * 2
				title += "\nMở sau %s" % Progress.Routes.encounter("voyage", required).stage.name
			elif (kind == "voyage" and level <= int(profile.data.get("voyage_cleared", 0))) or (kind == "voyage_elite" and profile.data.get("voyage_boss_wins", {}).has(str(level))):
				title += " · Đã vượt"
			var button := _map_button(box, kind, level, title)
			button.disabled = button.disabled or not unlocked
		var quest := Progress.Routes.promotion_quest(profile.data.hero)
		if not quest.is_empty():
			var target := Progress.Routes.encounter("voyage_elite", quest.boss)
			var requirement := "Job 4" if quest.level == 0 else "cấp %d" % quest.level
			_label(box, "Thi hạng %s · Đạt %s rồi hạ %s." % [quest.rank, requirement, target.region.monsters.boss], 15, MUTED)
			if profile.data.get("voyage_promotion", "") == quest.rank:
				_button(box, "Nhận hạng " + str(quest.rank), func(): profile.claim_voyage_promotion(); _show_tab("activities"))
		return
	if section_tab=="tower":
		var cleared:=int(profile.data.get("tower_cleared",0))
		_label(box,"Tháp Bóng Tối",24,TEAL)
		_label(box,"Đã vượt %d / 500 tầng" % cleared,18)
		if cleared<500:
			var floor_no:=cleared+1
			_label(box,loot_label(profile.activity_loot("tower",floor_no)),15,GOLD)
			_button(box,("Đấu thủ lĩnh" if floor_no%10==0 else "Thách đấu")+" · Tầng %d" % floor_no,_challenge.bind("tower",floor_no))
		return
	if section_tab=="routes":
		var eligible:=profile.daily_team(profile.daily_day())
		_label(box,"Hải đồ nâng bậc",22,TEAL)
		_label(box,"Mỗi ải thắng rơi 1 món. Lượt làm mới lúc 0h Việt Nam. Thể lực hồi 1 điểm mỗi 5 phút.",15,MUTED)
		var chapters:=OptionButton.new()
		box.add_child(chapters)
		for i in profile.MAPS.chapters.size():
			chapters.add_item("%d · %s" % [i+1,profile.MAPS.chapters[i].name])
		chapters.select(map_chapter)
		chapters.item_selected.connect(func(i): map_chapter=i; _show_tab("activities"))
		for slot in 6:
			var kind: String=["normal","normal","normal","elite","elite","shrine"][slot]
			var level:int=map_chapter*3+slot+1 if slot<3 else (map_chapter*2+slot-2 if slot<5 else map_chapter+1)
			var title:="%s %d.%d · %s" % [ACT_NAMES[kind],map_chapter+1,slot+1 if slot<3 else (slot-2 if slot<5 else 1),profile.map_item(kind,level)]
			var btn:=_map_button(box,kind,level,title)
			btn.disabled=btn.disabled or not profile.activity_allowed(kind,level) or (kind=="shrine" and eligible.is_empty())
		return
	var cleared:=int(profile.data.get("tower_cleared",0))
	_label(box,"Phó bản nguyên liệu",22,TEAL)
	var levels:=OptionButton.new()
	box.add_child(levels)
	for threshold in profile.TIER_UNLOCKS:
		levels.add_item("Độ khó %d · Mở ở tầng %d" % [levels.item_count+1,threshold])
		levels.set_item_disabled(levels.item_count-1,threshold>cleared)
	levels.select(dungeon_level-1)
	levels.item_selected.connect(func(i): dungeon_level=i+1; _show_tab("activities"))
	for kind in ["archive","vault"]:
		_map_button(box,kind,dungeon_level,ACT_NAMES[kind]+" · "+loot_label(profile.activity_loot(kind,dungeon_level)))
	var day:=profile.daily_day()
	var eligible:=profile.daily_team(day)
	_label(box,"Điện truyền thừa · Phó bản ngày",21,TEAL)
	_label(box,"Hôm nay: %s · %d tướng hợp lệ trong đội hình" % [profile.DAILY_LABEL[day],eligible.size()],16,GOLD)
	_label(box,"T2/T5: nữ · T3/T6: vật lý · T4/T7: phép · CN: tất cả. Đổi lịch lúc 0h Việt Nam.",14,MUTED)
	var names:=PackedStringArray()
	for unit in eligible: names.append(unit.name)
	_label(box,", ".join(names) if names.size()>0 else "Hãy xếp tướng phù hợp vào đội hình.",15)
	var gate:=_map_button(box,"forge",dungeon_level,"Sách bậc · "+loot_label(profile.activity_loot("forge",dungeon_level)))
	gate.disabled=gate.disabled or eligible.is_empty()
	for key in ["exp_books","rank_books"]:
		var amount:=int(profile.data.get(key,0))
		var grade:=int(profile.data.hero.get("training_grade",0))
		var title:="Dùng sách EXP · +100 EXP" if key=="exp_books" else "Luyện bậc %d/20 · Cần %d sách" % [grade,grade+1]
		if key=="rank_books" and grade==20: title="Huấn luyện tối đa"
		_button(box,title+" (%d)" % amount,_use_book.bind(key)).disabled=amount<=0 or (key=="rank_books" and (grade>=20 or amount<grade+1))

	if message!="": _label(box,message,15,GOLD)

func _use_book(key:String) -> void:
	message="Đã dùng sách." if profile.use_activity_book(key) else "Chưa dùng được sách."
	_show_tab("activities")

func _challenge(kind:String,level:int) -> void:
	if not profile.activity_allowed(kind,level) or profile.party().is_empty(): return
	if not profile.map_ready(kind,level): return
	var team:=profile.daily_team(profile.daily_day()) if kind in ["forge","shrine"] else profile.party()
	if team.is_empty() or activity_kind!="": return
	activity_kind=kind
	activity_level=level
	next_round=-1
	var difficulty:int=level if kind in ["tower","elite","shrine","normal","voyage","voyage_elite"] else profile.TIER_UNLOCKS[level-1]+1
	var boss:=level%(10 if kind=="tower" else 5)==0
	battle.begin(team,difficulty,false,1 if boss or kind=="elite" else 0,kind)
	_show_tab("battle")

func _map_button(box:Control,kind:String,level:int,title:String) -> Button:
	var button:=_button(box,"%s\n%d thể lực · còn %d/%d lượt" % [title,profile.MAPS.cost[kind],profile.map_left(kind,level),profile.MAPS.limits[kind]],_challenge.bind(kind,level))
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.disabled=not profile.map_ready(kind,level)
	return button

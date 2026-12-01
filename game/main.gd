extends Control

const Jobs = preload("res://game/jobs.gd")
const Progress = preload("res://game/progress.gd")
const Battle = preload("res://game/battle.gd")
const HeroArt = preload("res://game/hero_art.gd")

const Guild = preload("res://scenes/guild/Guild.tscn")
const Catalog = preload("res://game/guild/catalog.gd")
var guild_screen: Control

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
var battle_page: HBoxContainer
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
	cast_button.disabled = not battle.active or battle.auto_skill or not battle.allies.any(func(actor: Dictionary) -> bool: return actor["hp"] > 0.0 and actor["energy"] >= 100.0)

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
	_margins(inset, 27)
	page = _column(inset, 16)

func _build_creator() -> void:
	_build_shell()
	_label(page, "TINH HẢI KÝ", 18, TEAL)
	_label(page, "Tạo nhân vật", 41)
	_label(page, "Chọn một nghề khởi đầu cho chuyến viễn chinh.", 16, MUTED)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(layout)
	var form := _panel(layout, false)
	form.custom_minimum_size.x = 284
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
	paths.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var techniques: Array = Jobs.JOBS[selected["job"]]["paths"]
	preview.text = selected["job"]
	paths.text = "%s  /  %s" % [techniques[0][0], techniques[1][0]]
	var error := _label(form, "", 14, Color("#ff99a5"))
	var start := _button(form, "Bắt đầu viễn chinh", func() -> void:
		var player_name := hero_name.text.strip_edges()
		if player_name.is_empty():
			error.text = "Hãy nhập tên nhân vật."
			hero_name.grab_focus()
			return
		profile.create_profile(player_name, selected["job"], gender.get_item_text(gender.selected))
		_build_game()
	)
	start.add_theme_color_override("font_color", TEAL)
	_button(form, "Đấu trường thử nghiệm 6v6", _open_arena)
	_button(form, "Tháp và phó bản · Web", _open_activities)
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
		var option := _button(grid, "%s\n%s  ·  %s" % [job, spec["role"], spec["skill"]], func() -> void:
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

func _build_game() -> void:
	_build_shell()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	page.add_child(header)
	var heading := _label(header, "TINH HẢI KÝ", 30, TEAL)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resources = _label(header, "", 16, GOLD)
	resources.autowrap_mode = TextServer.AUTOWRAP_OFF
	resources.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button(header, "Đấu trường 6v6", _open_arena)
	_button(header, "Tháp và phó bản · Web", _open_activities)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	page.add_child(tabs)
	var tab_group := ButtonGroup.new()
	for tab in [["battle", "Chiến đấu"], ["jobs", "Chuyển chức"]]:
		var button := _button(tabs, tab[1], _show_tab.bind(tab[0]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = tab_group
		button.set_pressed_no_signal(tab[0] == current_tab)
	_button(tabs, "Đồng đội", _open_guild.bind("","list"))
	_button(tabs, "Đội hình", _open_guild.bind("","formation"))
	_button(tabs, "Trang bị", _open_guild.bind("player","gear"))
	_button(tabs, "Công Hội", _open_guild)
	content = _column(page, 8)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notice = _label(page, "", 15, MUTED)
	notice.custom_minimum_size.y = 25
	_build_battle()
	_show_tab("battle")
	_begin_round()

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
	add_child(guild_screen)

func _open_activities() -> void:
	OS.shell_open("http://127.0.0.1:5173/?play=tower")

func _open_arena() -> void:
	if profile.data.has("hero"):
		profile.save_profile()
	get_tree().change_scene_to_file("res://scenes/combat/CombatArena.tscn")

func _build_battle() -> void:
	battle_page = HBoxContainer.new()
	battle_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle_page.add_theme_constant_override("separation", 16)
	content.add_child(battle_page)
	var field := _panel(battle_page)
	battle_title = _label(field, "", 28)
	battle = Battle.new()
	battle.custom_minimum_size.y = 326
	battle.clip_contents = true
	battle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle.speed = profile.data["speed"]
	battle.auto_skill = profile.data["auto_skill"]
	battle.resolved.connect(_battle_result)
	field.add_child(battle)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 9)
	field.add_child(controls)
	speed_button = _button(controls, "", _change_speed)
	skill_button = _button(controls, "", _toggle_skill)
	cast_button = _button(controls, "Thi triển kỹ năng", func() -> void: battle.cast_ready())
	var sidebar := _panel(battle_page, false)
	sidebar.custom_minimum_size.x = 264
	_label(sidebar, "Nhân vật chính", 21, TEAL)
	var hero: Dictionary = profile.data["hero"]
	_avatar(sidebar, HeroArt.starter_texture(hero["job"], hero["gender"]), 150)
	cast_button.icon = HeroArt.skill_icon(hero["job"], true)
	cast_button.expand_icon = true
	hero_summary = _label(sidebar, "", 17)
	_label(sidebar, "Tích lũy offline", 21, TEAL)
	_label(sidebar, "Tối đa 8 giờ. Thưởng theo ải cao nhất đã vượt và được cộng khi mở lại game.", 15, MUTED)

func _show_tab(tab: String) -> void:
	current_tab = tab
	for child in content.get_children():
		if child != battle_page:
			content.remove_child(child)
			child.queue_free()
	battle_page.visible = tab == "battle"
	match tab:
		"jobs": _build_jobs()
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
	job_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var columns := HBoxContainer.new()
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
	if team.is_empty():
		message = "Hãy lưu một đội hình hợp lệ để ra trận."
		_refresh()
		return
	battle.begin(team,stage,false)
	_refresh()

func _battle_result(victory: bool) -> void:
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
		if not reward["gear"].is_empty():
			message += "  ·  %s" % reward["gear"][0]
		next_round = 2.2
	else:
		farming = profile.data["best_stage"] > 0
		message = "Đội sẽ quét ải %d để kiếm tài nguyên trước khi thử lại." % profile.data["best_stage"] if farming else "Đội sẽ thử lại ải %d sau 4 giây." % profile.data["stage"]
		next_round = 4.0
	if current_tab == "battle":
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
	resources.text = "Vàng  %d    ·    Nguyên liệu  %d" % [data["gold"], data["materials"]]
	battle_title.text = "Ải %02d  ·  Vịnh Triều Đen" % battle.stage
	if battle.active and battle.stage < data["stage"]:
		battle_title.text += "  ·  Quét ải"
	hero_summary.text = "%s  ·  %s\n%s\nCấp %d  ·  Bậc %d/4\nEXP %d / %d\nKỹ năng  ·  %s\nĐội hình  ·  %d/%d" % [hero["name"], hero["gender"], Jobs.title(hero), hero["level"], active_tier, data["xp"], profile.xp_goal(), Jobs.skill(hero), profile.formations.active().size()-profile.formations.active().count(""), profile.formations.active().size()]
	if active_tier < 4 and hero["level"] >= Jobs.PROMOTION_LEVELS[active_tier - 1]:
		hero_summary.text += "\nCó thể chuyển chức"
	speed_button.text = "Tốc độ  ×%d" % battle.speed
	skill_button.text = "Auto Skill  %s" % ("Bật" if battle.auto_skill else "Tắt")
	notice.text = message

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
	dialog.popup_centered(Vector2i(490, 215))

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
	button.custom_minimum_size.y = 40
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

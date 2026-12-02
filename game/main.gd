extends Control

const Profession = preload("res://game/party/profession_art.gd")

const Jobs = preload("res://game/jobs.gd")
const Progress = preload("res://game/progress.gd")
const Battle = preload("res://game/battle.gd")
const HeroArt = preload("res://game/hero_art.gd")

const Guild = preload("res://scenes/guild/Guild.tscn")
const Catalog = preload("res://game/guild/catalog.gd")
var guild_screen: Control
var harbor:Control
var shown_job := ""
var hud_face:TextureRect
var hud_badge:Label
var top_hud:Control
var crew_badges:Array=[]
var creator_scale:=Vector2i.ZERO
var journal:ScrollContainer
var nav:HBoxContainer
var section_tab:=""
const Rim = preload("res://game/relic_frame.gd")
const Atlas = preload("res://game/activity_atlas.gd")
const Seal = preload("res://game/ultimate_seal.gd")
const Frame=preload("res://game/mobile_frame.gd")

const INK := Color("#e8edf5")
const MUTED := Color("#9daec5")
const TEAL := Color("#dcb5f5")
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
var cast_button: Seal
var current_tab := "battle"
var next_round := -1.0
var farming := false
var save_timer := 0.0
var message := ""

func _ready() -> void:
	get_window().title=ProjectSettings.get_setting("application/config/name")
	theme = _theme()
	if profile.load_profile():
		profile.store_offline()
		_build_game()
		if "--hero-jobs" in OS.get_cmdline_user_args(): _open_guild("player","jobs")
		elif "--hero-skills" in OS.get_cmdline_user_args(): _open_guild("player","skills")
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
		var rate := battle.pacing.step_speed(battle.speed)
		speed_button.text = "×%s → %d" % [str(rate).replace(".",","), battle.speed] if rate < battle.speed else "×%d" % battle.speed
		for i in crew_badges.size():
			var pair:Array=crew_badges[i]
			pair[0].visible=i<battle.allies.size()
			if pair[0].visible:
				var actor:Dictionary=battle.allies[i]
				pair[2].texture=actor.portrait
				pair[3].value=actor.energy
				pair[0].modulate=Color.WHITE if actor.hp>0 else Color("#78818b")
				pair[1].value=100.0*actor.hp/actor.max_hp
	if battle_page.visible and current_tab=="battle":
		var energy := 0.0
		for ally in battle.allies:
			if ally.hp > 0: energy=maxf(energy,ally.energy)
		cast_button.update_meter(energy/100.0,battle.auto_skill,not battle.casting_boss.is_empty())
	cast_button.disabled = not battle.active or (battle.auto_skill and battle.casting_boss.is_empty()) or not battle.allies.any(battle.ultimate_ready)

func _build_shell() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var backdrop := TextureRect.new()
	backdrop.texture = load("res://art/dungeon/ash-hall.webp")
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
	inset.resized.connect(func(): Frame.pad(inset,0 if current_tab in ["activities","battle"] and is_instance_valid(battle) else 8))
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
	_label(page, "HẮC ẤN MÊ CUNG", 16, GOLD)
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
	var start := _button(page, "Bước vào mê cung", func() -> void:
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
		option.icon = Profession.crest({"job":job})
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
	hud_face=_avatar(hud,Profession.portrait(player),44)
	hud_face.custom_minimum_size.x=44
	var badge:=_label(hud,"%s · %s" % [player.name,player.job],17,GOLD)
	badge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	badge.autowrap_mode=TextServer.AUTOWRAP_OFF
	badge.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	badge.tooltip_text=badge.text
	hud_badge=badge
	resources=_label(hud,"",15,INK)
	resources.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resources.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var menu:=MenuButton.new()
	menu.text="Hành trang"
	menu.custom_minimum_size.y=44
	hud.add_child(menu)
	var actions:=[_open_guild.bind("player","overview"),_open_guild.bind("player","jobs"),_open_guild.bind("player","gear"),_open_arena]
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
	var names:=["Thành trì","Bản đồ","Đồng đội","Đội hình","Công hội"]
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
	shown_job=Jobs.title(player)
	profile.crew.changed.connect(_sync_profession)
	_show_tab("harbor")
	_begin_round()

func _sync_profession() -> void:
	var hero:Dictionary=profile.data.hero
	var title:=Jobs.title(hero)
	if shown_job==title: return
	shown_job=title
	hud_face.texture=Profession.portrait(hero)
	hud_badge.text="%s · %s" % [hero.name,title]
	hud_badge.tooltip_text=hud_badge.text
	harbor.refresh_party()
	# Swap only the visual. The active encounter keeps its original combat stats.
	for ally in battle.allies:
		if ally.get("is_player",false):
			ally.portrait=hud_face.texture
			ally.sheet=Profession.full(hero)
			ally.still=true
			battle.queue_redraw()
			break

func _port_destination(key:String) -> void:
	if key.begins_with("actor/"):
		_open_guild(key.trim_prefix("actor/"),"overview")
		return
	match key:
		"gate": _show_tab("battle")
		"forge": _open_guild("player","gear")
		"arena": _open_arena()
		"quests": section_tab="voyages"; _open_activities()
		"bag","shop","settings","chest":
			var panel:=preload("res://game/citadel/services.gd").new()
			add_child(panel)
			panel.open(self,key)
		"profile": _open_guild("player","overview")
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
		var destination:String=guild_screen.exit_tab if guild_screen.exit_tab!="" else current_tab
		guild_screen.queue_free()
		guild_screen = null
		page.show()
		_show_tab(destination), CONNECT_ONE_SHOT)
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
	_button(command,"‹ Thành trì",_show_tab.bind("harbor"))
	battle_title=_label(command,"",16,GOLD)
	Rim.heading(battle_title)
	battle_title.autowrap_mode=TextServer.AUTOWRAP_OFF
	battle_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	battle_title.add_theme_constant_override("outline_size",5)
	battle_title.add_theme_color_override("font_outline_color",Color("#13282f"))
	var controls:=HBoxContainer.new()
	battle.add_child(controls)
	speed_button=_button(controls,"",_change_speed)
	speed_button.tooltip_text="Trong pha giao phong, tốc độ tối đa ×%s. Sau đó dùng tốc độ đã chọn." % str(battle.pacing.CONFIG.data.opening_max_speed).replace(".",",")
	skill_button=_button(controls,"",_toggle_skill)
	cast_button=Seal.new()
	cast_button.glyph=HeroArt.skill_icon(profile.data.hero.job,true)
	controls.add_child(cast_button)
	cast_button.pressed.connect(func(): battle.cast_ready())
	for btn in [speed_button,skill_button]:
		btn.size_flags_vertical=Control.SIZE_SHRINK_END
		btn.add_theme_stylebox_override("normal",Rim.make(Color("#283747"),GOLD.darkened(.16),9))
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
		var frame:=Panel.new()
		frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.custom_minimum_size=Vector2(38,47)
		frame.add_theme_stylebox_override("panel",Rim.make(Color("#253340"),GOLD if i==0 else Color("#ac9877"),3))
		strip.add_child(frame)
		var face:=TextureRect.new()
		frame.add_child(face)
		face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.offset_bottom=-6
		face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var hp:=_crew_meter(frame,-9,Color("#76e2be"))
		var energy:=_crew_meter(frame,-5,Color("#ffd68b"))
		crew_badges.append([frame,hp,face,energy])
	battle.resized.connect(func():
		for pair in crew_badges:
			pair[0].custom_minimum_size=Vector2(30,39) if battle.size.x<630 else Vector2(38,47)
		strip.visible=battle.size.x>=400)
	hero_summary=Label.new()
	page.add_child(hero_summary)
	hero_summary.hide()

func _crew_meter(frame:Control, top:int, tint:Color) -> ProgressBar:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left=4
	bar.offset_right=-4
	bar.offset_top=top
	bar.offset_bottom=top+3
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("#14202a")
	bar.add_theme_stylebox_override("background",track)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=tint
	bar.add_theme_stylebox_override("fill",fill)
	return bar

func _show_tab(tab: String) -> void:
	current_tab = tab
	harbor.visible=tab=="harbor"
	page.visible=tab!="harbor"
	if tab=="harbor":
		harbor.refresh_party()
		return
	Frame.pad(page.get_parent(),0 if tab in ["activities","battle"] else 8)
	top_hud.visible=tab not in ["battle","activities"]
	nav.visible=tab not in ["battle","activities"]
	journal.scroll_vertical=0
	journal.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if tab in ["battle","activities"] else ScrollContainer.SCROLL_MODE_AUTO
	for i in nav.get_child_count(): nav.get_child(i).modulate=Color.WHITE if (tab=="battle" and i==0) or (tab=="activities" and i==1) else Color("#b9cbd3")
	for child in content.get_children():
		if child != battle_page:
			content.remove_child(child)
			child.queue_free()
	battle_page.visible = tab == "battle"
	match tab:
		"profile":
			var card:=_panel(content)
			_avatar(card,Profession.full(profile.data.hero),130)
			_label(card,hero_summary.text,18,GOLD)
			_label(card,"Thưởng AFK tích lũy tối đa 8 giờ theo ải cao nhất đã vượt.",15,MUTED)
			_button(card,"Đọc Sổ khắc ấn",_show_tab.bind("lore"))
		"lore":
			var book := _panel(content)
			_label(book,"Sổ khắc ấn",26,GOLD)
			for entry in preload("res://data/party/dungeon_lore.json").data:
				_label(book,entry.title,19,TEAL)
				_label(book,entry.body,16)
			_button(book,"Về thành trì",_show_tab.bind("harbor"))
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
	var job_icon := _avatar(job_head, Profession.crest(hero), 36)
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
	if is_instance_valid(harbor) and harbor.visible: harbor.refresh_power()
	resources.text = "Vàng %d · NL %d · Thể lực %d/%d" % [data.gold,data.materials,data.stamina,profile.MAPS.stamina_cap]
	resources.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	battle_title.text = "Ải %02d  ·  Hầm Tro Tàn" % battle.stage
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
	skill_button.text = "Tự động" if battle.auto_skill else "Thủ công"
	notice.text = message
	notice.tooltip_text=message
	notice.visible=message!="" and current_tab not in ["battle","activities"]

func _change_speed() -> void:
	battle.speed = battle.speed % 3 + 1
	profile.data["speed"] = battle.speed
	profile.save_profile()
	_refresh()

func _toggle_skill() -> void:
	battle.auto_skill = not battle.auto_skill
	profile.data["auto_skill"] = battle.auto_skill
	if battle.auto_skill:
		battle.cast_ready(false)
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
	box.add_theme_stylebox_override("panel", Rim.make(Color("#182738ee"),Color("#a88961"),5,true))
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
	if text_size>=20: Rim.heading(label)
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
		result.set_stylebox("normal", node_type, Rim.make(Color("#253447"),Color("#b99b6a")))
		result.set_stylebox("hover", node_type, Rim.make(Color("#354e59"),GOLD))
		result.set_stylebox("pressed", node_type, Rim.make(Color("#65502e"),GOLD))
		result.set_stylebox("disabled", node_type, Rim.make(Color("#262d37"),Color("#565761")))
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

const ACT_NAMES={"voyage":"Thường","voyage_elite":"Tinh anh","normal":"Hầm thường","shrine":"Điện thờ","tower":"Tháp Bóng Tối","archive":"Thư viện Cấm","elite":"Hầm tinh anh","forge":"Điện truyền thừa","vault":"Kho vàng Cổ Vương"}

func loot_label(r:Dictionary) -> String:
	var pieces:=PackedStringArray()
	for key in ["gold","exp_books","rank_books","xp","materials"]:
		if r.get(key,0)>0: pieces.append("%d %s" % [r[key],{"xp":"EXP","materials":"nguyên liệu","gold":"vàng","exp_books":"sách EXP","rank_books":"sách bậc"}[key]])
	if r.has("drop"): pieces.append(r.drop)
	return " · ".join(pieces)

func _build_activities() -> void:
	if section_tab == "": section_tab = "routes"
	var atlas := Atlas.new()
	content.add_child(atlas)
	atlas.setup(self)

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

extends ColorRect

signal closed
const W = preload("res://game/guild/widgets.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const Gateway = preload("res://game/guild/gateway.gd")
const Sound = preload("res://scripts/vfx/director.gd")
const Progress = preload("res://game/progress.gd")

var profile: Progress
var detail_id := ""
const CrewScene = preload("res://scenes/party/CrewManagement.tscn")
var landing := "home"
var crew_origin := "lobby"
var crew_memory := {}
var crew_panel
var direct_detail := false
var return_to_crew := false
var view_name := "home"
var gateway := Gateway.new()
var sound := AudioStreamPlayer.new()
var policy: Dictionary = {}
var waiting := false
var loading_rates := false
var reveal: Tween
var results: Array = []
var history_page := 0
var history_batch := false
var latest_count := 1
var stretch_before: Vector2i
var body: VBoxContainer
var footer: HFlowContainer
var scroll: ScrollContainer
var margin: MarginContainer
var wallet: Label
var heading: Label
var back: Button
var message: Label
var card_grid: GridContainer
var card_controls: Array[Control] = []
var repeat_button: Button
var skip_button: Button

func _ready() -> void:
	add_child(gateway)
	add_child(sound)
	if not profile:
		profile = Progress.new()
		if not profile.load_profile():
			var center := CenterContainer.new()
			add_child(center)
			center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var welcome := W.column(center)
			W.label(welcome, "Công Hội", 24, W.GOLD, true)
			W.action(welcome, "Về sảnh tạo nhân vật", _leave, true)
			return
	stretch_before = get_window().content_scale_size
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	sound.stream = Sound.tone({"frequency":790,"tail":.34,"wave":"chime"})
	sound.volume_db = -10
	var hall_light := TextureRect.new()
	hall_light.texture = preload("res://art/arenas/meridian-guild.webp")
	hall_light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall_light.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hall_light.modulate = Color(.12,.17,.21,.42)
	hall_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hall_light)
	hall_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := W.column(margin, 9)
	var head := HBoxContainer.new()
	layout.add_child(head)
	back = W.action(head, "‹  Trở về", _back)
	heading = W.label(head, "Công Hội", 26, W.GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet = W.label(head, "", 15, W.MINT)
	wallet.autowrap_mode = TextServer.AUTOWRAP_OFF
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	body = W.column(scroll, 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	message = W.label(layout, "", 15, W.GOLD)
	footer = HFlowContainer.new()
	footer.alignment = FlowContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("h_separation", 10)
	layout.add_child(footer)
	profile.guild.changed.connect(_wallet)
	resized.connect(_resize_content)
	_resize_content()
	if landing!="home" or detail_id!="":
		direct_detail=detail_id!=""
		var section := "gear" if landing=="gear" else "evolution"
		open_management(landing,detail_id,section,"lobby")
	else:
		_show("home")
		_fetch_rates()
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1, .2)

func _fit_window() -> void:
	var pixels := get_window().size
	var target := Vector2i(clampi(pixels.x, 320, 1180), clampi(pixels.y, 400, 740))
	if get_window().content_scale_size != target:
		get_window().set_deferred("content_scale_size", target)

func _exit_tree() -> void:
	if is_instance_valid(sound): sound.stop()
	var window := get_window()
	if window and window.size_changed.is_connected(_fit_window):
		window.size_changed.disconnect(_fit_window)
		window.set_deferred("content_scale_size", stretch_before)

func _resize_content() -> void:
	if not margin: return
	var inset := 12 if size.x < 600 else 24
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side, inset)
	if is_instance_valid(crew_panel): crew_panel.adjust(size.x)
	if is_instance_valid(card_grid):
		card_grid.columns = clampi(floori((size.x - inset * 2 - 16) / 150.0), 1, 5)

func _wallet() -> void:
	wallet.text = "%d Lệnh" % profile.guild.state().tickets
	wallet.tooltip_text = "Lệnh Chiêu Mộ"

func _note(value: String) -> void:
	message.text = value
	message.visible = not value.is_empty()

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _show(which: String) -> void:
	if reveal and reveal.is_running(): _finish_reveal()
	crew_panel=null
	view_name = which
	_clear(body)
	_clear(footer)
	card_grid = null
	card_controls.clear()
	repeat_button = null
	skip_button = null
	reveal = null
	scroll.scroll_vertical = 0
	_note("")
	_wallet()
	back.disabled = waiting
	match which:
		"home": _home()
		"rates": _rates()
		"roster": _roster()
		"history": _history()
		"results": _results()
		"crew":
			crew_panel=CrewScene.instantiate()
			body.add_child(crew_panel)
			crew_panel.setup(self,crew_memory.get("view","list"),crew_memory.get("id",""),crew_memory.get("tab","overview"))
	_resize_content()

func _back() -> void:
	if waiting: return
	if view_name=="crew":
		crew_panel.back()
	elif view_name=="home" and return_to_crew:
		return_to_crew=false
		_show("crew")
	elif view_name=="home":
		_leave()
	elif view_name == "results" and history_batch:
		_show("history")
	else: _show("home")

func _leave() -> void:
	if closed.has_connections():
		closed.emit()
	else: get_tree().change_scene_to_file("res://game/main.tscn")

func _grid() -> GridContainer:
	card_grid = GridContainer.new()
	card_grid.add_theme_constant_override("h_separation", 9)
	card_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(card_grid)
	_resize_content()
	return card_grid

func _home() -> void:
	heading.text = "Công Hội"
	var banner := Panel.new()
	banner.clip_contents = true
	banner.custom_minimum_size.y = 200
	body.add_child(banner)
	var bg := TextureRect.new()
	bg.texture = preload("res://art/arenas/meridian-guild.webp")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", W.frame(Color(.035,.08,.13,.9), Color("#8c815f"), 8))
	banner.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var copy := W.column(band, 0)
	W.label(copy, "Bến hẹn Tinh Hải", 24, W.GOLD)
	W.label(copy, "Dùng Lệnh Chiêu Mộ để mời đồng đội. Gặp lại đồng đội đã có sẽ nhận mảnh nâng sao.", 15)
	var lineup := HBoxContainer.new()
	body.add_child(lineup)
	var featured: Array = Catalog.rules.featured.duplicate()
	if not policy.is_empty():
		var cap: String = policy.caps[str(profile.data.hero.tier)]
		for entry in Catalog.all().values():
			if entry.rank == cap and entry.id not in featured:
				featured[0] = entry.id
				break
	for id in featured:
		var entry: Dictionary = Catalog.all()[id]
		var access := ""
		if not policy.is_empty():
			for tier in range(1,5):
				if policy.ranks.find(policy.caps[str(tier)]) >= policy.ranks.find(entry.rank):
					access = "Có thể chiêu mộ" if tier<=profile.data.hero.tier else "Mở ở nghề bậc %d" % tier
					break
		W.card(lineup, entry, Catalog.initial(entry.rank), 92, access)
	var hero: Dictionary = profile.data.hero
	var info := "Nghề bậc %d  ·  %s" % [hero.tier, hero.job]
	if not policy.is_empty():
		info += "   |   Tối đa %s   |   Bảo đảm %d/%d" % [policy.caps[str(hero.tier)],profile.guild.state().pity,policy.guarantee]
	W.label(body, info, 16, W.MINT)
	var links := HFlowContainer.new()
	body.add_child(links)
	W.action(links, "Tỷ lệ", _show.bind("rates"))
	W.action(links, "Sổ chiêu mộ", _show.bind("roster"))
	W.action(links, "Đồng đội sở hữu",open_management.bind("list","","overview","home"))
	W.action(links, "Lịch sử", func(): history_page = 0; _show("history"))
	var price := int(Catalog.rules.ticket_gold)
	W.action(links, "Đổi 1 Lệnh · %d vàng" % price, _exchange)
	W.label(body, "Vàng hiện có  ·  %d" % profile.data.gold, 14, W.SOFT)
	if profile.guild.state().pending.is_empty():
		W.action(footer, "Chiêu mộ ×1", _summon.bind(1))
		W.action(footer, "Chiêu mộ ×10", _summon.bind(10), true)
	else:
		W.action(footer, "Tiếp tục lượt ×%d" % profile.guild.state().pending.count, _summon.bind(int(profile.guild.state().pending.count)), true)

func _exchange() -> void:
	if waiting: return
	var result := profile.guild.exchange()
	if result.ok: _show("home")
	_note("Đã nhận 1 Lệnh Chiêu Mộ." if result.ok else result.message)

func _fetch_rates() -> void:
	if loading_rates: return
	loading_rates = true
	var config := await gateway.request_data("config")
	loading_rates = false
	if config.has("rates") and config.has("caps") and config.has("guarantee"):
		policy = config
	if view_name in ["rates","roster","home"] and not waiting:
		var old_note := message.text
		_show(view_name)
		_note(old_note)

func _rates() -> void:
	heading.text = "Tỷ lệ"
	if policy.is_empty():
		W.label(body, "Đang tải tỷ lệ…" if loading_rates else "Chưa tải được tỷ lệ từ máy chủ.", 18)
		W.action(footer, "Tải lại", _fetch_rates)
		return
	var job := str(profile.data.hero.tier)
	W.label(body, "Nghề bậc %s  ·  Phẩm chất cao nhất %s" % [job,policy.caps[job]], 21, W.GOLD)
	W.label(body, "Bảo đảm nhận %s trong %d lần. Nhận phẩm chất này sẽ bắt đầu lại bộ đếm. Tiến độ hiện tại %d/%d." % [policy.caps[job],policy.guarantee,profile.guild.state().pity,policy.guarantee], 16, W.SOFT)
	for rate in policy.rates[job]:
		W.label(body, "%s    ·    %.2f%%" % [rate.rank,rate.basisPoints/100.0], 18, Catalog.tint(rate.rank))

func _roster() -> void:
	heading.text = "Đồng đội"
	var grid := _grid()
	for entry in Catalog.all().values():
		var idx := profile.guild.roster_index(entry.id)
		var level := int(profile.data.recruits[idx].evolution) if idx>=0 else Catalog.initial(entry.rank)
		var available := true
		if not policy.is_empty():
			available = policy.ranks.find(entry.rank) <= policy.ranks.find(policy.caps[str(profile.data.hero.tier)])
		var status := "Đã sở hữu" if idx>=0 else ("Chưa sở hữu" if available else "Khóa theo nghề")
		var slot := W.column(grid, 3)
		W.card(slot, entry, level, 86, status)
		if idx>=0: W.action(slot, "Nâng sao", _open_detail.bind(entry.id))

func _open_detail(id: String) -> void:
	open_management("detail",id,"evolution","roster")

func open_management(screen: String,id: String,section: String,origin: String) -> void:
	if waiting: return
	crew_origin=origin
	return_to_crew=false
	crew_memory.view=screen
	crew_memory.id=id
	crew_memory.tab=section
	_show("crew")

func guild_from_crew() -> void:
	crew_memory=crew_panel.state()
	return_to_crew=true
	_show("home")
	if policy.is_empty(): _fetch_rates()

func exit_crew() -> void:
	if crew_origin in ["home","roster"]: _show(crew_origin)
	else: _leave()

func _history() -> void:
	heading.text = "Lịch sử"
	var records: Array = profile.guild.state().history
	if records.is_empty():
		W.label(body, "Chưa có lượt chiêu mộ. Kết quả sẽ được ghi lại tại đây.", 17, W.SOFT)
		return
	history_page = clampi(history_page, 0, ceili(records.size()/12.0)-1)
	for offset in range(history_page*12, mini(records.size(),(history_page+1)*12)):
		var record: Dictionary = records[records.size()-1-offset]
		var date := Time.get_datetime_string_from_unix_time(int(record.time),true)
		W.action(body, "%s UTC   ·   Chiêu mộ ×%d" % [date,record.results.size()], _review.bind(record))
	if history_page>0: W.action(footer, "Mới hơn", _history_move.bind(-1))
	if (history_page+1)*12<records.size(): W.action(footer, "Cũ hơn", _history_move.bind(1))

func _history_move(step: int) -> void:
	history_page += step
	_show("history")

func _review(record: Dictionary) -> void:
	history_batch = true
	results = record.results
	_show("results")

func _summon(count: int) -> void:
	if waiting or (reveal and reveal.is_running()): return
	var reserved := profile.guild.reserve(count)
	if not reserved.ok:
		_note(reserved.message)
		return
	waiting = true
	back.disabled = true
	for part in [body,footer]:
		for button in part.find_children("*","Button",true,false): button.disabled = true
	_note("Đang mở ấn chiêu mộ…")
	var order: Dictionary = reserved.order
	var receipt := await gateway.request_data("draw", order)
	var result := profile.guild.resolve(receipt) if not receipt.is_empty() else profile.guild.connection_failed()
	waiting = false
	if not result.get("ok",false):
		_show("home")
		_note(result.message)
		return
	latest_count = int(order.count)
	history_batch = false
	results = result.results
	_show("results")

func _results() -> void:
	heading.text = "Kết quả"
	var parent: Control
	if results.size()==1:
		var center := CenterContainer.new()
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(center)
		parent = center
	else: parent = _grid()
	for result in results:
		var entry: Dictionary = Catalog.all()[result.id]
		var status := "NEW  ·  Đồng đội mới" if result["new"] else "TRÙNG  ·  +%d mảnh" % result.fragments
		var panel := W.card(parent, entry, result.level, 170 if results.size()==1 else 73, status)
		if results.size()==1: panel.custom_minimum_size.x = 228
		card_controls.append(panel)
	W.action(footer, "Đóng", _back)
	W.action(footer, "Đồng đội", open_management.bind("list","","overview","home"))
	if history_batch: return
	skip_button = W.action(footer, "Bỏ qua", _finish_reveal)
	repeat_button = W.action(footer, "Tiếp ×%d" % latest_count, _summon.bind(latest_count), true)
	repeat_button.disabled = true
	# Animate the inner VBox because layout containers reset the outer panel transform.
	reveal = create_tween().set_parallel(true)
	for i in card_controls.size():
		var inner: Control = card_controls[i].get_child(0)
		inner.resized.connect(_center_flip.bind(inner))
		_center_flip(inner)
		inner.scale.x = .02
		inner.modulate.a = 0
		reveal.tween_property(inner,"scale:x",1.0,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(.08*i)
		reveal.tween_property(inner,"modulate:a",1.0,.27).set_delay(.08*i)
		if Catalog.initial(results[i].rank) >= 4:
			reveal.tween_property(card_controls[i],"modulate",Color(1.45,1.32,1.1),.17).set_delay(.08*i+.15)
			reveal.tween_property(card_controls[i],"modulate",Color.WHITE,.32).set_delay(.08*i+.34)
	reveal.finished.connect(_finish_reveal)

func _center_flip(inner: Control) -> void:
	inner.pivot_offset = inner.size * .5

func _finish_reveal() -> void:
	if reveal: reveal.kill()
	for card in card_controls:
		card.modulate = Color.WHITE
		var inner: Control = card.get_child(0)
		inner.scale = Vector2.ONE
		inner.modulate = Color.WHITE
	if is_instance_valid(repeat_button): repeat_button.disabled = false
	if is_instance_valid(skip_button): skip_button.hide()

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
var from_locked_list := false
var exit_tab := ""
var direct_detail := false
var return_to_crew := false
var view_name := "home"
var gateway := Gateway.new()
var sound := AudioStreamPlayer.new()
const BannerArt=preload("res://game/guild/banner_art.gd")
var banner_id := "standard"
var codex:=preload("res://game/guild/character_codex.gd").new()
var chosen_job := ""
var rates_tab := "rank"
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
var crew_backdrop: Panel
var crew_wallet:=HBoxContainer.new()
var resource_values: Array[Label]=[]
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
	hall_light.texture = preload("res://art/dungeon/ash-hall.webp")
	hall_light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall_light.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hall_light.modulate = Color(.47,.52,.61,.90)
	hall_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hall_light)
	hall_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crew_backdrop=Panel.new()
	crew_backdrop.add_theme_stylebox_override("panel",preload("res://game/party/sanctum_art.gd").plate(2,6,Color("#ab9fad")))
	crew_backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(crew_backdrop)
	crew_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	head.add_child(crew_wallet)
	crew_wallet.add_theme_constant_override("separation",3)
	for entry in [["Vàng",1],["Nguyên liệu",0],["Thể lực",5]]:
		var chip:=PanelContainer.new()
		chip.add_theme_stylebox_override("panel",preload("res://game/party/sanctum_art.gd").panel(Color("#d0becf"),4))
		chip.tooltip_text=entry[0]
		crew_wallet.add_child(chip)
		var row:=HBoxContainer.new()
		chip.add_child(row)
		var pic:=preload("res://game/party/sanctum_art.gd").picture(row,preload("res://game/party/sanctum_art.gd").icon(entry[1]))
		pic.custom_minimum_size=Vector2(19,19)
		var count:=W.label(row,"",14,W.GOLD)
		count.autowrap_mode=TextServer.AUTOWRAP_OFF
		resource_values.append(count)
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
		var section := landing if landing in ["gear","skills","jobs","overview"] else "evolution"
		open_management(landing,detail_id,section,"lobby")
	else:
		_show("home")
		_fetch_rates()
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1, .2)

func _fit_window() -> void:
	preload("res://game/mobile_frame.gd").fit(get_window())

func _exit_tree() -> void:
	if is_instance_valid(sound): sound.stop()
	var window := get_window()
	if window and window.size_changed.is_connected(_fit_window):
		window.size_changed.disconnect(_fit_window)
		window.set_deferred("content_scale_size", stretch_before)

func _resize_content() -> void:
	if not margin: return
	var inset := 8 if size.y < 500 else 16
	preload("res://game/mobile_frame.gd").pad(margin,inset)
	if is_instance_valid(crew_panel): crew_panel.adjust(size.x)
	if is_instance_valid(card_grid):
		card_grid.columns = clampi(floori((size.x - inset * 2 - 16) / 150.0), 1, 5)

func refresh_crew_wallet() -> void:
	for i in resource_values.size():
		var key:String=["gold","materials","stamina"][i]
		resource_values[i].text=str(profile.data.get(key,0))

func _wallet() -> void:
	crew_wallet.visible=view_name=="crew"
	if is_instance_valid(crew_backdrop): crew_backdrop.visible=crew_wallet.visible
	wallet.visible=not crew_wallet.visible
	refresh_crew_wallet()
	var item:=item_id()
	wallet.text = "%d Lệnh" % profile.guild.balance(item)
	wallet.tooltip_text = Catalog.rules.recruitment.items[item].name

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
		"roster": codex.open(self)
		"showcase": codex.showcase(self)
		"job_tree": codex.tree(self)
		"history": _history()
		"results": _results()
		"crew":
			crew_panel=CrewScene.instantiate()
			body.add_child(crew_panel)
			crew_panel.setup(self,crew_memory.get("view","list"),crew_memory.get("id",""),crew_memory.get("tab","overview"))
	_resize_content()

func _back() -> void:
	if waiting: return
	if view_name=="showcase" and from_locked_list:
		from_locked_list=false
		_show("crew")
	elif view_name in ["showcase","job_tree"]: _show("roster")
	elif view_name=="crew":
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
	var spread := BoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override("separation",8)
	body.add_child(spread)
	var banner := Panel.new()
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	banner.size_flags_stretch_ratio = 1.35
	banner.clip_contents = true
	banner.custom_minimum_size.y = clampf(size.y*.34,118,236)
	spread.add_child(banner)
	var bg := TextureRect.new()
	bg.texture = preload("res://art/dungeon/ash-hall.webp")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(bg)
	banner.resized.connect(frame_banner.bind(banner,bg))
	frame_banner(banner,bg)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", W.frame(Color(.035,.08,.13,.9), Color("#8c815f"), 8))
	banner.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var copy := W.column(band, 0)
	W.label(copy, "Khế ước tại Đại Sảnh Tro", 24, W.GOLD)
	var folio := PanelContainer.new()
	folio.add_theme_stylebox_override("panel",W.Rim.make(Color("#202e3bee"),W.GOLD.darkened(.2),13,true))
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(folio)
	var details := W.column(folio,7)
	var adapt := func():
		spread.vertical = size.x < 630
		banner.custom_minimum_size.y = 162 if spread.vertical else clampf(size.y*.53,180,420)
	resized.connect(adapt)
	spread.tree_exiting.connect(func(): if resized.is_connected(adapt): resized.disconnect(adapt),CONNECT_ONE_SHOT)
	adapt.call()
	selector(details)
	var odds:=current_odds()
	var ticket:Dictionary=Catalog.rules.recruitment.items[item_id()]
	W.label(details,"%s   ×%d   ·   Vàng %d" % [ticket.name,profile.guild.balance(item_id()),profile.data.gold],18,W.GOLD)
	if not policy.is_empty():
		W.label(details,"Nghề bậc %d   ·   Giới hạn %s" % [profile.data.hero.tier,policy.caps[str(profile.data.hero.tier)]],15,W.MINT)
	if not odds.is_empty():
		var counters:Dictionary=profile.guild.state().pity_pools.get(odds.group,{})
		var next := next_guarantee(odds,counters)
		if not next.is_empty():
			var count := int(counters.get(next.rank,0))
			var left := maxi(1,int(next.draws)-count)
			W.label(details,"Chậm nhất %d lượt nữa gặp hạng %s trở lên" % [left,next.rank],16,W.MINT)
			var track := ProgressBar.new()
			track.max_value = next.draws
			track.value = count
			track.show_percentage = false
			track.custom_minimum_size.y = 9
			details.add_child(track)
			W.label(details,"Quay đơn và ×10 cộng chung tiến độ của nhóm lệnh này.",13,W.SOFT)
		else: W.label(details,"Danh sách này chưa có mốc bảo đảm.",14,W.SOFT)
	elif not policy.is_empty(): W.label(details,"Bậc nghề hiện tại chưa có nhân vật hợp lệ trong banner này.",16,W.GOLD)
	else: W.action(details,"Tải thông tin chiêu mộ",_fetch_rates)
	var links := HFlowContainer.new()
	details.add_child(links)
	W.action(links, "Tỷ lệ", _show.bind("rates"))
	W.action(links, "Sổ tay nhân vật", _show.bind("roster"))
	W.action(links, "Đồng đội sở hữu",open_management.bind("list","","overview","home"))
	W.action(links, "Lịch sử", func(): history_page = 0; _show("history"))
	var price := int(ticket.gold)
	W.action(links, "Đổi 1 Lệnh · %d vàng" % price, _exchange)
	var missing := 10 - profile.guild.balance(item_id())
	if missing > 1 and profile.guild.state().pending.is_empty():
		var top_up := W.action(links,"Đổi đủ ×10 · %d lệnh / %d vàng" % [missing,missing*price],_exchange.bind(true))
		top_up.disabled = profile.data.gold < missing*price
	if profile.guild.state().pending.is_empty():
		for count in [1,10]:
			var button:=BannerArt.summon_button(footer,"Quay ×%d · %d lệnh" % [count,count],_summon.bind(count),count==10)
			button.disabled=odds.is_empty() or profile.guild.balance(item_id()) < count
			button.tooltip_text="%d %s / lượt quay ×%d" % [count,ticket.name,count]
	else:
		W.action(footer, "Tiếp tục lượt ×%d" % profile.guild.state().pending.count, _summon.bind(int(profile.guild.state().pending.count)), true)

func frame_banner(banner: Control,bg: TextureRect) -> void:
	if not is_instance_valid(banner) or not is_instance_valid(bg): return
	var source:=bg.texture.get_size()
	var scale_factor:=maxf(banner.size.x/source.x,banner.size.y/source.y)
	bg.size=source*scale_factor
	bg.position=Vector2((banner.size.x-bg.size.x)*.5,clampf(banner.size.y*.38-bg.size.y*.30,banner.size.y-bg.size.y,0))

func _exchange(fill_ten := false) -> void:
	if waiting: return
	var count := 10-profile.guild.balance(item_id()) if fill_ten else 1
	if count < 1: return
	var result := profile.guild.exchange(item_id(),count)
	if result.ok: _show("home")
	_note("Đã nhận %d %s." % [count,Catalog.rules.recruitment.items[item_id()].name] if result.ok else result.message)

func _fetch_rates() -> void:
	if loading_rates: return
	loading_rates = true
	var previous_id:=latest_receipt_id()
	var config := await gateway.request_data("config",{"job":profile.data.hero.tier,"profileId":profile.guild.state().profile_id})
	loading_rates = false
	if config.has("banners") and config.has("caps"):
		policy = config
		if not waiting and config.has("pools") and previous_id==latest_receipt_id():
			profile.guild.state().pity_pools=config.pools
			if profile.guild.state().pending.is_empty(): profile.guild.state().revision=int(config.get("revision",0))
		normalize_selection()
	if view_name in ["rates","roster","home"] and not waiting:
		var old_note := message.text
		_show(view_name)
		_note(old_note)

func latest_receipt_id() -> String:
	var history:Array=profile.guild.state().history
	return history.back().id if not history.is_empty() else ""

func _rates() -> void:
	heading.text = "Tỷ lệ"
	if policy.is_empty():
		W.label(body, "Đang tải tỷ lệ…" if loading_rates else "Chưa tải được tỷ lệ từ máy chủ.", 18)
		W.action(footer, "Tải lại", _fetch_rates)
		return
	var odds:=current_odds()
	if odds.is_empty():
		W.label(body,"Chưa có nhân vật hợp lệ cho lựa chọn này.",17)
		return
	W.label(body,Catalog.rules.recruitment.banners[banner_id].name+"   ·   Tỷ lệ thường",21,W.GOLD)
	var tabs:=HFlowContainer.new()
	body.add_child(tabs)
	for pair in [["rank","Phẩm chất"],["jobs","Nghề"],["heroes","Nhân vật"]]:
		W.action(tabs,pair[1],func(): rates_tab=pair[0]; _show("rates"),rates_tab==pair[0])
	var values:Dictionary=odds.rankRates if rates_tab=="rank" else odds[rates_tab]
	if rates_tab=="rank":
		var counters: Dictionary = profile.guild.state().pity_pools.get(odds.group,{})
		var floor_data := next_guarantee(odds,counters)
		var rates: Dictionary = odds.rankRates
		if not floor_data.is_empty() and int(counters.get(floor_data.rank,0))+1 >= int(floor_data.draws):
			rates = floor_data.get("rankRates",{})
		if not rates.is_empty():
			var parts:=PackedStringArray()
			for rank_id in rates: parts.append("%s %.2f%%" % [rank_id,100.0*float(rates[rank_id])])
			W.label(body,"Lượt kế tiếp · "+"   ".join(parts),16,W.MINT)
		for threshold in odds.floors:
			W.label(body,"Bảo đảm %s+ · %d/%d" % [threshold.rank,counters.get(threshold.rank,0),threshold.draws],14,W.SOFT)
	var keys:Array=Catalog.rules.recruitment.jobs.keys() if rates_tab=="jobs" else values.keys()
	for key in keys:
		var title:String=key
		if rates_tab=="jobs": title=Catalog.rules.recruitment.jobs[key].name
		if rates_tab=="heroes": title=Catalog.all()[key].name
		if rates_tab=="jobs":
			var row:=HBoxContainer.new()
			body.add_child(row)
			var emblem:=TextureRect.new()
			emblem.texture=BannerArt.icon(key)
			emblem.custom_minimum_size=Vector2(38,38)
			emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(emblem)
			var line:=W.label(row,"%s   ·   %.3f%%   ·   Trọng số gốc %d" % [title,100.0*float(values.get(key,0)),Catalog.rules.recruitment.jobs[key].weight],16)
			line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		else:
			W.label(body,"%s    ·    %.3f%%" % [title,100.0*values[key]],18,Catalog.tint(key) if rates_tab=="rank" else W.MINT)
		if rates_tab=="rank":
			var details:=PackedStringArray()
			for j in odds.byRank[key]:
				details.append("%s %.2f%%" % [Catalog.rules.recruitment.jobs[j].name,100.0*odds.byRank[key][j]])
			W.label(body," / ".join(details),14,W.SOFT)
	W.label(body,"Tỷ lệ trên đã tính theo banner, giới hạn nghề và danh sách hợp lệ. Khi đến mốc bảo hiểm, lượt đó đạt ít nhất phẩm chất được bảo đảm.",14,W.SOFT)

func item_id() -> String:
	return Catalog.rules.recruitment.banners[banner_id].item

# Floors arrive in descending rank order from the server. On tied deadlines
# the higher one takes precedence, just as it does when the server draws.
func next_guarantee(odds: Dictionary, counters: Dictionary) -> Dictionary:
	var next := {}
	var fewest := 2147483647
	for floor_data in odds.floors:
		var left := maxi(1,int(floor_data.draws)-int(counters.get(floor_data.rank,0)))
		if left < fewest:
			next = floor_data
			fewest = left
	return next

func current_odds() -> Dictionary:
	var banner:Dictionary=policy.get("banners",{}).get(banner_id,{})
	var key:=chosen_job if banner.get("select_job",false) else "all"
	return banner.get("options",{}).get(key,{})

func normalize_selection() -> void:
	if not policy.banners.has(banner_id): banner_id="standard"
	var b:Dictionary=policy.banners[banner_id]
	if not b.select_job: chosen_job=""
	elif not b.options.has(chosen_job): chosen_job=b.options.keys().front() if not b.options.is_empty() else ""

func selector(parent: Control) -> void:
	if policy.is_empty(): return
	var buttons:=HFlowContainer.new()
	parent.add_child(buttons)
	for key in policy.banners:
		W.action(buttons,policy.banners[key].name,select_banner.bind(key),banner_id==key)
	if not policy.banners[banner_id].select_job: return
	var options:Dictionary=policy.banners[banner_id].options
	var jobs:=OptionButton.new()
	jobs.custom_minimum_size.y=44
	jobs.add_theme_constant_override("icon_max_width",30)
	for key in options:
		jobs.add_icon_item(BannerArt.icon(key),Catalog.rules.recruitment.jobs[key].name)
	parent.add_child(jobs)
	if not options.is_empty():
		jobs.select(options.keys().find(chosen_job))
		jobs.item_selected.connect(func(i): chosen_job=options.keys()[i]; _show("home"))

func select_banner(key: String) -> void:
	if waiting or not profile.guild.state().pending.is_empty(): return
	banner_id=key
	normalize_selection()
	_show("home")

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
		W.action(body, "%s UTC   ·   %s ×%d" % [date,Catalog.rules.recruitment.banners.get(record.get("banner","standard"),{}).get("name","Chiêu mộ"),record.results.size()], _review.bind(record))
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
	if profile.guild.state().pending.is_empty() and current_odds().is_empty():
		_note("Hãy chọn banner có nhân vật hợp lệ.")
		return
	var reserved := profile.guild.reserve(count,banner_id,chosen_job)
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
	var result:Dictionary
	if receipt.get("rejected",false): result=profile.guild.reject_order()
	elif receipt.is_empty(): result=profile.guild.connection_failed()
	else: result=profile.guild.resolve(receipt)
	waiting = false
	if not result.get("ok",false):
		_show("home")
		_note(result.message)
		if receipt.get("rejected",false): _fetch_rates()
		return
	banner_id=order.get("banner","standard")
	chosen_job=order.get("chosenJob","")
	latest_count = int(order.count)
	history_batch = false
	results = result.results
	_show("results")

func _results() -> void:
	heading.text = "Kết quả"
	var fresh := 0
	var fragments := 0
	for result in results:
		if result["new"]: fresh += 1
		fragments += int(result.fragments)
	W.label(body,"%d lượt · %d đồng đội mới · %d mảnh từ bản trùng" % [results.size(),fresh,fragments],16,W.GOLD,true)
	var parent: Control
	if results.size()==1:
		var center := CenterContainer.new()
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(center)
		parent = center
	else: parent = _grid()
	for result in results:
		var entry: Dictionary = Catalog.all()[result.id].duplicate()
		entry.rank=result.rank
		entry.job=Catalog.rules.recruitment.jobs.get(result.get("job_id",entry.job_id),Catalog.rules.recruitment.legacy_jobs.get(result.get("job_id",""),{"name":entry.job})).name
		var status := "NEW  ·  Đồng đội mới" if result["new"] else "TRÙNG  ·  +%d mảnh" % result.fragments
		if result.get("pity_triggered","")!="": status+=" · Bảo hiểm "+str(result.pity_triggered)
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

extends Control

const W = preload("res://game/guild/widgets.gd")
const Rim = preload("res://game/relic_frame.gd")
const Routes = preload("res://game/sea_routes.gd")
const ICONS = preload("res://art/dungeon/emblems.svg")
const SECTIONS = [["routes","Hầm ngục"],["voyages","Di tích"],["tower","Tháp"],["dungeons","Phó bản"]]
const SIX = [Vector2(.14,.68),Vector2(.40,.53),Vector2(.66,.72),Vector2(.86,.48),Vector2(.60,.26),Vector2(.28,.22)]
const THREE = [Vector2(.18,.65),Vector2(.46,.4),Vector2(.79,.57)]
var host
var profile
var section: String
var locations: Array[Dictionary] = []
var markers: Array[Button] = []
var selection := 0
var chart := Rect2()
var art: Texture2D
var header := HBoxContainer.new()
var tabs := HBoxContainer.new()
var panel := PanelContainer.new()
var notes := VBoxContainer.new()
var scroll := ScrollContainer.new()
var sidebar := VBoxContainer.new()
var launch := Button.new()
var title := Label.new()
var wallet := Label.new()
var refresh_in := 1.0
var energy_seen := -1
var day_seen := -1

func setup(game) -> void:
	host = game
	profile = host.profile
	section = host.section_tab
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	var region := ""
	match section:
		"voyages":
			var sea: Dictionary = Routes.REGIONS.data[host.voyage_region]
			art = load(sea.chart)
			region = sea.name
			for stage in sea.stages: add_location(stage.kind,stage.level,stage.name)
		"routes":
			art = preload("res://art/dungeon/citadel-map.webp")
			region = profile.MAPS.chapters[host.map_chapter].name
			for i in 6:
				var kind: String = ["normal","normal","normal","elite","elite","shrine"][i]
				var level: int = host.map_chapter*3+i+1 if i<3 else (host.map_chapter*2+i-2 if i<5 else host.map_chapter+1)
				add_location(kind,level,["Tiền sảnh","Hành lang","Gian tế lễ","Phòng hộ vệ","Phòng thủ lĩnh","Điện thờ"][i])
		"tower":
			art = preload("res://art/dungeon/hollow-throne.webp")
			region = "Tháp Bóng Tối"
			var floor_no := mini(500, int(profile.data.get("tower_cleared",0))+1)
			var start := clampi(floor_no-1,1,498)
			for n in range(start,start+3):
				add_location("tower",n,"Tầng %d" % n)
				if n == floor_no: selection = locations.size()-1
		"dungeons":
			art = preload("res://art/arenas/tide-archive.webp")
			region = "Phó bản ngày"
			for kind in ["archive","forge","vault"]: add_location(kind,host.dungeon_level,host.ACT_NAMES[kind])
	if section == "voyages":
		selection = clampi(int(profile.data.get("voyage_cleared",0))-2*host.voyage_region,0,2)
	if section == "routes": selection = clampi(int(profile.data.stage)-host.map_chapter*3-1,0,2)
	add_child(header)
	header.add_theme_constant_override("separation",9)
	host._button(header,"‹ Đại sảnh",host._show_tab.bind("harbor"))
	title.text = region
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	Rim.heading(title)
	title.add_theme_font_size_override("font_size",23)
	title.add_theme_color_override("font_color", Color("#ffedc1"))
	title.add_theme_constant_override("outline_size",5)
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wallet.add_theme_color_override("font_color",W.GOLD)
	wallet.add_theme_constant_override("outline_size",4)
	header.add_child(wallet)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",Rim.make(Color("#182838"),Color("#bc9964"),11,true))
	panel.add_child(sidebar)
	sidebar.add_theme_constant_override("separation",4)
	if section != "tower":
		var selector := OptionButton.new()
		selector.fit_to_longest_item = false
		selector.clip_text = true
		selector.custom_minimum_size.y = 40
		sidebar.add_child(selector)
		match section:
			"voyages":
				for sea in Routes.REGIONS.data: selector.add_item(sea.name)
				selector.select(host.voyage_region)
			"routes":
				for i in profile.MAPS.chapters.size(): selector.add_item("%d · %s" % [i+1,profile.MAPS.chapters[i].name])
				selector.select(host.map_chapter)
			"dungeons":
				for i in profile.TIER_UNLOCKS.size():
					selector.add_item("Độ khó %d · Tầng %d" % [i+1,profile.TIER_UNLOCKS[i]])
					selector.set_item_disabled(i,profile.TIER_UNLOCKS[i]>int(profile.data.get("tower_cleared",0)))
				selector.select(host.dungeon_level-1)
		selector.item_selected.connect(func(i):
			match section:
				"voyages": host.voyage_region = i
				"routes": host.map_chapter = i
				"dungeons": host.dungeon_level = i+1
			host._show_tab("activities"))
	sidebar.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(notes)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	notes.add_theme_constant_override("separation",5)
	sidebar.add_child(launch)
	launch.name = "Challenge"
	launch.custom_minimum_size.y = 44
	launch.add_theme_stylebox_override("normal",Rim.make(Color("#805326"),Color("#ffda88")))
	launch.pressed.connect(func(): host._challenge(locations[selection].kind,locations[selection].level))
	add_child(tabs)
	for pair in SECTIONS:
		var t: Button = host._button(tabs,pair[1],func(): host.section_tab=pair[0]; host._show_tab("activities"))
		var stamp := AtlasTexture.new()
		stamp.atlas = ICONS
		var cell := ICONS.get_size()/Vector2(3,2)
		var tile: int = {"routes":1,"voyages":0,"tower":4,"dungeons":5}[pair[0]]
		stamp.region = Rect2(Vector2(tile%3,floori(tile/3.0))*cell,cell)
		t.icon = stamp
		t.expand_icon = true
		t.add_theme_constant_override("icon_max_width",30)
		t.clip_text = true
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		if section == pair[0]: t.add_theme_stylebox_override("normal",Rim.make(Color("#81572d"),W.GOLD))
	for i in locations.size():
		var marker := Button.new()
		marker.flat = true
		for state in ["normal","hover","pressed","focus"]: marker.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		marker.tooltip_text = locations[i].name
		marker.accessibility_name = locations[i].name
		marker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		marker.pressed.connect(select.bind(i))
		marker.focus_entered.connect(queue_redraw)
		marker.focus_exited.connect(queue_redraw)
		add_child(marker)
		markers.append(marker)
	resized.connect(arrange)
	select(selection)
	arrange()

func add_location(kind: String, level: int, caption: String) -> void:
	locations.append({"kind":kind,"level":level,"name":caption})

func available(p: Dictionary) -> bool:
	return profile.activity_allowed(p.kind,p.level) and (p.kind not in ["forge","shrine"] or not profile.daily_team(profile.daily_day()).is_empty())

func select(i: int) -> void:
	selection = i
	var p := locations[i]
	for c in notes.get_children():
		notes.remove_child(c)
		c.queue_free()
	scroll.scroll_vertical = 0
	if host.message != "": W.label(notes,host.message,13,W.GOLD)
	var category: String = {"normal":"Thường","elite":"Tinh anh","shrine":"Điện thờ","voyage":"Thường","voyage_elite":"Tinh anh","tower":"Tháp","archive":"Sách EXP","vault":"Vàng","forge":"Sách bậc"}[p.kind]
	W.label(notes, category.to_upper(),12,W.GOLD)
	Rim.heading(W.label(notes,p.name,20,Color("#fff1cf")))
	var loot: String = profile.map_item(p.kind,p.level)
	if loot == "": loot = host.loot_label(profile.activity_loot(p.kind,p.level))
	W.label(notes,"Thưởng · "+loot,15,W.MINT)
	var slots: Array = profile.formations.active()
	if p.kind in ["forge","shrine"]:
		slots = profile.daily_team(profile.daily_day()).map(func(h): return h.character_id)
	W.label(notes,"Đội %d LC · ×%.2f" % [profile.formations.power(slots),profile.formations.power_factor(slots)],14,W.GOLD)
	if section == "voyages":
		var hero: Dictionary = profile.data.hero
		var encounter_stage: Dictionary = Routes.encounter(p.kind, p.level).stage
		W.label(notes,"Địch %d LC" % Routes.encounter_power(hero,encounter_stage),14,Color("#ffad91"))
		if encounter_stage.has("boss_cast"):
			W.label(notes,"Giữ tuyệt kỹ để ngắt " + str(encounter_stage.boss_cast.name),13,W.SOFT)
		W.label(notes, "Chủ tướng  " + Routes.badge(Routes.enemy_rating(hero,0)),14)
		var maximum := 3 if p.kind == "voyage_elite" else 1
		W.label(notes,"Địch  %s  →  %s" % [Routes.badge(Routes.enemy_rating(hero,1 if maximum==3 else 0)), Routes.badge(Routes.enemy_rating(hero,maximum))],14)
		var quest := Routes.promotion_quest(hero)
		if not quest.is_empty():
			var target := Routes.encounter("voyage_elite",quest.boss)
			W.label(notes,"Thi hạng %s · %s · Hạ %s" % [quest.rank,"Job 4" if quest.level==0 else "Cấp %d" % quest.level,target.region.monsters.boss],13,W.SOFT)
			if profile.data.get("voyage_promotion","") == quest.rank:
				host._button(notes,"Nhận hạng "+quest.rank,func(): profile.claim_voyage_promotion(); host._show_tab("activities"))
	if p.kind in ["shrine","forge"]:
		var eligible: Array = profile.daily_team(profile.daily_day())
		W.label(notes,"%s · %d tướng hợp lệ" % [profile.DAILY_LABEL[profile.daily_day()],eligible.size()],14)
		if not eligible.is_empty(): W.label(notes,", ".join(eligible.map(func(h): return h.name)),13,W.SOFT)
	if section == "dungeons":
		art = {"archive":preload("res://art/arenas/tide-archive.webp"),"forge":preload("res://art/arenas/rune-forge.webp"),"vault":preload("res://art/arenas/sunken-vault.webp")}[p.kind]
		for key in ["exp_books","rank_books"]:
			var grade: int = profile.data.hero.get("training_grade",0)
			var count: int = profile.data.get(key,0)
			var use: Button = host._button(notes,("Dùng sách EXP · %d" % count) if key=="exp_books" else ("Luyện bậc · %d/%d sách" % [count,grade+1]),host._use_book.bind(key))
			use.disabled = count<=0 or (key=="rank_books" and (grade>=20 or count<grade+1))
	if section == "tower":
		W.label(notes,"Đã vượt %d / 500 tầng" % profile.data.get("tower_cleared",0),15)
		if int(p.level)%10==0: W.label(notes,"Tầng thủ lĩnh",14,W.GOLD)
	var unlocked := available(p)
	var ready: bool = unlocked and profile.map_ready(p.kind,p.level)
	if p.kind != "tower":
		W.label(notes,"Còn %d/%d lượt hôm nay" % [profile.map_left(p.kind,p.level),profile.MAPS.limits[p.kind]],14,W.SOFT)
	if not unlocked and section == "voyages":
		var need: int = p.level-1 if p.kind=="voyage" else (host.voyage_region+1)*2
		W.label(notes,"Mở sau "+str(Routes.encounter("voyage",need).stage.name),14,W.GOLD)
	launch.disabled = not ready
	launch.text = "Thách đấu" if p.kind=="tower" else "Xuất trận  ·  %d TL" % profile.MAPS.cost[p.kind]
	if not ready: launch.text = "Chưa mở" if not unlocked else "Hết lượt hoặc thể lực"
	energy_seen = int(profile.data.stamina)
	day_seen = int(profile.data.get("map_day",-1))
	wallet.text = "%d / %d TL" % [profile.data.stamina,profile.MAPS.stamina_cap]
	queue_redraw()

func _process(dt: float) -> void:
	if not profile or not is_visible_in_tree(): return
	refresh_in -= dt
	if refresh_in > 0: return
	refresh_in = 1
	profile.refresh_energy()
	if energy_seen != int(profile.data.stamina) or day_seen != int(profile.data.map_day):
		var offset := scroll.scroll_vertical
		select(selection)
		scroll.set_deferred("scroll_vertical",offset)

func cleared(p: Dictionary) -> bool:
	match p.kind:
		"normal": return p.level <= int(profile.data.best_stage)
		"elite": return p.level <= int(profile.data.get("elite_cleared",0))
		"voyage": return p.level <= int(profile.data.get("voyage_cleared",0))
		"voyage_elite": return profile.data.get("voyage_boss_wins",{}).has(str(p.level))
		"tower": return p.level <= int(profile.data.get("tower_cleared",0))
	return false

func arrange() -> void:
	var portrait := size.x < 540 and size.y > size.x
	var foot := 48.0
	header.position = Vector2(7,3)
	header.size = Vector2(maxf(1,size.x-14),44)
	tabs.position = Vector2(4,size.y-foot)
	tabs.size = Vector2(maxf(1,size.x-8),foot-2)
	var right := clampf(size.x*.32,202,350)
	if portrait:
		var split := size.y*.41
		chart = Rect2(4,49,size.x-8,maxf(70,split-50))
		panel.position = Vector2(4,split)
		panel.size = Vector2(size.x-8,maxf(90,size.y-split-foot-5))
	else:
		chart = Rect2(6,50,maxf(1,size.x-right-19),maxf(60,size.y-54-foot))
		panel.position = Vector2(size.x-right-5,50)
		panel.size = Vector2(right,maxf(90,size.y-foot-54))
	var coords: Array = SIX if locations.size()==6 else THREE
	for i in markers.size():
		var point: Vector2 = chart.position + chart.size*coords[i]
		markers[i].position = point-Vector2(26,25)
		markers[i].size = Vector2(52,50)
	queue_redraw()

func _draw() -> void:
	if not art or size.x < 2 or size.y < 2: return
	var src := art.get_size()
	var crop := size/maxf(size.x/src.x,size.y/src.y)
	draw_texture_rect_region(art,Rect2(Vector2.ZERO,size),Rect2((src-crop)*.5,crop))
	if section == "voyages" and chart.has_area():
		draw_texture_rect_region(art,chart,Rect2(Vector2.ZERO,src))
		draw_rect(chart,Color("#d2b07d"),false,1)
	for band in [Rect2(0,0,size.x,74),Rect2(0,size.y-62,size.x,62)]:
		var dark := Color("#101827e8")
		var fades := PackedColorArray([dark,dark,Color.TRANSPARENT,Color.TRANSPARENT])
		if band.position.y>0: fades.reverse()
		draw_polygon(PackedVector2Array([band.position,Vector2(band.end.x,band.position.y),band.end,Vector2(0,band.end.y)]),fades)
	for i in range(1,markers.size()):
		var a := markers[i-1].get_rect().get_center()
		var b := markers[i].get_rect().get_center()
		draw_line(a,b,Color("#172837bb"),5,true)
		draw_dashed_line(a,b,Color("#ffe4a8"),2,7,true,true)
	for i in markers.size():
		var p := locations[i]
		var ctr := markers[i].get_rect().get_center()
		var unlocked := available(p)
		var rim := Color("#eac680") if unlocked else Color("#9da9ae")
		var radius := 20.0 if i == selection else 17.0
		if i == selection or markers[i].has_focus():
			draw_arc(ctr,radius+5,0,TAU,32,Color("#fff2bb"),2,true)
		draw_circle(ctr,radius,Color("#132534"),true,-1,true)
		draw_arc(ctr,radius,0,TAU,32,rim,2,true)
		var symbol := 0 if p.kind in ["voyage_elite","elite","tower"] else (2 if p.kind in ["forge","shrine","vault"] else 1)
		var cell := ICONS.get_size()/Vector2(3,2)
		draw_texture_rect_region(ICONS,Rect2(ctr-Vector2.ONE*radius,Vector2.ONE*radius*2),Rect2(Vector2(symbol,0)*cell,cell),Color.WHITE if unlocked else Color("#8d9195"))
		if cleared(p):
			var seal := ctr+Vector2(radius-4,radius-3)
			draw_circle(seal,7,Color("#195347"))
			draw_polyline(PackedVector2Array([seal+Vector2(-4,0),seal+Vector2(-1,3),seal+Vector2(4,-3)]),Color("#c9ffde"),1.5,true)
		elif not unlocked:
			var clasp := ctr+Vector2(radius-4,radius-3)
			draw_circle(clasp,7,Color("#202635"))
			draw_arc(clasp-Vector2(0,1),3,PI,TAU,12,Color("#e9e1ce"),1.4,true)
			draw_rect(Rect2(clasp-Vector2(4,0),Vector2(8,5)),Color("#e9e1ce"))
		var caption: String = str(p.level) if section=="tower" else (["Thường","Thường","Thường","Tinh anh","Tinh anh","Điện thờ"][i] if section=="routes" else p.name)
		var w := minf(chart.size.x*.32,150)
		var x := clampf(ctr.x-w*.5,1,maxf(1,chart.end.x-w))
		var pos := Vector2(x,ctr.y+radius+16)
		draw_string_outline(ThemeDB.fallback_font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,w,13,5,Color("#182130"))
		draw_string(ThemeDB.fallback_font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,w,13,Color("#fff1ce"))


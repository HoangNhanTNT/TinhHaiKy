extends VBoxContainer

const Profession = preload("res://game/party/profession_art.gd")

const W = preload("res://game/guild/widgets.gd")
const Tile = preload("res://game/party/formation_tile.gd")
const C = preload("res://game/guild/catalog.gd")
var desk
var profile
var preset := ""
var draft: Array = []
var selected := ""
var bench: GridContainer
var line_filter:=-1
var stage_rows:=[]
var power_label:Label

func setup(screen) -> void:
	desk=screen
	profile=screen.profile
	select_preset(profile.data.active_formation)

func dirty() -> bool:
	return not draft.is_empty() and draft!=profile.data.formations[preset]

func select_preset(key: String) -> void:
	preset=key
	draft=profile.data.formations[key].duplicate()
	selected=""
	refresh()

func refresh() -> void:
	desk.clear_children(self)
	var presets := HFlowContainer.new()
	add_child(presets)
	for num in int(C.progression.presets):
		var key:=str(num+1)
		var caption := "Đội %s%s" % [key," • Đang dùng" if key==profile.data.active_formation else ""]
		W.action(presets,caption,request_preset.bind(key),key==preset)
	if dirty() or preset!=profile.data.active_formation:
		W.label(self,"Lực chiến dự kiến   %d · ×%.2f" % [profile.formations.power(draft),profile.formations.power_factor(draft)],20,W.GOLD)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel",W.Rim.make(Color("#1a2834"),W.GOLD.darkened(.2),4,true))
	add_child(field)
	var map := TextureRect.new()
	map.texture=preload("res://art/dungeon/ash-crypt.webp")
	map.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field.add_child(map)
	var ranks:=GridContainer.new()
	ranks.columns=6 if desk.shell.size.x>=575 else 3
	field.add_child(ranks)
	stage_rows=[ranks]
	for slot in draft.size():
		tile(ranks,draft[slot],slot)
	var strip_plate:=PanelContainer.new()
	strip_plate.add_theme_stylebox_override("panel",preload("res://game/party/sanctum_art.gd").plate(1,4))
	add_child(strip_plate)
	var strip:=HFlowContainer.new()
	strip_plate.add_child(strip)
	for i in 4:
		var filter:=W.action(strip,["Tất cả","Hàng trước","Hàng giữa","Hàng sau"][i],show_line.bind(i-1))
		preload("res://game/party/sanctum_art.gd").dress_button(filter,true)
		filter.toggle_mode=true
		filter.set_pressed_no_signal(line_filter==i-1)
	power_label=W.label(strip,"%d LC" % profile.formations.power(draft),16,W.GOLD)
	power_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	power_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if desk.shell.closed.has_connections():
		var fight:=W.action(strip,"Vào trận",deploy,true)
		fight.add_theme_stylebox_override("normal",preload("res://game/party/sanctum_art.gd").plate(3))
		fight.add_theme_color_override("font_color",Color("#442815"))
	bench = GridContainer.new()
	adjust(desk.shell.size.x)
	add_child(bench)
	for id in profile.crew.sorted_ids({}, "power", false):
		var actual:int=floori(draft.find(id)/2.0) if id in draft else profile.formations.preference(profile.crew.hero(id))[0]
		if line_filter<0 or actual==line_filter: tile(bench,id,-1)
	if bench.get_child_count()==0: W.label(self,"Chưa có nhân vật ở hàng này.",14,W.SOFT)
	var actions := HFlowContainer.new()
	add_child(actions)
	if selected!="" and selected!="player" and selected in draft:
		W.action(actions,"Rút khỏi đội",remove_selected)
	W.action(actions,"Tự xếp",auto_arrange)
	W.action(actions,"Xóa đồng đội",func(): desk.confirm("Giữ nhân vật chính và bỏ các đồng đội khỏi bản xếp này?",clear_team))
	var save_row:Control=desk.shell.footer
	desk.clear_children(save_row)
	if dirty(): W.action(save_row,"Lưu đội hình",save.bind(false),true)
	if preset!=profile.data.active_formation: W.action(save_row,"Lưu và dùng đội này",save.bind(true),true)

func deploy() -> void:
	if dirty() or preset!=profile.data.active_formation:
		desk.confirm("Lưu và dùng đội hình này cho trận kế tiếp?",save_and_deploy)
	else:
		desk.shell.exit_tab="battle"
		desk.shell._leave()

func save_and_deploy() -> void:
	var result:Dictionary=profile.formations.save(preset,draft,true)
	if not result.ok: desk.note(result.message); return
	desk.shell.exit_tab="battle"
	desk.shell._leave()

func show_line(line: int) -> void:
	line_filter=line
	refresh()

func adjust(width: float) -> void:
	if not stage_rows.is_empty() and is_instance_valid(stage_rows[0]):
		stage_rows[0].columns=6 if width>=575 else 3
	if is_instance_valid(bench): bench.columns=clampi(floori((width-40)/146.0),1,5)

func request_preset(key: String) -> void:
	if key==preset: return
	if dirty(): desk.confirm("Bỏ phần chỉnh sửa chưa lưu để xem đội %s?" % key,select_preset.bind(key))
	else: select_preset(key)

func tile(parent: Control,id: String,slot: int) -> void:
	var b := Tile.new()
	b.slot=slot
	b.board=self
	b.hero_id=id
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(44,104) if slot>=0 else Vector2(86,58)
	if slot>=0:
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var edge := W.SOFT.darkened(.5)
	if id!="":
		var h: Dictionary=profile.crew.combat_record(id)
		b.text=h.name if slot>=0 or id not in draft else "✓ "+str(h.name)
		b.tooltip_text="%s · Cấp %d · %d lực chiến" % [h.name,h.level,C.power(h)]
		if slot>=0: b.tooltip_text+=" · "+str(C.progression.lines[floori(slot/2.0)].name)
		b.icon=Profession.full(h) if slot>=0 else desk.portrait(id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",68 if slot>=0 else 40)
		edge=C.tint(h.quality) if h.has("quality") else W.GOLD
	else: b.text="+" if slot>=0 else "Ô trống"
	b.accessibility_name=b.tooltip_text if id!="" else "Ô trống"
	b.add_theme_stylebox_override("normal",W.Rim.make(Color("#38615be8") if selected==id and id!="" else Color("#21172012"),W.GOLD if selected==id and id!="" else edge,5))
	b.pressed.connect(cell_pressed.bind(id,slot))
	b.dropped.connect(move)
	if slot>=0:
		b.selected_slot = selected==id and id!=""
		b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
		b.add_theme_constant_override("outline_size",3)
	parent.add_child(b)

func cell_pressed(id: String,slot: int) -> void:
	if slot>=0 and selected!="" and selected!=id:
		move(selected,slot)
	else:
		selected="" if id==selected else id
		refresh()

func move(id: String,slot: int) -> void:
	if not profile.formations.assign(draft,id,slot):
		desk.note("Nhân vật chính phải luôn có mặt trong đội hình.")
		return
	selected=""
	refresh()

func remove_selected() -> void:
	if selected in draft and selected!="player" and selected!="":
		draft[draft.find(selected)]=""
		selected=""
		refresh()

func clear_team() -> void:
	for i in draft.size():
		if draft[i]!="player": draft[i]=""
	selected=""
	refresh()

func auto_arrange() -> void:
	draft=profile.formations.suggested()
	selected=""
	refresh()

func save(activate: bool) -> void:
	var result: Dictionary=profile.formations.save(preset,draft,activate)
	desk.note("Đã lưu đội %s%s." % [preset," và chọn ra trận" if activate else ""] if result.ok else result.message)
	refresh()

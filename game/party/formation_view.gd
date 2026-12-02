extends VBoxContainer

const W = preload("res://game/guild/widgets.gd")
const Tile = preload("res://game/party/formation_tile.gd")
const C = preload("res://game/guild/catalog.gd")
var desk
var profile
var preset := ""
var draft: Array = []
var selected := ""
var bench: GridContainer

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
	W.label(self,"Chọn hoặc kéo một nhân vật đến ô muốn xếp. Đội hình đã lưu có hiệu lực từ trận kế tiếp.",14,W.SOFT)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel",W.Rim.make(Color("#1a2834"),W.GOLD.darkened(.2),6,true))
	add_child(field)
	var map := TextureRect.new()
	map.texture=preload("res://art/arenas/blacktide-observatory.webp")
	map.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.modulate=Color(.87,.90,.92)
	map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field.add_child(map)
	var ranks:=HBoxContainer.new()
	field.add_child(ranks)
	for index in range(C.progression.lines.size()-1,-1,-1):
		var line:Dictionary=C.progression.lines[index]
		var lane:=W.column(ranks,2)
		var heading:=W.label(lane,line.name,15,W.GOLD,true)
		heading.add_theme_constant_override("outline_size",4)
		for row in line.y.size():
			var slot: int = index*2+row
			tile(lane,draft[slot],slot)
	var actions := HFlowContainer.new()
	add_child(actions)
	if selected!="" and selected!="player" and selected in draft:
		W.action(actions,"Rút khỏi đội",remove_selected)
	W.action(actions,"Tự xếp",auto_arrange)
	W.action(actions,"Xóa đồng đội",func(): desk.confirm("Giữ nhân vật chính và bỏ các đồng đội khỏi bản xếp này?",clear_team))
	W.label(self,"Đồng đội dự bị",18,W.GOLD)
	bench = GridContainer.new()
	adjust(desk.shell.size.x)
	add_child(bench)
	for id in profile.crew.sorted_ids({}, "power", false):
		if id not in draft: tile(bench,id,-1)
	if bench.get_child_count()==0: W.label(self,"Tất cả nhân vật đang có mặt trong đội này.",14,W.SOFT)
	var save_row:Control=desk.shell.footer
	desk.clear_children(save_row)
	W.action(save_row,"Lưu đội hình",save.bind(false),dirty()).disabled=not dirty()
	if preset!=profile.data.active_formation: W.action(save_row,"Lưu và dùng đội này",save.bind(true),true)

func adjust(width: float) -> void:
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
	b.custom_minimum_size=Vector2(60,74) if slot>=0 else Vector2(110,58)
	if slot>=0:
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var edge := W.SOFT.darkened(.5)
	if id!="":
		var h: Dictionary=profile.crew.hero(id)
		b.text=h.name
		b.tooltip_text="%s · Cấp %d · %d lực chiến" % [h.name,h.level,C.power(h)]
		b.icon=desk.portrait(id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",40)
		edge=C.tint(h.quality) if h.has("quality") else W.GOLD
	else: b.text="◇" if slot>=0 else "Ô trống"
	b.accessibility_name=b.tooltip_text if id!="" else "Ô trống"
	b.add_theme_stylebox_override("normal",W.Rim.make(Color("#38615be8") if selected==id and id!="" else Color("#1b29399e"),W.GOLD if selected==id and id!="" else edge,5))
	b.pressed.connect(cell_pressed.bind(id,slot))
	b.dropped.connect(move)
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

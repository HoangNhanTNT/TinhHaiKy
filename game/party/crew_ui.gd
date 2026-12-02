extends VBoxContainer

const W = preload("res://game/guild/widgets.gd")
const C = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
const Art = preload("res://game/hero_art.gd")
const Detail = preload("res://game/party/character_detail.gd")
const Board = preload("res://game/party/formation_view.gd")
const Sorts := {"power":"Lực chiến","rank":"Phẩm chất","level":"Level","evolution":"Tiến hóa","name":"Tên","received":"Ngày nhận"}
var shell
var profile
var view := "list"
var selected := ""
var tab := "overview"
var filters: Dictionary = {}
var sort_by := "power"
var ascending := false
var training_count := 1
var flash := ""
var summary: Label
var cards: GridContainer
var content: VBoxContainer
var board: Board
var details: Detail
var syncing := false
var dialog: ConfirmationDialog
var filter_open := false
var edit_guard := 0

func setup(host, page: String, id: String, detail_tab: String) -> void:
	shell=host
	profile=host.profile
	filters=host.crew_memory.get("filters",{})
	sort_by=host.crew_memory.get("sort","power")
	ascending=host.crew_memory.get("asc",false)
	view=page
	selected=id
	tab=detail_tab
	if id!="" and not profile.crew.hero(id).is_empty():
		profile.crew.mark_seen(id)
		view="detail"
	profile.crew.changed.connect(schedule_sync)
	render()

func state() -> Dictionary:
	return {"filters":filters.duplicate(),"sort":sort_by,"asc":ascending,"view":view,"id":selected if view=="detail" else "","tab":tab}

func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		if child==dialog: continue
		parent.remove_child(child)
		child.queue_free()

func note(message: String) -> void:
	shell._note(message)

func confirm(prompt: String, proceed: Callable) -> void:
	if is_instance_valid(dialog): return
	dialog=ConfirmationDialog.new()
	dialog.title="Xác nhận"
	dialog.dialog_text=prompt
	dialog.ok_button_text="Xác nhận"
	dialog.cancel_button_text="Hủy"
	add_child(dialog)
	dialog.canceled.connect(close_dialog)
	dialog.confirmed.connect(func():
		close_dialog()
		proceed.call())
	dialog.popup_centered(Vector2i(mini(360,int(shell.size.x)-24),150))

func close_dialog() -> void:
	if is_instance_valid(dialog): dialog.queue_free()
	dialog=null

func leaving(next: Callable) -> void:
	if is_instance_valid(board) and board.dirty():
		confirm("Rời đội hình và bỏ các vị trí vừa chỉnh chưa lưu?",next)
	else: next.call()

func go_guild() -> void:
	leaving(shell.guild_from_crew)

func navigate(to: String) -> void:
	if view==to: return
	leaving(func():
		view=to
		note("")
		render()
		shell.scroll.scroll_vertical=0)

func back() -> void:
	if view=="detail" and shell.crew_origin=="roster": shell._show("roster"); return
	if view=="detail" and shell.landing!="gear" and not shell.direct_detail: navigate("list")
	else: leaving(shell.exit_crew)

func render() -> void:
	clear_children(shell.footer)
	clear_children(self)
	board=null
	details=null
	cards=null
	var nav:=HFlowContainer.new()
	add_child(nav)
	W.action(nav,"Đồng đội",navigate.bind("list"),view=="list")
	W.action(nav,"Đội hình",navigate.bind("formation"),view=="formation")
	W.action(nav,"Công Hội",go_guild)
	summary=W.label(self,"",16,W.MINT)
	update_summary()
	content=W.column(self,10)
	if view=="formation":
		shell.heading.text="Đội hình"
		board=Board.new()
		content.add_child(board)
		board.setup(self)
	elif view=="detail":
		shell.heading.text="Hồ sơ"
		var prev_next:=HFlowContainer.new()
		content.add_child(prev_next)
		W.action(prev_next,"‹  Trước",cycle.bind(-1))
		W.action(prev_next,"Sau  ›",cycle.bind(1))
		draw_detail()
	else:
		shell.heading.text="Đồng đội"
		draw_list()
	content.modulate.a=.55
	create_tween().tween_property(content,"modulate:a",1.0,.16)

func update_summary() -> void:
	var count:int=profile.data.recruits.size()
	summary.text="%d nhân vật  ·  %d đồng đội   |   Đội %s   ·   %d lực chiến · ×%.2f" % [count+1,count,profile.data.active_formation,profile.formations.power(profile.formations.active()),profile.formations.power_factor(profile.formations.active())]

func draw_detail() -> void:
	if is_instance_valid(details):
		content.remove_child(details)
		details.queue_free()
	details=Detail.new()
	content.add_child(details)
	details.setup(self,selected,tab)

func draw_list() -> void:
	var search:=LineEdit.new()
	search.placeholder_text="Tìm theo tên nhân vật…"
	search.text=filters.get("search","")
	search.custom_minimum_size.y=44
	search.clear_button_enabled=true
	content.add_child(search)
	search.text_changed.connect(func(value): filters.search=value; refresh_cards())
	var tools:=HFlowContainer.new()
	content.add_child(tools)
	var filter_count:=filters.size()-int(filters.has("search"))
	var caption:="Bộ lọc (%d)" % filter_count if filter_count else "Bộ lọc"
	W.action(tools,caption,func(): filter_open=not filter_open; render(),filter_open)
	options(tools,Sorts.values(),Sorts.keys().find(sort_by),func(i): sort_by=Sorts.keys()[i]; refresh_cards())
	W.action(tools,"Tăng dần" if ascending else "Giảm dần",func(): ascending=not ascending; render())
	if filter_open:
		var controls:=HFlowContainer.new()
		content.add_child(controls)
		filter_choice(controls,"rank","Phẩm chất",C.rules.ranks.keys())
		filter_choice(controls,"job","Nghề",Jobs.JOBS.keys())
		filter_choice(controls,"stage","Tiến hóa",["Sao","Trăng","Mặt Trời"],true)
		filter_choice(controls,"team","Đội hình",["Trong đội","Dự bị"],true)
		W.action(controls,"Có thể nâng cấp",func():
			if filters.get("up",false): filters.erase("up")
			else: filters.up=true
			render(),filters.get("up",false))
		W.action(controls,"Xóa bộ lọc",func(): filters={"search":search.text}; render())
	cards=GridContainer.new()
	cards.add_theme_constant_override("h_separation",9)
	cards.add_theme_constant_override("v_separation",9)
	content.add_child(cards)
	refresh_cards()

func options(parent: Control,labels: Array,idx: int,changed: Callable) -> void:
	var menu:=OptionButton.new()
	menu.custom_minimum_size.y=44
	for item in labels: menu.add_item(str(item))
	menu.select(maxi(0,idx))
	menu.item_selected.connect(changed)
	parent.add_child(menu)

func filter_choice(parent: Control,key: String,title: String,values: Array,numeric := false) -> void:
	var idx:int=int(filters.get(key,0)) if numeric else values.find(filters.get(key,""))+1
	options(parent,[title]+values,idx,func(i):
		if i==0: filters.erase(key)
		else: filters[key]=i if numeric else values[i-1]
		render())

func portrait(id: String) -> Texture2D:
	if C.all().has(id): return C.portrait(id)
	var h:Dictionary=profile.crew.hero(id)
	return Art.starter_texture(h.job,h.gender)

func adjust(width: float) -> void:
	if is_instance_valid(board): board.adjust(width)
	if is_instance_valid(cards): cards.columns=clampi(floori((width-36)/149.0),1,5)

func refresh_cards() -> void:
	if not is_instance_valid(cards): return
	clear_children(cards)
	adjust(shell.size.x)
	var matches:Array=profile.crew.sorted_ids(filters,sort_by,ascending)
	if matches.is_empty():
		W.label(cards,"Không tìm thấy nhân vật phù hợp.",16,W.SOFT)
		return
	for id in matches: draw_card(id)
	if profile.data.recruits.is_empty(): W.label(cards,"Chưa có đồng đội. Vào Công Hội để chiêu mộ.",15,W.SOFT)

func draw_card(id: String) -> void:
	var h:Dictionary=profile.crew.hero(id)
	var panel:=PanelContainer.new()
	var accent:=C.tint(h.quality) if h.has("quality") else W.GOLD
	panel.add_theme_stylebox_override("panel",W.Rim.make(W.PANEL.lerp(accent,.10),accent,5,true))
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_child(panel)
	var scenery:=TextureRect.new()
	scenery.texture=preload("res://art/arenas/meridian-guild.webp")
	scenery.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenery.modulate=Color(.42,.39,.40)
	scenery.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(scenery)
	var row:=W.column(panel,1)
	var badges:=PackedStringArray()
	if h.get("is_new",false): badges.append("NEW")
	if id in profile.formations.active(): badges.append("◆ Trong đội")
	if profile.crew.evolvable(id): badges.append("↑ Sao")
	if profile.crew.training(id,1).ok: badges.append("↑ Cấp")
	W.label(row,str(h.get("quality","Thuyền trưởng")),14,accent,true)
	var picture:=TextureRect.new()
	picture.texture=load(C.all()[id].full_art_asset) if C.all().has(id) else portrait(id)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y=116
	row.add_child(picture)
	W.Rim.heading(W.label(row,h.name,19,W.INK,true))
	W.label(row,"%s · Cấp %d" % [h.job,h.level],14,W.SOFT,true)
	if h.has("evolution"): W.label(row,"%s %s" % [C.badge(h.evolution),C.evolution(h.evolution)],14,C.badge_color(h.evolution),true)
	W.label(row,"%d LC · ×%.2f" % [C.power(h),C.power_factor(h)],16,accent,true)
	if not badges.is_empty(): W.label(row," · ".join(badges),13,W.MINT,true)
	var hit:=Button.new()
	hit.flat=true
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	hit.tooltip_text="Mở hồ sơ "+h.name
	hit.accessibility_name=hit.tooltip_text
	hit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover",W.frame(Color(1,1,1,.06),accent,0))
	hit.add_theme_stylebox_override("pressed",W.frame(Color(1,1,1,.12),W.GOLD,0))
	panel.add_child(hit)
	hit.pressed.connect(open_detail.bind(id))

func open_detail(id: String) -> void:
	if profile.crew.hero(id).is_empty(): return
	selected=id
	var marked:Dictionary=profile.crew.mark_seen(id)
	note("" if marked.ok else marked.message)
	view="detail"
	tab="overview"
	training_count=1
	render()
	shell.scroll.scroll_vertical=0

func cycle(step: int) -> void:
	var ids:Array=profile.crew.sorted_ids(filters,sort_by,ascending)
	if selected not in ids or ids.size()<2: ids=profile.crew.sorted_ids({},sort_by,ascending)
	if ids.is_empty(): return
	var target:String=ids[posmod(ids.find(selected)+step,ids.size())]
	var previous_tab:=tab
	open_detail(target)
	switch_detail("overview" if previous_tab=="evolution" and not profile.crew.hero(target).has("evolution") else previous_tab)

func switch_detail(which: String) -> void:
	tab=which
	note("")
	draw_detail()
	details.modulate.a=.6
	create_tween().tween_property(details,"modulate:a",1,.14)

func choose_training(count: int) -> void:
	training_count=count
	draw_detail()

func allow_press() -> bool:
	var now:=Time.get_ticks_msec()
	if now<edit_guard: return false
	edit_guard=now+250
	return true

func train(level: int) -> void:
	if not allow_press(): return
	var old_power:=C.power(profile.crew.hero(selected))
	var result:Dictionary=profile.crew.train(selected,training_count,level)
	finish(result,old_power,"Đã nâng cấp.")

func evolve(level: int) -> void:
	if not allow_press(): return
	var h:Dictionary=profile.crew.hero(selected)
	if h.get("evolution",0)!=level: return
	var old_power:=C.power(h)
	var result:Dictionary=profile.guild.upgrade(selected)
	finish(result,old_power,"Đã tiến hóa lên %s." % C.evolution(mini(level+1,15)),level in [5,10])

func finish(result: Dictionary,old_power: int,message: String,phase := false) -> void:
	if not result.ok: note(result.message); return
	flash="phase" if phase else "upgrade"
	shell.sound.pitch_scale=1.25 if phase else 1.0
	shell.sound.play()
	note("%s   Lực chiến %+d" % [message,C.power(profile.crew.hero(selected))-old_power])
	schedule_sync()

func equip(item_id: String,source: String) -> void:
	var before:=C.power(profile.crew.hero(selected))
	var result:Dictionary=profile.crew.equip(selected,item_id,source)
	if result.has("from"):
		confirm(result.message,equip.bind(item_id,result.from))
	else: finish(result,before,"Đã cập nhật phụ kiện.")

func schedule_sync() -> void:
	if not syncing:
		syncing=true
		sync.call_deferred()

func sync() -> void:
	syncing=false
	if not is_inside_tree() or is_queued_for_deletion(): return
	update_summary()
	if view=="list": refresh_cards()
	elif view=="detail": draw_detail()
	elif is_instance_valid(board): board.refresh()

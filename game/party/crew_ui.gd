extends VBoxContainer

const W = preload("res://game/guild/widgets.gd")
const C = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
const Art = preload("res://game/hero_art.gd")
const SanctumArt = preload("res://game/party/sanctum_art.gd")
const Card = preload("res://game/party/hero_card.gd")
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
var card_page := 0
var pagination: HBoxContainer
var list_scroll: ScrollContainer
var card_width:=124
var card_height:=172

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
	shell.refresh_crew_wallet()
	var nav:=HFlowContainer.new()
	add_child(nav)
	W.action(nav,"Đồng đội",navigate.bind("list"),view=="list")
	W.action(nav,"Đội hình",navigate.bind("formation"),view=="formation")
	W.action(nav,"Công Hội",go_guild)
	summary=W.label(self,"",16,W.MINT)
	update_summary()
	content=W.column(self,10)
	if view in ["list","formation"]:
		nav.hide()
		summary.hide()
	if view=="formation":
		shell.heading.text="Đội hình"
		board=Board.new()
		content.add_child(board)
		board.setup(self)
	elif view=="detail":
		shell.heading.text="Hồ sơ"
		nav.hide()
		summary.hide()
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
	if is_instance_valid(details) and details.id==selected:
		details.update_view(tab)
		return
	if is_instance_valid(details):
		content.remove_child(details)
		details.queue_free()
	details=Detail.new()
	content.add_child(details)
	details.setup(self,selected,tab)

func draw_list() -> void:
	var field:=HBoxContainer.new()
	field.size_flags_horizontal=SIZE_EXPAND_FILL
	content.add_child(field)
	var left:=W.column(field,4)
	var toolbar:=HBoxContainer.new()
	left.add_child(toolbar)
	var search:=LineEdit.new()
	search.placeholder_text="Tìm đồng đội…"
	search.text=filters.get("search","")
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.custom_minimum_size=Vector2(50,36)
	search.clear_button_enabled=true
	toolbar.add_child(search)
	search.text_changed.connect(func(value): filters.search=value; card_page=0; refresh_cards())
	options(toolbar,Sorts.values(),Sorts.keys().find(sort_by),func(i): sort_by=Sorts.keys()[i]; refresh_cards())
	var direction:=W.action(toolbar,"↑" if ascending else "↓",func(): ascending=not ascending; render())
	direction.tooltip_text="Đổi chiều sắp xếp"
	var side_scroll:=ScrollContainer.new()
	side_scroll.custom_minimum_size.x=100 if shell.size.x>=575 else 90
	side_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	field.add_child(side_scroll)
	var side:=W.column(side_scroll,3)
	for i in 5:
		var names:=["Tất cả","Hàng trước","Hàng giữa","Hàng sau","Chưa sở hữu"]
		var selected_filter:bool=(i==4 and filters.get("ownership",1)==2) or (i==0 and not filters.has("line") and filters.get("ownership",1)!=2) or (i in [1,2,3] and filters.get("line",-1)==i-1)
		var btn:=W.action(side,names[i],quick_filter.bind(i))
		SanctumArt.dress_button(btn,true)
		btn.toggle_mode=true
		btn.set_pressed_no_signal(selected_filter)
		btn.add_theme_font_size_override("font_size",13)
	SanctumArt.dress_button(W.action(side,"Lọc thêm",func(): filter_open=not filter_open; render()))
	SanctumArt.dress_button(W.action(side,"Đội hình",navigate.bind("formation")))
	SanctumArt.dress_button(W.action(side,"Chiêu mộ",go_guild))
	list_scroll=ScrollContainer.new()
	list_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(list_scroll)
	var stack:=W.column(list_scroll,4)
	if filter_open:
		var controls:=HFlowContainer.new()
		stack.add_child(controls)
		filter_choice(controls,"rank","Phẩm chất",C.rules.ranks.keys())
		filter_choice(controls,"job","Lớp gốc",Jobs.JOBS.keys())
		var professions := Jobs.JOBS.keys()
		var roles := []
		for base in Jobs.JOBS.values():
			for path in base.paths: professions.append_array(path)
			if base.role not in roles: roles.append(base.role)
		for member in C.all().values():
			if member.combat_role not in roles: roles.append(member.combat_role)
		filter_choice(controls,"profession","Nghề hiện tại",professions)
		filter_choice(controls,"role","Vai trò",roles)
		filter_choice(controls,"ownership","Sở hữu",["Đã sở hữu","Chưa sở hữu","Toàn bộ"],true)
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
	stack.add_child(cards)
	pagination=HBoxContainer.new()
	pagination.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.add_child(pagination)
	refresh_cards()

func quick_filter(index: int) -> void:
	filters.erase("line")
	filters.erase("ownership")
	if index==0: filters.clear()
	elif index==4: filters.ownership=2
	else: filters.line=index-1
	card_page=0
	render()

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
		card_page=0
		render())

func portrait(id: String) -> Texture2D:
	if C.all().has(id): return C.portrait(id)
	var h:Dictionary=profile.crew.hero(id)
	return Art.starter_texture(h.job,h.gender)

func adjust(width: float) -> void:
	if is_instance_valid(board): board.adjust(width)
	if is_instance_valid(cards):
		var room:=maxf(96,width-(150 if width>=575 else 131))
		cards.columns=clampi(floori(room/117),1,5)
		card_width=clampi(floori((room-9*(cards.columns-1))/cards.columns),90,172)
		card_height=roundi(card_width*1.38)
		list_scroll.custom_minimum_size.y=maxf(190,shell.scroll.size.y-56)
		for card in cards.get_children():
			if card is Card: card.custom_minimum_size=Vector2(card_width,card_height)

func refresh_cards() -> void:
	if not is_instance_valid(cards): return
	clear_children(cards)
	adjust(shell.size.x)
	var matches:Array=profile.crew.sorted_ids(filters,sort_by,ascending)
	clear_children(pagination)
	var pages:=maxi(1,ceili(matches.size()/12.0))
	card_page=clampi(card_page,0,pages-1)
	if pages>1:
		W.action(pagination,"‹",change_page.bind(-1)).disabled=card_page==0
		W.label(pagination,"%d / %d" % [card_page+1,pages],16)
		W.action(pagination,"›",change_page.bind(1)).disabled=card_page==pages-1
	if matches.is_empty():
		W.label(cards,"Không tìm thấy nhân vật phù hợp.",16,W.SOFT)
		return
	for id in matches.slice(card_page*12,(card_page+1)*12): draw_card(id)
	if profile.data.recruits.is_empty(): W.label(cards,"Chưa có đồng đội. Vào Công Hội để chiêu mộ.",15,W.SOFT)

func change_page(step: int) -> void:
	card_page+=step
	refresh_cards()
	shell.scroll.scroll_vertical=0

func draw_card(id: String) -> void:
	var card:=Card.new()
	cards.add_child(card)
	card.setup(self,id,card_width,card_height)

func open_detail(id: String) -> void:
	if profile.crew.hero(id).is_empty():
		if C.all().has(id):
			shell.crew_memory=state()
			shell.from_locked_list=true
			shell.codex.selected=id
			shell._show("showcase")
		return
	selected=id
	var marked:Dictionary=profile.crew.mark_seen(id)
	note("" if marked.ok else marked.message)
	view="detail"
	tab="overview"
	training_count=1
	render()
	shell.scroll.scroll_vertical=0

func cycle(step: int) -> void:
	var owned_filters:=filters.duplicate()
	owned_filters.ownership=1
	var ids:Array=profile.crew.sorted_ids(owned_filters,sort_by,ascending)
	if selected not in ids or ids.size()<2: ids=profile.crew.sorted_ids({},sort_by,ascending)
	if ids.is_empty(): return
	var target:String=ids[posmod(ids.find(selected)+step,ids.size())]
	selected=target
	profile.crew.mark_seen(target)
	training_count=1
	draw_detail()

func switch_detail(which: String) -> void:
	tab=which
	note("")
	draw_detail()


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
	var old_power:=C.power(profile.crew.combat_record(selected))
	var result:Dictionary=profile.crew.train(selected,training_count,level)
	finish(result,old_power,"Đã nâng cấp.")

func evolve(level: int) -> void:
	if not allow_press(): return
	var h:Dictionary=profile.crew.hero(selected)
	if h.get("evolution",0)!=level: return
	var old_power:=C.power(profile.crew.combat_record(selected))
	var result:Dictionary=profile.guild.upgrade(selected)
	finish(result,old_power,"Đã tiến hóa lên %s." % C.evolution(mini(level+1,15)),level in [5,10])

func finish(result: Dictionary,old_power: int,message: String,phase := false) -> void:
	if not result.ok: note(result.message); return
	flash="phase" if phase else "upgrade"
	shell.sound.pitch_scale=1.25 if phase else 1.0
	shell.sound.play()
	note("%s   Lực chiến %+d" % [message,C.power(profile.crew.combat_record(selected))-old_power])
	schedule_sync()

func equip(item_id: String,source: String) -> void:
	var before:=C.power(profile.crew.combat_record(selected))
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
	shell.refresh_crew_wallet()
	if view=="list": refresh_cards()
	elif view=="detail": draw_detail()
	elif is_instance_valid(board): board.refresh()

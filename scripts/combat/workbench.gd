extends Control

const Catalog = preload("res://scripts/combat/catalog.gd")
const Session = preload("res://scripts/combat/session.gd")
const Actor = preload("res://scripts/animation/actor.gd")
const Director = preload("res://scripts/vfx/director.gd")
const CrewCard = preload("res://scripts/combat/crew_card.gd")
const ARENA := "res://scenes/combat/CombatArena.tscn"
const PREVIEW := "res://scenes/vfx/VFXPreview.tscn"
const AQUA := Color("#94e7d4")
const GOLD := Color("#ffda93")
@export var preview := false
var book := Catalog.new()
var session := Session.new()
var effects: Director
var world: Node2D
var depth: Node2D
var stage: Control
var flash: ColorRect
var actors: Array = []
var cards: Array = []
var ids: Array
var hero_pick := 0
var skill_pick := 0
var direction := 0
var distance := 190.0
var showing_hits := false
var numbers := true
var shake_on := true
var animations_on := true
var selected := 0
var tremor := 0.0
var zoom := 1.0
var banner_life := 0.0
var lang := "vi"
var log_lines := PackedStringArray()
var roster: OptionButton
var skill_menu: OptionButton
var log_view: RichTextLabel
var monitor: Label
var banner: Label
var note: Label
var ultimate: Button
var auto: CheckButton
var speed_menu: OptionButton
var ui_clock := 0.0
var winner := ""

func _ready() -> void:
	if not book.errors.is_empty():
		for error in book.errors: push_error(error)
		var error_label := Label.new()
		error_label.text = "Lỗi dữ liệu chiến đấu\n"+"\n".join(book.errors)
		add_child(error_label)
		return
	ids = book.heroes.keys()
	session.name = "Session"
	add_child(session)
	if not "--arena-server" in OS.get_cmdline_user_args() or preview:
		build_ui()
		session.lineup_changed.connect(rebuild)
		session.combat_event.connect(on_event)
		session.connection_note.connect(func(message): note.text = message)
	session.setup(book,preview,ids[hero_pick])

func box_color(color: Color, border: Color, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	for side in [SIDE_LEFT,SIDE_RIGHT]: box.set_content_margin(side,padding)
	for side in [SIDE_TOP,SIDE_BOTTOM]: box.set_content_margin(side,5)
	return box

func caption(parent: Control, text_value: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text=text_value
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text=label
	b.custom_minimum_size.y=44
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func check(parent: Control, label: String, initial: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text=label
	b.button_pressed=initial
	b.custom_minimum_size.y=44
	b.toggled.connect(action)
	parent.add_child(b)
	return b

func menu(parent: Control, labels: Array, selection: int, action: Callable) -> OptionButton:
	var b := OptionButton.new()
	for label in labels: b.add_item(str(label))
	b.custom_minimum_size.y=44
	b.select(selection)
	b.item_selected.connect(action)
	parent.add_child(b)
	return b

func row(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",7)
	flow.add_theme_constant_override("v_separation",3)
	parent.add_child(flow)
	return flow

func build_ui() -> void:
	var fit:=func(): preload("res://game/mobile_frame.gd").fit(get_window())
	get_window().size_changed.connect(fit)
	fit.call()
	get_window().title="Tinh Hải Ký · Phòng thử chiêu" if preview else "Tinh Hải Ký · Bến Hải Đăng"
	effects=Director.new()
	world=Node2D.new()
	depth=Node2D.new()
	stage=Control.new()
	flash=ColorRect.new()
	log_view=RichTextLabel.new()
	monitor=Label.new()
	banner=Label.new()
	note=Label.new()
	var skin := Theme.new()
	skin.default_font_size = 15
	for cls in ["Button","OptionButton"]:
		skin.set_stylebox("normal",cls,box_color(Color("#173343"),Color("#36535e"),12))
		skin.set_stylebox("hover",cls,box_color(Color("#254957"),AQUA,12))
		skin.set_stylebox("pressed",cls,box_color(Color("#315a62"),AQUA,12))
	theme=skin
	var bg := ColorRect.new()
	bg.color=Color("#0c1c26")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,18)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,10)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	scroll.add_child(column)
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.size_flags_vertical=Control.SIZE_EXPAND_FILL
	margin.resized.connect(func(): preload("res://game/mobile_frame.gd").pad(margin,8))
	preload("res://game/mobile_frame.gd").pad(margin,8)
	var head := HBoxContainer.new()
	column.add_child(head)
	var headings := VBoxContainer.new()
	headings.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(headings)
	caption(headings,"TINH HẢI KÝ     ◇     VỊNH TRIỀU ĐEN",12,Color("#d4b87e"))
	caption(headings,"Phòng thử chiêu" if preview else "Bến Hải Đăng",27,Color("#fff0cf"))
	if Array(OS.get_cmdline_user_args()).filter(func(arg): return arg.begins_with("--arena-connect=")).is_empty():
		button(head,"Đấu trường 6v6" if preview else "Thử từng chiêu",func(): get_tree().change_scene_to_file(ARENA if preview else PREVIEW))
	button(head,"Về sảnh",func(): get_tree().change_scene_to_file("res://game/main.tscn"))
	var top := row(column)
	if preview:
		roster=OptionButton.new()
		top.add_child(roster)
		for key in ids: roster.add_item(book.heroes[key].name+" · "+book.heroes[key].job)
		roster.item_selected.connect(select_hero)
		skill_menu=OptionButton.new()
		top.add_child(skill_menu)
		populate_skills()
		skill_menu.item_selected.connect(func(i): skill_pick=i)
		button(top,"▶  Phát chiêu",play_preview)
		menu(top,["Tên chiêu · VI","Skill names · EN"],0,func(i): lang="vi" if i==0 else "en"; populate_skills())
	else:
		ultimate=Button.new()
		ultimate.text="Tung Nộ"
		ultimate.custom_minimum_size.y=44
		ultimate.pressed.connect(func(): session.command("ult",selected))
		top.add_child(ultimate)
		auto=check(top,"Tự tung Nộ",true,func(v): session.command("auto",int(v)))
		button(top,"Đấu lại",func(): session.command("restart",0))
	speed_menu = menu(top,["Tốc độ ×1","Tốc độ ×2","Tốc độ ×3"],0,func(i): session.command("speed",i+1))
	menu(top,["Hiệu ứng · Thấp","Hiệu ứng · Vừa","Hiệu ứng · Cao"],1,func(i): effects.set_quality(i))
	stage.clip_contents=true
	stage.custom_minimum_size.y=190
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(stage)
	var scenery := TextureRect.new()
	scenery.texture=load("res://art/arenas/blacktide-observatory.webp")
	scenery.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenery.modulate=Color(.94,.96,1)
	scenery.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.add_child(scenery)
	scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color=Color(.035,.09,.14,.055)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(world)
	world.z_index=1
	depth.y_sort_enabled=true
	depth.z_index=1
	world.add_child(depth)
	world.add_child(effects)
	effects.setup(book)
	flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	flash.color=Color(1,.9,.7,0)
	stage.add_child(flash)
	flash.z_index=12
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(banner)
	banner.z_index=13
	banner.position=Vector2(18,12)
	banner.add_theme_font_size_override("font_size",23)
	banner.add_theme_constant_override("outline_size",6)
	banner.add_theme_color_override("font_color",GOLD)
	stage.gui_input.connect(field_input)
	if preview:
		var tuning := row(column)
		menu(tuning,["Hướng Đ","Đông Nam","Nam","Tây Nam","Tây","Tây Bắc","Bắc","Đông Bắc"],0,func(i): direction=i; place_target())
		menu(tuning,["Cự ly gần","Cự ly vừa","Cự ly xa"],1,func(i): distance=[105,190,270][i]; place_target())
		menu(tuning,["Cỡ FX 75%","Cỡ FX 100%","Cỡ FX 150%"],1,func(i): effects.intensity=[.75,1.,1.5][i])
		menu(tuning,["Thời lượng ½","Thời lượng 1×","Thời lượng 2×"],1,func(i): session.duration=[.5,1.,2.][i])
		check(tuning,"Chuyển động",true,func(v): animations_on=v)
		check(tuning,"VFX",true,func(v): effects.enabled=v; effects.clear())
		check(tuning,"Âm",true,func(v): effects.sound=v)
		check(tuning,"Vùng trúng",false,func(v): showing_hits=v)
		check(tuning,"Số",true,func(v): numbers=v)
		check(tuning,"Rung",true,func(v): shake_on=v)
	else:
		var strip := HFlowContainer.new()
		strip.add_theme_constant_override("separation",5)
		column.add_child(strip)
		for i in ids.size():
			var card := CrewCard.new()
			strip.add_child(card)
			card.setup(book,ids[i])
			card.pressed.connect(select_hero.bind(i))
			cards.append(card)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.text="Chọn chiêu rồi bấm Phát. Chạm sàn đấu để dời mục tiêu." if preview else "Chọn thẻ tướng để điều khiển Nộ. Chạm đối thủ để tập trung tấn công."
	foot.add_child(note)
	monitor.add_theme_color_override("font_color",AQUA)
	foot.add_child(monitor)
	log_view.custom_minimum_size.y=39
	log_view.bbcode_enabled=true
	log_view.scroll_following=true
	column.add_child(log_view)

func populate_skills() -> void:
	skill_menu.clear()
	var h: Dictionary = book.heroes[ids[hero_pick]]
	for key in h.skills:
		var s: Dictionary = book.skills[key]
		skill_menu.add_item(s.name[lang]+(" · Nộ" if s.slot=="ultimate" else (" · Nội tại" if s.type=="passive" else "")))
	skill_menu.select(skill_pick)

func select_hero(i: int) -> void:
	hero_pick=i
	selected=i
	if preview:
		selected=0
		populate_skills()
		session.reset(true,ids[i])

func rebuild() -> void:
	for a in actors:
		depth.remove_child(a)
		a.queue_free()
	actors.clear()
	effects.clear()
	log_lines.clear()
	log_view.text=""
	winner=""
	banner.text=""
	banner_life=0
	for u in session.sim.units:
		var a := Actor.new()
		depth.add_child(a)
		a.setup(book,u)
		actors.append(a)
	if preview: place_target()

func place_target() -> void:
	if not preview or session.sim.units.size()!=2: return
	var center := Vector2(500,270)
	var dir := Vector2.from_angle(direction*PI/4)
	dir.y*=.56
	session.sim.units[0].pos=center-dir*distance*.60
	session.sim.units[1].pos=center+dir*distance*.60
	for u in session.sim.units: u.home=u.pos
	session.sim.units[0].facing=1 if dir.x>=0 else -1

func play_preview() -> void:
	if session.sim.units.size()!=2: return
	var last_pos: Vector2=session.sim.units[1].pos
	session.reset(true,ids[hero_pick])
	session.sim.units[1].pos=last_pos
	session.sim.units[0].hp=session.sim.units[0].max_hp*.55
	session.sim.cast(0,skill_pick,true)

func field_input(e: InputEvent) -> void:
	if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT: return
	var pos: Vector2 = world.get_transform().affine_inverse()*e.position
	if preview and session.sim.units.size()==2:
		session.sim.units[1].pos=pos.clamp(Vector2(55,107),Vector2(955,415))
		return
	var closest := -1
	var dist := 50.0
	for u in session.sim.units:
		var d: float = (u.pos-Vector2(0,37)).distance_to(pos)
		if d<dist and u.hp>0: closest=u.id; dist=d
	if closest<0: return
	var unit: Dictionary=session.sim.units[closest]
	if unit.side==0:
		selected=closest
	else:
		session.command("focus",closest)
		note.text="Tập trung tấn công · "+book.heroes[unit.hero].name

func log_line(line: String) -> void:
	log_lines.append(line)
	if log_lines.size()>35: log_lines.remove_at(0)
	log_view.text="\n".join(log_lines)

func on_event(e: Dictionary) -> void:
	if e.source>=actors.size() or e.target>=actors.size(): return
	var a = actors[e.source]
	var b = actors[e.target]
	var s: Dictionary = book.skills.get(e.skill,{})
	match e.kind:
		"cast":
			if animations_on: a.start_cast(e.skill)
			effects.cast(s,e.from,e.to,a.data.side==1)
			if s.target in ["allies","enemies","splash","chain"] and s.slot!="basic":
				for recipient in session.sim.targets(a.data,e.target,s.target):
					if recipient.id!=e.target: effects.warn_secondary(s,recipient.pos,a.data.side==1)
			if s.slot!="basic":
				var side_color: String="f2a593" if a.data.side==1 else "8fe4ce"
				var side_text: String="Địch" if a.data.side==1 else "Ta"
				log_line("[color=#8eb6be]%05.1f[/color]   [color=#%s]%s · %s[/color]   %s" % [e.time,side_color,side_text,a.hero.name,s.name[lang]])
			if s.slot=="ultimate" and banner_life<=0:
				banner.text=("ĐỊCH" if a.data.side==1 else "NỘ")+"   ◇   "+a.hero.name+"  ·  "+s.name[lang]
				banner_life=float(s.duration)
				if effects.enabled and effects.quality>0:
					var fx: Dictionary=book.effect(s.vfx)
					zoom=float(fx.zoom)
					flash.color.a=float(fx.flash)*(.45 if effects.quality==1 else 1.0)
		"damage","heal":
			b.react(e.kind,("+" if e.kind=="heal" else "−")+str(e.value),numbers)
			if not s.is_empty():
				effects.impact(s,a.position,b.position,e.source,e.time)
				if shake_on and effects.enabled and effects.quality>0:
					if s.slot!="basic": tremor=maxf(tremor,float(book.effect(s.vfx).shake)*(.25 if DisplayServer.is_touchscreen_available() else .56))
		"death":
			b.react("death","",false)
			log_line("[color=#ffada2]"+b.hero.name+" · gục ngã[/color]")
		"status": b.react("debuff" if book.statuses[e.status].group=="debuffs" else "status","",false)
		"victory":
			winner="Đội Hải Lam thắng" if a.data.side==0 else "Đội đối thủ thắng"
			banner.text=winner
			for actor in actors: actor.celebration=actor.data.side==a.data.side and actor.data.hp>0
			log_line(winner)

func _process(delta: float) -> void:
	if session.sim==null or session.role=="server" or actors.is_empty(): return
	var dt := delta*session.speed/session.duration
	var units: Array=session.sim.units
	for i in mini(units.size(),actors.size()):
		var a=actors[i]
		a.data=units[i]
		a.selection=i==selected or i==session.sim.focus
		a.show_names=preview or i==selected or i==session.sim.focus
		a.hitboxes=showing_hits
		a.advance(dt)
	effects.advance(dt)
	banner_life=maxf(0,banner_life-dt)
	if banner_life<=0 and winner=="": banner.text=""
	tremor=move_toward(tremor,0,delta*13)
	zoom=move_toward(zoom,1,delta*.09)
	flash.color.a=move_toward(flash.color.a,0,delta*.35)
	var factor := minf(stage.size.x/1000,stage.size.y/440)*zoom
	world.scale=Vector2.ONE*factor
	world.position=(stage.size-Vector2(1000,440)*factor)*.5+Vector2(sin(session.sim.clock*77),cos(session.sim.clock*69))*tremor
	ui_clock+=delta
	if ui_clock<.12: return
	ui_clock=0
	monitor.text="%d FPS   ·   FX %d/%d   ·   %.1f s" % [Engine.get_frames_per_second(),effects.active_count(),effects.LIMITS[effects.quality],session.sim.clock]
	speed_menu.select(int(session.speed)-1)
	if not preview and selected<units.size():
		for i in mini(cards.size(),units.size()): cards[i].update_unit(units[i],i==selected,session.sim.clock)
		var u: Dictionary=units[selected]
		var can_control: bool=session.role!="client" or session.accepted
		auto.set_pressed_no_signal(session.sim.auto)
		ultimate.disabled=not can_control or u.hp<=0 or u.rage<100 or session.sim.ended or u.busy>session.sim.clock or session.sim.disabled(u) or u.statuses.has("silence")
		ultimate.text="Tung Nộ · %d%%" % int(u.rage)

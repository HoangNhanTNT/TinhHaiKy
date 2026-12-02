extends BoxContainer

const Profession = preload("res://game/party/profession_art.gd")

const W = preload("res://game/guild/widgets.gd")
const C = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
const Art = preload("res://game/hero_art.gd")
var desk
var profile
var id: String
var h: Dictionary

const SanctumArt = preload("res://game/party/sanctum_art.gd")
const TABS := {"skills":"Kỹ năng","gear":"Trang bị","gems":"Khảm ngọc","relic":"Bảo vật","level":"Đột phá","jobs":"Chuyển nghề","evolution":"Thức tỉnh","overview":"Thuộc tính"}
var stage := Control.new()
var figure: TextureRect
var identity := VBoxContainer.new()
var class_seal: TextureRect
var stats_line: Label
var book_button: Button
var xp_line: Label
var xp_bar := ProgressBar.new()
var sockets := VBoxContainer.new()
var right_slots := VBoxContainer.new()
var sheet_frame:=PanelContainer.new()
var sheet := ScrollContainer.new()
var body := VBoxContainer.new()
var rail_scroll := ScrollContainer.new()
var rail := BoxContainer.new()
var chosen_gem := "ruby"
var gem_level := 1
var last_power := -1
var inspected_item := ""
var material_slot := 0
var idle: Tween

func setup(screen, selected: String, which: String) -> void:
	desk=screen
	profile=desk.profile
	id=selected
	h=profile.crew.combat_record(id)
	if h.is_empty(): return
	add_theme_constant_override("separation",4)
	for col in [stage,sheet_frame,rail_scroll]:
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(col)
	stage.size_flags_stretch_ratio=0.54
	sheet_frame.size_flags_stretch_ratio=0.33
	rail_scroll.size_flags_stretch_ratio=0.13
	stage.clip_contents=true
	var bg := SanctumArt.picture(stage,SanctumArt.DAIS,true)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	figure=SanctumArt.picture(stage,Profession.full(h))
	figure.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	figure.offset_top=36
	figure.offset_bottom=-90
	idle=create_tween().set_loops()
	idle.tween_property(figure,"offset_top",30.0,1.6).set_trans(Tween.TRANS_SINE)
	idle.tween_property(figure,"offset_top",36.0,1.6).set_trans(Tween.TRANS_SINE)
	SanctumArt.overlay(stage)
	var nameplate := VBoxContainer.new()
	stage.add_child(nameplate)
	nameplate.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	nameplate.offset_left=9
	nameplate.offset_right=-9
	var line := HBoxContainer.new()
	nameplate.add_child(line)
	for dir in [-1,1]:
		if dir==1:
			class_seal=SanctumArt.picture(line,Profession.crest(h))
			class_seal.custom_minimum_size=Vector2(30,30)
			var title := W.label(line,h.name,22,W.GOLD,true)
			title.size_flags_horizontal=SIZE_EXPAND_FILL
		var arrow:=W.action(line,"‹" if dir==-1 else "›",desk.cycle.bind(dir))
		arrow.accessibility_name="Nhân vật trước" if dir==-1 else "Nhân vật sau"
		arrow.custom_minimum_size=Vector2(42,42)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel",W.frame(Color("#221927ed"),Color("#b08a60"),5))
	stage.add_child(band)
	band.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	band.grow_vertical=GROW_DIRECTION_BEGIN
	band.offset_left=4
	band.offset_right=-4
	band.offset_bottom=-4
	band.add_child(identity)
	identity.add_theme_constant_override("separation",1)
	stats_line=W.label(identity,"",14,W.GOLD,true)
	xp_line=W.label(identity,"",12,W.INK,true)
	xp_bar.custom_minimum_size.y=6
	xp_bar.show_percentage=false
	xp_bar.add_theme_stylebox_override("fill",W.frame(Color("#f1bb57"),W.GOLD,0))
	identity.add_child(xp_bar)
	var actions:=HFlowContainer.new()
	actions.alignment=FlowContainer.ALIGNMENT_CENTER
	identity.add_child(actions)
	var single:=W.action(actions,"Tăng cấp",train_shortcut.bind(1))
	book_button=single
	var fast:=W.action(actions,"Tăng nhanh",train_shortcut.bind(-1))
	for btn in [single,fast]: btn.custom_minimum_size.y=36
	if id=="player":
		single.text="Sách EXP"
		single.disabled=profile.data.get("exp_books",0)<1
		fast.visible=false
	var grade:=W.action(actions,"Đột phá",desk.switch_detail.bind("level"))
	grade.custom_minimum_size.y=36
	stage.add_child(sockets)
	sockets.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	sockets.offset_left=10
	sockets.grow_vertical=GROW_DIRECTION_BOTH
	stage.add_child(right_slots)
	right_slots.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	right_slots.offset_right=-10
	right_slots.grow_horizontal=GROW_DIRECTION_BEGIN
	right_slots.grow_vertical=GROW_DIRECTION_BOTH
	sheet.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	sheet_frame.add_theme_stylebox_override("panel",SanctumArt.plate(0,10))
	sheet_frame.add_child(sheet)
	body.size_flags_horizontal=SIZE_EXPAND_FILL
	sheet.add_child(body)
	body.add_theme_constant_override("separation",7)
	rail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	rail_scroll.add_child(rail)
	rail.vertical=true
	rail.size_flags_horizontal=SIZE_EXPAND_FILL
	for key in TABS:
		var button:=W.action(rail,TABS[key],desk.switch_detail.bind(key))
		SanctumArt.dress_button(button,true)
		button.toggle_mode=true
		button.name=key
		button.clip_text=true
		button.custom_minimum_size.y=43
		button.tooltip_text=TABS[key]
		button.add_theme_font_size_override("font_size",14)
	resized.connect(fit)
	desk.shell.scroll.resized.connect(fit)
	update_view(which)
	fit()

func fit() -> void:
	var narrow: bool = desk.shell.size.x < 575
	vertical=narrow
	rail.vertical=not narrow
	rail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO if narrow else ScrollContainer.SCROLL_MODE_DISABLED
	rail_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if narrow else ScrollContainer.SCROLL_MODE_AUTO
	rail_scroll.custom_minimum_size=Vector2(0,56) if narrow else Vector2(98,0)
	move_child(rail_scroll,1 if narrow else 2)
	var height:=maxf(242,desk.shell.scroll.size.y-8)
	if not narrow:
		for button in rail.get_children(): button.custom_minimum_size.y=clampf((height-30)/8.0,32,48)
	stage.custom_minimum_size.y = 310 if narrow else height
	sheet_frame.custom_minimum_size.y = 300 if narrow else height
	figure.offset_bottom=-identity.size.y-7

func train_shortcut(count: int) -> void:
	if id=="player":
		if profile.use_activity_book("exp_books"): desk.schedule_sync()
		return
	var quote:Dictionary=profile.crew.training(id,count)
	if not quote.ok: desk.note(quote.message); return
	var expected_level:=int(h.level)
	desk.confirm("Tăng %d cấp với %d vàng?" % [quote.steps,quote.gold],func():
		var latest:Dictionary=profile.crew.training(id,count)
		if latest.gold!=quote.gold or latest.steps!=quote.steps:
			desk.note("Chi phí đã thay đổi. Kiểm tra lại trước khi rèn.")
			return
		desk.training_count=count
		desk.train(expected_level))

func update_view(which: String) -> void:
	h=profile.crew.combat_record(id)
	if h.is_empty(): return
	figure.texture=Profession.full(h)
	class_seal.texture=Profession.crest(h)
	class_seal.tooltip_text=Jobs.title(h)
	desk.clear_children(body)
	desk.clear_children(sockets)
	desk.clear_children(right_slots)
	for button in rail.get_children(): button.set_pressed_no_signal(str(button.name)==which)
	sheet.scroll_vertical=0
	var current:=C.power(h)
	var rank:String=h.get("quality",h.get("adventure_rank","F"))
	var phase:=C.evolution(h.evolution) if h.has("evolution") else "Chủ tướng"
	stats_line.text="%s · %s · %s · %d LC" % [rank,Jobs.title(h),phase,current]
	var xp:int=profile.data.xp if id=="player" else h.get("experience",0)
	var goal:int=profile.crew.exp_goal(h.level)
	xp_line.text="Cấp %d    EXP %d / %d" % [h.level,xp,goal]
	xp_bar.max_value=goal
	xp_bar.value=xp
	var entry:=W.label(body,TABS.get(which,"Thuộc tính"),21,W.GOLD)
	entry.add_theme_constant_override("outline_size",2)
	match which:
		"level": levels()
		"evolution": awakening()
		"skills": skills()
		"gear": equipment()
		"gems": gems()
		"relic": relic()
		"jobs": jobs()
		_: overview()
	body.modulate.a=.65
	create_tween().tween_property(body,"modulate:a",1,.14)
	if desk.flash!="" or (last_power>=0 and last_power!=current):
		var burst:=SanctumArt.picture(stage,SanctumArt.crest(15))
		burst.set_anchors_and_offsets_preset(PRESET_CENTER)
		burst.offset_left=-28
		burst.offset_right=28
		burst.offset_top=-28
		burst.offset_bottom=28
		var fx:=create_tween()
		fx.tween_property(burst,"modulate:a",0,.7)
		fx.tween_callback(burst.queue_free)
		desk.flash=""
	if id=="player": book_button.disabled=profile.data.get("exp_books",0)<1
	for button in body.find_children("*","Button",true,false):
		if button.has_meta("recipe_slot"): continue
		if button.get_parent() is not GridContainer: button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		SanctumArt.dress_button(button)
	for label in body.find_children("*","Label",true,false):
		if label.has_meta("table_cell"): continue
		label.add_theme_color_override("font_color",Color("#673221") if label.get_theme_font_size("font_size")>=17 else Color("#352635"))
		label.add_theme_constant_override("outline_size",0)
	for action in identity.find_children("*","Button",true,false):
		SanctumArt.dress_button(action)
	last_power=current
	fit.call_deferred()

# Shared parchment ledger. Values stay aligned as the sheet gets narrower.
func ledger_row(parent: Control, cells: Array, header := false, index := 0) -> void:
	var panel := PanelContainer.new()
	var fill := Color("#342b40") if header else (Color("#f4e8cb") if index%2==0 else Color("#e5d5b1"))
	panel.add_theme_stylebox_override("panel",W.frame(fill,Color("#bba27d"),5))
	parent.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	for i in cells.size():
		var tint := Color("#ffe1a1") if header else (Color("#493649") if i==0 else Color("#38281c"))
		var label := W.label(row,str(cells[i]),14,tint)
		label.set_meta("table_cell",true)
		label.size_flags_horizontal=SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio=1.4 if i==0 else 1.0
		if i>0: label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func overview() -> void:
	var values:=C.stats(h)
	var role:String=C.all().get(id,{}).get("combat_role",Jobs.JOBS[h.job].role)
	W.label(body,role+" · "+Jobs.title(h),16,W.GOLD)
	var ledger:=W.column(body,1)
	ledger_row(ledger,["Lực chiến",str(C.power(h))],true)
	var rows := [
		["Sinh lực","%.0f HP" % values.hp],["Tấn công","%.1f" % values.atk],
		["Nhịp đánh","%.2f giây" % values.pace],["Tầm đánh","%d" % values.reach],
		["Di chuyển","%d / giây" % values.speed],
		["DPS cơ sở","%.1f" % (C.normal_damage(values.atk,h.tier)/values.pace)]]
	for i in rows.size(): ledger_row(ledger,rows[i],false,i)
	var parts:=C.sources(h)
	var names := {"color_grade":"Bậc màu","base":"Cơ bản","level":"Cấp độ","job":"Bậc nghề","evolution":"Tiến hóa","gear":"Phụ kiện"}
	var spec: Dictionary=C.all().get(id,{}).get("base_stats",Jobs.JOBS[h.job])
	W.label(body,"Nguồn chỉ số",17,W.GOLD)
	var sources:=W.column(body,1)
	ledger_row(sources,["Nguồn","HP","ATK"],true)
	var index:=0
	for source in parts:
		if parts[source]<=0: continue
		ledger_row(sources,[names[source],"+%.1f" % (spec.hp*parts[source]),"+%.1f" % (spec.atk*parts[source])],false,index)
		index+=1
	var bonus:=W.column(body,1)
	ledger_row(bonus,["Chiến lợi phẩm","Mỗi trận thắng"],true)
	ledger_row(bonus,["Kinh nghiệm","+%d" % profile.reliquary.socket(h,"ruby")])
	ledger_row(bonus,["Vàng","+%d" % profile.reliquary.socket(h,"amber")],false,1)
	ledger_row(bonus,["Nguyên liệu","+%d" % h.get("relic_level",0)])
	if h.get("acquired_at",0)>0:
		W.label(body,"Gia nhập · "+Time.get_datetime_string_from_unix_time(h.acquired_at,true)+" UTC",14,W.SOFT)

func progress_bar(current: int, goal: int, color: Color) -> void:
	var bar:=ProgressBar.new()
	bar.max_value=maxi(1,goal)
	bar.value=mini(current,goal) if goal else 1
	bar.show_percentage=false
	bar.custom_minimum_size.y=12
	bar.add_theme_stylebox_override("fill",W.frame(color,color,0))
	body.add_child(bar)

func comparison(after: Dictionary) -> void:
	var before:=C.stats(h)
	var next:=C.stats(after)
	var delta:=C.power(after)-C.power(h)
	var table:=W.column(body,1)
	ledger_row(table,["Chỉ số","Trước","Sau"],true)
	ledger_row(table,["Sinh lực","%.1f" % before.hp,"%.1f" % next.hp])
	ledger_row(table,["Tấn công","%.1f" % before.atk,"%.1f" % next.atk],false,1)
	ledger_row(table,["Lực chiến",str(C.power(h)),str(C.power(h)+delta)])

const ORES := ["e0e1eb","90cf92","76d9c8","8cb9eb","c5b0e7","efba76","d0dae7","f6cc9c","a7dcc5","f0c86c","f9947f","e7805a","e19a82","f48268","f4cf82","b7a9b3","afa4e1","e799ac","e58298","ec816e","ae9bcc","a99ebc"]

func recipe(chapter: Dictionary, grade: int) -> void:
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	body.add_child(grid)
	for slot in chapter.items.size():
		var item:String=chapter.items[slot]
		var owned:=int(profile.data.grade_bag.get(item,0))
		var btn:=Button.new()
		btn.set_meta("recipe_slot",true)
		btn.size_flags_horizontal=SIZE_EXPAND_FILL
		btn.custom_minimum_size.y=49
		btn.tooltip_text=item+" · "+material_source(slot,grade)
		btn.accessibility_name="%s · %d/1" % [item,owned]
		var edge:=W.GOLD if slot==material_slot else Color("#8a745f")
		btn.add_theme_stylebox_override("normal",W.frame(Color("#392b3c"),edge,1))
		btn.add_theme_stylebox_override("hover",W.frame(Color("#504057"),W.GOLD,1))
		grid.add_child(btn)
		var pic:=SanctumArt.picture(btn,Profession.material(slot))
		pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		pic.offset_top=2
		pic.offset_bottom=-2
		pic.modulate=Color(ORES[grade])
		pic.accessibility_name=item
		var count:=Label.new()
		btn.add_child(count)
		count.mouse_filter=MOUSE_FILTER_IGNORE
		count.text="%d/1" % owned
		count.set_meta("table_cell",true)
		count.add_theme_font_size_override("font_size",12)
		count.add_theme_color_override("font_color",Color("#c1ffbc") if owned>0 else Color("#ffdfba"))
		count.add_theme_constant_override("outline_size",4)
		count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		count.grow_horizontal=GROW_DIRECTION_BEGIN
		count.grow_vertical=GROW_DIRECTION_BEGIN
		count.offset_right=-3
		btn.pressed.connect(select_material.bind(slot))
	var selected:String=chapter.items[material_slot]
	W.label(body,selected+" · "+material_source(material_slot,grade),15)

func material_source(slot: int, grade: int) -> String:
	var source: String="Thường" if slot<3 else ("Tinh anh" if slot<5 else "Điện thờ")
	var number:=slot+1 if slot<3 else (slot-2 if slot<5 else 1)
	return "%s %d.%d" % [source,grade+1,number]

func select_material(slot: int) -> void:
	material_slot=slot
	update_view("level")

func levels() -> void:
	var grade:int=int(h.get("color_grade",0))
	var grades:Array=profile.COLOR_GRADES.data
	W.label(body,"Bậc màu · "+str(grades[grade].name.vi),20,W.MINT)
	if grade+1<grades.size():
		var upgraded:=h.duplicate(true)
		upgraded.color_grade=grade+1
		var chapter:Dictionary=profile.MAPS.chapters[grade]
		recipe(chapter,grade)
		W.action(body,"Lên bậc "+str(grades[grade+1].name.vi),func():
			var old:=C.power(h)
			desk.finish(profile.grade_up(id,grade),old,"Đã nâng bậc màu.")).disabled=not profile.has_recipe(grade)
		comparison(upgraded)
	var xp:int=profile.data.xp if id=="player" else h.experience
	var goal:int=profile.crew.exp_goal(h.level)
	W.label(body,"Kinh nghiệm   %d / %d" % [xp,goal],18,W.GOLD)
	progress_bar(xp,goal,W.MINT)
	if id=="player":
		W.label(body,"Nhận EXP từ chiến dịch và phần thưởng AFK.",16)
		return
	W.label(body,"Giới hạn hiện tại   %d   ·   Vàng trong kho   %d" % [profile.crew.level_limit(),profile.data.gold],16)
	if h.level>=profile.crew.level_limit():
		W.label(body,"Đã đạt giới hạn. EXP dư được giữ cho lần nhân vật chính lên cấp.",15,W.SOFT)
		return
	var choices:=HFlowContainer.new()
	body.add_child(choices)
	for n in [1,5,10,-1]:
		W.action(choices,"Tối đa" if n==-1 else "+%d cấp" % n,desk.choose_training.bind(n),desk.training_count==n)
	var quote:Dictionary=profile.crew.training(id,desk.training_count)
	if quote.steps>0:
		var after:=h.duplicate(true)
		after.level=quote.level
		W.label(body,"Cấp %d → %d   ·   %d vàng" % [h.level,quote.level,quote.gold],19,W.GOLD)
		comparison(after)
	if not quote.ok: W.label(body,quote.message,15,W.SOFT)
	var button:=W.action(body,"Nâng %d cấp" % quote.steps if quote.steps>0 else "Nâng cấp",desk.train.bind(h.level),true)
	button.disabled=not quote.ok

func evolution() -> void:
	var current:=int(h.evolution)
	var cost:=C.cost(current)
	var shards:=int(profile.data.guild.fragments.get(id,0))
	W.label(body,"%s %s" % [C.badge(current),C.evolution(current)],20,C.badge_color(current))
	if cost==0:
		W.label(body,"MAX   ·   %d mảnh dư" % shards,18,W.GOLD)
		return
	W.label(body,"Tiếp theo   %s %s" % [C.badge(current+1),C.evolution(current+1)],18,C.badge_color(current+1))
	W.label(body,"Mảnh %s   %d / %d" % [h.name,shards,cost],16)
	progress_bar(shards,cost,C.badge_color(current+1))
	var after:=h.duplicate(true)
	after.evolution=current+1
	comparison(after)
	var button:=W.action(body,"Tiến hóa · %d mảnh" % cost,desk.evolve.bind(current),shards>=cost)
	button.disabled=shards<cost
	if shards<cost: W.action(body,"Đến Công Hội tìm mảnh",desk.go_guild)

func skill_row(name_text: String, special: bool, description: String, id := "") -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",SanctumArt.plate(0,6))
	body.add_child(panel)
	var row:=HBoxContainer.new()
	panel.add_child(row)
	var icon:=TextureRect.new()
	icon.texture=C.skill_icon(id) if id!="" else Art.skill_icon(h.job,special)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(44,44)
	row.add_child(icon)
	var col:=W.column(row,2)
	W.label(col,name_text,18,W.GOLD)
	var words:=W.label(col,description,15)
	words.mouse_filter=MOUSE_FILTER_PASS
	words.tooltip_text=description

func skills() -> void:
	W.label(body,"Mỗi cấp tăng %.0f%% hiệu lực riêng của chiêu. Vàng %d · Nguyên liệu %d" % [100*float(C.progression.skill_training.step),profile.data.gold,profile.data.materials],14,W.SOFT)
	if C.all().has(h.get("guild_id","")):
		for id in C.all()[h.guild_id].skills:
			var sk:Dictionary=preload("res://data/skills/expedition.json").data[id]
			var details := PackedStringArray()
			for effect in sk.effects:
				if effect.module in ["strike","heal","siphon","ward","spend"]:
					var verb:String={"strike":"Đòn đánh","heal":"Hồi máu","siphon":"Hút máu","ward":"Lá chắn","spend":"Kích ấn"}[effect.module]
					details.append("%s · %.2f × ATK" % [verb,effect.power*C.skill_multiplier(h.get("skill_levels",{}),id)])
			skill_row(sk.name,sk.skill_slot==3,"%s · %.1fs · %d năng lượng\n%s" % [sk.skill_type,sk.cooldown,sk.mana_cost,sk.description+"\n"+" · ".join(details)],id)
			upgrade_controls("skill",id,sk.name)
		return
	var stats:=C.stats(h)
	var scale_factor:=float(preload("res://data/characters/expedition-balance.json").data.battle_force_scale)
	var ult_key:String=C.techniques(h)[1]
	var levels:Dictionary=h.get("skill_levels",{})
	var force:=C.skill_force(stats.atk,h.tier,h.job,h.branch)*scale_factor*C.skill_multiplier(levels,ult_key)
	skill_row("Đánh thường",false,"%.1f sát thương lên địch gần nhất mỗi %.2f giây trong tầm. Hồi 25 năng lượng mỗi đòn." % [C.normal_damage(stats.atk,h.tier)*scale_factor*C.skill_multiplier(levels,"basic"),stats.pace])
	upgrade_controls("skill","basic","Đánh thường")
	var effect: String
	if h.job=="Priest": effect="Hồi %.1f HP cho đồng minh còn tỷ lệ máu thấp nhất." % (force*1.35)
	elif h.job=="Rogue": effect="Áp sát địch còn ít máu nhất, gây %.1f sát thương." % force
	else: effect="Gây %.1f sát thương lên địch gần nhất." % force
	if h.job=="Mage" or (h.branch==1 and h.job in ["Archer","Fighter"]):
		effect+=" Đánh lan %.1f lên các địch còn lại." % (force*(.67 if h.job=="Mage" and h.branch==0 else .42))
	if h.job=="Priest" and h.branch==0: effect+=" Tạo khiên bằng 55% sức mạnh chiêu, tối đa 35% HP mục tiêu."
	if h.job=="Priest" and (h.branch==1 or h.tier>=3): effect+=" Hồi %.1f HP cho các đồng minh khác." % (force*.38)
	if h.branch==1 and h.job in ["Swordsman","Rogue"]: effect+=" Nhận khiên bằng 72% sức mạnh chiêu, tối đa 45% HP."
	if h.job!="Priest" and (h.tier>=3 or (h.job=="Mage" and h.branch==1)): effect+=" Hồi phục bản thân sau khi tung chiêu."
	skill_row(Jobs.skill(h),true,"Bậc nghề %d   ·   100 năng lượng\n%s" % [h.tier,effect])
	upgrade_controls("skill",ult_key,Jobs.skill(h))

func equipment() -> void:
	var worn:String=h.get("accessory_id","")
	var current:Dictionary=profile.crew.item(worn)
	if inspected_item=="" and worn!="": inspected_item=worn
	W.label(body,"Phụ kiện   ·   "+str(current.get("name","Ô trống")),19,W.GOLD)
	slot_icon(3,current.get("name","Phụ kiện trống"))
	if worn!="": W.action(body,"Tháo toàn bộ (1 món)",desk.confirm.bind("Tháo phụ kiện của %s?" % h.name,desk.equip.bind("", "")))
	if profile.data.gear.is_empty(): W.label(body,"Kho chưa có phụ kiện. Có thể nhận khi vượt ải hoặc nhận thưởng AFK.",16,W.SOFT)
	var available:=""
	for item in profile.data.gear:
		var wearer:String=profile.crew.wearer(item.id)
		if wearer=="" and available=="": available=item.id
		var status: String="Trong kho" if wearer=="" else "Đang dùng · "+str(profile.crew.hero(wearer).name)
		var b:=W.action(body,"%s +%d · %s" % [item.name,item.get("temper",0),status],inspect_item.bind(item.id),item.id==inspected_item)
		b.icon=SanctumArt.icon(3)
		b.add_theme_constant_override("icon_max_width",26)
	if available!="" and worn=="": W.action(body,"Trang bị nhanh",desk.equip.bind(available,""),true)
	var candidate:Dictionary=profile.crew.item(inspected_item)
	if not candidate.is_empty():
		W.label(body,"%s +%d" % [candidate.name,candidate.get("temper",0)],17,W.GOLD)
		upgrade_controls("gear",candidate.id,candidate.name)
		W.label(body,"So với phụ kiện đang mặc",15,W.SOFT)
		var after:=h.duplicate(true)
		after.accessory_id=candidate.id
		after.equipped_temper=int(candidate.get("temper",0))
		comparison(after)
		for kind in profile.reliquary.RULES.data.gems:
			var def:Dictionary=profile.reliquary.RULES.data.gems[kind]
			W.label(body,"%s chiến dịch · %d → %d" % [def.label,profile.reliquary.socket(h,kind),candidate.get("sockets",{}).get(kind,0)],14)
		W.action(body,"Mặc phụ kiện",desk.equip.bind(inspected_item,"")).disabled=inspected_item==worn
	elif worn!="":
		var after:=h.duplicate(true)
		after.accessory_id=""
		W.label(body,"Nếu tháo phụ kiện",16,W.SOFT)
		comparison(after)
	W.label(body,"Lệnh Chiêu Mộ   %d" % profile.data.guild.tickets,15,W.MINT)
	var shards:=PackedStringArray()
	for key in profile.data.guild.fragments:
		if C.all().has(key) and profile.data.guild.fragments[key]>0: shards.append("%s ×%d" % [C.all()[key].name,profile.data.guild.fragments[key]])
	if not shards.is_empty(): W.label(body,"Mảnh   ·   "+"   /   ".join(shards),14,W.SOFT)

func upgrade_controls(kind: String, key: String, title: String) -> void:
	var q:Dictionary=profile.mastery.quote(id,kind,key)
	if q.get("capped",false):
		W.label(body,"Cấp %d · Tối đa" % q.level,14,W.GOLD)
		return
	if not q.has("target"): return
	var who: String="Nếu %s mặc món này" % h.name if kind=="gear" and q.wearer=="" else str(q.name)
	W.label(body,"%s · LC %d → %d (+%d)" % [who,q.power,q.next_power,q.next_power-q.power],15,W.MINT)
	var cap:int=C.progression.skill_training.cap if kind=="skill" else C.progression.item_tempering.cap
	var effect_text: String
	if kind=="skill":
		var step:float=C.progression.skill_training.step
		effect_text="Hiệu lực ×%.2f → ×%.2f" % [1+(q.level-1)*step,1+(q.target-1)*step]
	else:
		var step:float=C.progression.item_tempering.step
		var base:float=C.progression.accessory_growth
		effect_text="HP và ATK gốc +%.1f%% → +%.1f%%" % [(base+step*q.level)*100,(base+step*q.target)*100]
	W.label(body,"Cấp %d/%d · %s" % [q.level,cap,effect_text],14)
	var label_text:="Nâng chiêu" if kind=="skill" else "Cường hóa"
	var btn:=W.action(body,"%s · %d vàng + %d NL" % [label_text,q.gold,q.materials],confirm_upgrade.bind(q,title))
	btn.disabled=not q.ok
	if not q.ok:
		W.label(body,"Còn thiếu %d vàng · %d nguyên liệu" % [maxi(0,q.gold-profile.data.gold),maxi(0,q.materials-profile.data.materials)],13)
		return
	var bulk:Dictionary=profile.mastery.quote(id,kind,key,-1)
	if bulk.ok and bulk.target>q.target:
		W.action(body,"Nhanh → cấp %d · %d vàng + %d NL" % [bulk.target,bulk.gold,bulk.materials],confirm_upgrade.bind(bulk,title))

func confirm_upgrade(q: Dictionary, title: String) -> void:
	var who:String="Nếu %s mặc" % q.name if q.kind=="gear" and q.wearer=="" else str(q.name)
	desk.confirm("%s · Cấp %d → %d\n%d vàng + %d nguyên liệu\n%s · LC %d → %d" % [
		title,q.level,q.target,q.gold,q.materials,who,q.power,q.next_power],func():
		var result:Dictionary=profile.mastery.purchase(q)
		if result.ok:
			desk.flash="upgrade"
			desk.note("%s đạt cấp %d · %s: %d → %d LC" % [title,q.target,who,q.power,q.next_power])
		else: desk.note(result.message)
		desk.schedule_sync())

func inspect_item(item_id: String) -> void:
	inspected_item=item_id
	update_view("gear")

func slot_icon(index: int, caption: String) -> TextureRect:
	var pic := SanctumArt.picture(right_slots if index==1 else sockets,SanctumArt.icon(index))
	pic.custom_minimum_size=Vector2(40,40)
	pic.mouse_filter=MOUSE_FILTER_PASS
	pic.tooltip_text=caption
	pic.accessibility_name=caption
	return pic

func apply_item(action: String, kind: String, level: int) -> void:
	if not desk.allow_press(): return
	var result: Dictionary=profile.reliquary.change(id,action,kind,level)
	if not result.ok:
		desk.note(result.message)
		desk.schedule_sync()
		return
	desk.flash="upgrade"
	desk.note("Đã cập nhật " + ("bảo vật." if action=="relic" else "ngọc."))
	desk.schedule_sync()

func gems() -> void:
	var forge=profile.reliquary
	var rules: Dictionary=forge.RULES.data
	var item:Dictionary=profile.crew.item(h.get("accessory_id",""))
	W.label(body,"Khảm trên phụ kiện · "+str(item.get("name","Chưa mặc phụ kiện")),15,W.GOLD)
	for kind in rules.gems:
		var def:Dictionary=rules.gems[kind]
		var level:int=forge.socket(h,kind)
		var pic:=slot_icon(def.icon,"%s · %s" % [def.name,"Cấp %d" % level if level else "Ô trống"])
		if level==0: pic.modulate=Color("#76707f")
		if level>0: W.action(body,"Tháo %s · C%d" % [def.name,level],apply_item.bind("remove",kind,level))
	W.label(body,"Kho ngọc",17,W.MINT)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.size_flags_horizontal=SIZE_EXPAND_FILL
	body.add_child(grid)
	var can_auto:=false
	for kind in rules.gems:
		for level in range(1,int(rules.max_gem_level)+1):
			var amount:int=forge.count(kind,level)
			if level!=1 and amount==0: continue
			var def:Dictionary=rules.gems[kind]
			var btn:=W.action(grid,"C%d ×%d" % [level,amount],select_gem.bind(kind,level),kind==chosen_gem and level==gem_level)
			btn.custom_minimum_size=Vector2(70,44)
			btn.size_flags_horizontal=SIZE_EXPAND_FILL
			btn.icon=SanctumArt.icon(def.icon)
			btn.add_theme_constant_override("icon_max_width",25)
			btn.tooltip_text=def.name
			if amount>0 and level>forge.socket(h,kind): can_auto=true
	var def:Dictionary=rules.gems[chosen_gem]
	var owned:int=forge.count(chosen_gem,gem_level)
	W.label(body,"Tổng từ phụ kiện · +%d EXP · +%d vàng" % [forge.socket(h,"ruby"),forge.socket(h,"amber")],14,W.MINT)
	W.label(body,"%s · Cấp %d" % [def.name,gem_level],17,W.GOLD)
	W.label(body,"+%d %s mỗi lần thắng chiến dịch khi mang phụ kiện này." % [gem_level,def.label],14)
	W.label(body,"Nguyên liệu trong túi · %d" % profile.data.materials,14,W.SOFT)
	W.action(body,"Chế ngọc C1 · %d NL" % rules.gem_cost,apply_item.bind("craft",chosen_gem,1)).disabled=profile.data.materials<rules.gem_cost
	W.action(body,"Khảm ngọc đã chọn",apply_item.bind("set",chosen_gem,gem_level)).disabled=item.is_empty() or owned==0 or forge.socket(h,chosen_gem)==gem_level
	W.action(body,"Ghép %d viên cùng cấp" % rules.merge_count,apply_item.bind("merge",chosen_gem,gem_level)).disabled=owned<rules.merge_count or gem_level>=rules.max_gem_level
	W.action(body,"Khảm nhanh",apply_item.bind("auto",chosen_gem,1)).disabled=item.is_empty() or not can_auto

func select_gem(kind: String, level: int) -> void:
	chosen_gem=kind
	gem_level=level
	update_view("gems")

func relic() -> void:
	var relic:Dictionary=profile.reliquary.RULES.data.relic
	var level:=int(h.get("relic_level",0))
	slot_icon(relic.icon,relic.name)
	var image:=SanctumArt.picture(body,SanctumArt.icon(relic.icon))
	image.custom_minimum_size.y=75
	W.label(body,"%s · Hạng %s" % [relic.name,relic.rank],19,C.tint(relic.rank))
	W.label(body,"Cấp %d/%d · Nội tại Tầm Tích" % [level,relic.costs.size()],16)
	W.label(body,"+%d nguyên liệu khi nhân vật tham gia trận thắng chiến dịch." % level,15,W.MINT)
	if level<relic.costs.size():
		var cost:=int(relic.costs[level])
		W.label(body,"Cấp kế · +%d nguyên liệu mỗi trận" % (level+1),14)
		W.action(body,("%s · %d/%d NL" % ["Đúc ấn" if level==0 else "Nâng ấn",profile.data.materials,cost]),apply_item.bind("relic","",level)).disabled=profile.data.materials<cost

func awakening() -> void:
	if not h.has("evolution"):
		W.label(body,"Chủ tướng mở kỹ năng qua bốn bậc nghề. Đồng đội dùng mảnh riêng để tiến hóa.",16)
		W.action(body,"Xem cây nghề",desk.switch_detail.bind("jobs"))
		return
	W.label(body,"Sao → Trăng → Mặt Trời",17,W.MINT)
	W.label(body,"Mỗi pha có 5 bậc. Chuyển pha ở bậc 6 và 11. Tiến hóa tăng HP và ATK.",14)
	evolution()

func jobs() -> void:
	var spec:Dictionary=Jobs.JOBS[h.job]
	var tier:=int(h.tier)
	var sigil:=SanctumArt.picture(body,Profession.crest(h))
	sigil.custom_minimum_size.y=52
	W.label(body,"%s · Job %d/4" % [Jobs.title(h),tier],17,W.MINT)
	W.label(body,"Trần phẩm chất chiêu mộ theo nghề chủ tướng: D / B / S / SSS.",14,W.SOFT)
	for branch in 2:
		var path: Array=spec.paths[branch]
		W.label(body,"Nhánh %d · %s" % [branch+1,path[0]],17,W.GOLD)
		for i in 3:
			var look:Dictionary={"job":h.job,"gender":h.gender,"tier":i+2,"branch":branch}
			var line:=HBoxContainer.new()
			body.add_child(line)
			SanctumArt.picture(line,Profession.crest(look)).custom_minimum_size=Vector2(30,30)
			var caption:=W.column(line,0)
			W.label(caption,path[i],16,W.GOLD)
			W.label(caption,"Cấp %d · %s" % [Jobs.PROMOTION_LEVELS[i],spec.techniques[branch][i]],13)
			var preview:=SanctumArt.picture(line,Profession.full(look))
			preview.custom_minimum_size=Vector2(46,52)
			preview.accessibility_name=path[i]
		if id=="player" and tier<4 and (tier==1 or branch==h.branch):
			var after:=h.duplicate()
			after.tier=tier+1
			after.branch=branch
			comparison(after)
			var btn:=W.action(body,"Chuyển "+str(path[tier-1]),confirm_job.bind(branch,tier))
			btn.disabled=int(h.level)<Jobs.PROMOTION_LEVELS[tier-1]
	if id!="player": W.label(body,"Đồng đội gia nhập với nghề và nhánh cố định trong thư tịch.",14,W.SOFT)

func confirm_job(branch: int, tier: int) -> void:
	desk.confirm("Chuyển nghề sang %s?" % Jobs.JOBS[h.job].paths[branch][tier-1],func():
		if h.tier!=tier: return
		var old:=C.power(h)
		if profile.promote(branch): desk.finish({"ok":true},old,"Đã chuyển nghề.",true))

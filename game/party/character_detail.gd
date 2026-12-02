extends VBoxContainer

const W = preload("res://game/guild/widgets.gd")
const C = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
const Art = preload("res://game/hero_art.gd")
var desk
var profile
var id: String
var h: Dictionary

func setup(screen, selected: String, tab: String) -> void:
	desk=screen
	profile=desk.profile
	id=selected
	h=profile.crew.hero(id)
	if h.is_empty(): return
	var identity := PanelContainer.new()
	var color := C.tint(h.quality) if h.has("quality") else W.GOLD
	identity.add_theme_stylebox_override("panel",W.frame(W.PANEL.lerp(color,.07),color,10))
	add_child(identity)
	var backdrop:=TextureRect.new()
	backdrop.texture=preload("res://art/arenas/beacon-dock.webp")
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.modulate=Color(.6,.66,.72,.35)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	identity.add_child(backdrop)
	var row := HBoxContainer.new()
	identity.add_child(row)
	var face := TextureRect.new()
	face.texture=desk.portrait(id)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size=Vector2(85,100)
	row.add_child(face)
	var summary := W.column(row,2)
	W.label(summary,h.name,24,color)
	W.label(summary,"%s   ·   Cấp %d" % [Jobs.title(h),h.level],16)
	if h.has("quality"): W.label(summary,"%s   ·   %s %s" % [h.quality,C.badge(h.evolution),C.evolution(h.evolution)],15,C.badge_color(h.evolution))
	else: W.label(summary,"Nhân vật chính" if id=="player" else "Đồng đội",15,W.GOLD)
	var power := W.label(summary,"%d lực chiến · ×%.2f" % [C.power(h),C.power_factor(h)],16,W.MINT)
	power.mouse_filter=Control.MOUSE_FILTER_PASS
	power.tooltip_text="Hệ số so với nhân vật cấp 1 cùng nghề gốc. Lực chiến tính từ sinh lực và sát thương đánh thường mỗi giây."
	if desk.flash!="":
		var tint:Color=C.badge_color(int(h.get("evolution",1)))
		identity.modulate=Color(1.5,1.45,1.25)
		var fx:=create_tween()
		if desk.flash=="phase":
			fx.tween_property(identity,"modulate",tint,.18)
			fx.tween_property(identity,"modulate",Color(1.65,1.55,1.25),.21)
		fx.tween_property(identity,"modulate",Color.WHITE,.35)
		desk.flash=""
	var tabs:=HFlowContainer.new()
	add_child(tabs)
	for pair in [["overview","Tổng quan"],["level","Nâng cấp"],["evolution","Tiến hóa"],["skills","Kỹ năng"],["gear","Trang bị"]]:
		if pair[0]=="evolution" and not h.has("evolution"): continue
		W.action(tabs,pair[1],desk.switch_detail.bind(pair[0]),tab==pair[0])
	match tab:
		"level": levels()
		"evolution": evolution()
		"skills": skills()
		"gear": equipment()
		_: overview()

func overview() -> void:
	var values:=C.stats(h)
	W.label(self,Jobs.JOBS[h.job].role,20,W.GOLD)
	var stat_label:=W.label(self,"Sinh lực   %d      Tấn công   %.1f\nNhịp đánh   %.2f giây      Di chuyển   %d\nTầm đánh   %d" % [roundi(values.hp),values.atk,values.pace,values.speed,values.reach],17)
	stat_label.mouse_filter=Control.MOUSE_FILTER_PASS
	stat_label.tooltip_text="Nhịp đánh là số giây giữa hai đòn thường khi đã vào tầm. Di chuyển tính bằng đơn vị sân mỗi giây."
	var names := {"color_grade":"Bậc màu","base":"Cơ bản","level":"Level","job":"Bậc nghề","evolution":"Tiến hóa","gear":"Phụ kiện"}
	var parts:=C.sources(h)
	for source in parts:
		if parts[source]<=0: continue
		var spec: Dictionary=Jobs.JOBS[h.job]
		W.label(self,"%s    +%.1f HP    +%.1f ATK" % [names[source],spec.hp*parts[source],spec.atk*parts[source]],15,W.SOFT)
	if h.get("acquired_at",0)>0:
		W.label(self,"Gia nhập  ·  "+Time.get_datetime_string_from_unix_time(h.acquired_at,true)+" UTC",14,W.SOFT)

func progress_bar(current: int, goal: int, color: Color) -> void:
	var bar:=ProgressBar.new()
	bar.max_value=maxi(1,goal)
	bar.value=mini(current,goal) if goal else 1
	bar.show_percentage=false
	bar.custom_minimum_size.y=12
	bar.add_theme_stylebox_override("fill",W.frame(color,color,0))
	add_child(bar)

func comparison(after: Dictionary) -> void:
	var before:=C.stats(h)
	var next:=C.stats(after)
	var delta:=C.power(after)-C.power(h)
	W.label(self,"Sinh lực    %.1f → %.1f   (%+.1f)\nTấn công   %.1f → %.1f   (%+.1f)\nLực chiến   %d → %d   (%+d)" % [before.hp,next.hp,next.hp-before.hp,before.atk,next.atk,next.atk-before.atk,C.power(h),C.power(after),delta],16,W.MINT)

func levels() -> void:
	var grade:int=int(h.get("color_grade",0))
	var grades:Array=profile.COLOR_GRADES.data
	W.label(self,"Bậc màu · "+str(grades[grade].name.vi),20,W.MINT)
	if grade+1<grades.size():
		var chapter:Dictionary=profile.MAPS.chapters[grade]
		W.label(self,"Nguyên liệu · "+str(chapter.name),18,W.GOLD)
		for slot in 6:
			var item:String=chapter.items[slot]
			var source:String="Thường" if slot<3 else ("Tinh anh" if slot<5 else "Điện thờ")
			W.label(self,"%s · %d/1 · %s %d.%d" % [item,profile.data.grade_bag.get(item,0),source,grade+1,slot+1 if slot<3 else (slot-2 if slot<5 else 1)],15)
		W.action(self,"Lên bậc "+str(grades[grade+1].name.vi),func():
			var old:=C.power(h)
			desk.finish(profile.grade_up(id,grade),old,"Đã nâng bậc màu.")).disabled=not profile.has_recipe(grade)
	var xp:int=profile.data.xp if id=="player" else h.experience
	var goal:int=profile.crew.exp_goal(h.level)
	W.label(self,"Kinh nghiệm   %d / %d" % [xp,goal],18,W.GOLD)
	progress_bar(xp,goal,W.MINT)
	if id=="player":
		W.label(self,"Nhận EXP từ chiến dịch và phần thưởng AFK.",16)
		return
	W.label(self,"Giới hạn hiện tại   %d   ·   Vàng trong kho   %d" % [profile.crew.level_limit(),profile.data.gold],16)
	if h.level>=profile.crew.level_limit():
		W.label(self,"Đã đạt giới hạn. EXP dư được giữ cho lần nhân vật chính lên cấp.",15,W.SOFT)
		return
	var choices:=HFlowContainer.new()
	add_child(choices)
	for n in [1,5,10,-1]:
		W.action(choices,"Tối đa" if n==-1 else "+%d cấp" % n,desk.choose_training.bind(n),desk.training_count==n)
	var quote:Dictionary=profile.crew.training(id,desk.training_count)
	if quote.steps>0:
		var after:=h.duplicate(true)
		after.level=quote.level
		W.label(self,"Cấp %d → %d   ·   %d vàng" % [h.level,quote.level,quote.gold],19,W.GOLD)
		comparison(after)
	if not quote.ok: W.label(self,quote.message,15,W.SOFT)
	var button:=W.action(self,"Nâng %d cấp" % quote.steps if quote.steps>0 else "Nâng cấp",desk.train.bind(h.level),true)
	button.disabled=not quote.ok

func evolution() -> void:
	var current:=int(h.evolution)
	var cost:=C.cost(current)
	var shards:=int(profile.data.guild.fragments.get(id,0))
	W.label(self,"%s %s" % [C.badge(current),C.evolution(current)],20,C.badge_color(current))
	if cost==0:
		W.label(self,"MAX   ·   %d mảnh dư" % shards,18,W.GOLD)
		return
	W.label(self,"Tiếp theo   %s %s" % [C.badge(current+1),C.evolution(current+1)],18,C.badge_color(current+1))
	W.label(self,"Mảnh %s   %d / %d" % [h.name,shards,cost],16)
	progress_bar(shards,cost,C.badge_color(current+1))
	var after:=h.duplicate(true)
	after.evolution=current+1
	comparison(after)
	var button:=W.action(self,"Tiến hóa · %d mảnh" % cost,desk.evolve.bind(current),shards>=cost)
	button.disabled=shards<cost
	if shards<cost: W.action(self,"Đến Công Hội tìm mảnh",desk.go_guild)

func skill_row(name_text: String, special: bool, description: String, id := "") -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",W.frame(W.PANEL,Color("#47616a")))
	add_child(panel)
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
	W.label(col,description,15)

func skills() -> void:
	if C.all().has(h.get("guild_id","")):
		for id in C.all()[h.guild_id].skills:
			var sk:Dictionary=preload("res://data/skills/expedition.json").data[id]
			skill_row(sk.name,sk.skill_slot==3,"%s · %.1fs · %d năng lượng\n%s" % [sk.skill_type,sk.cooldown,sk.mana_cost,sk.description],id)
		return
	var stats:=C.stats(h)
	var force:=C.skill_force(stats.atk,h.tier,h.job,h.branch)
	skill_row("Đánh thường",false,"%.1f sát thương lên địch gần nhất mỗi %.2f giây trong tầm. Hồi 25 năng lượng mỗi đòn." % [C.normal_damage(stats.atk,h.tier),stats.pace])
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

func equipment() -> void:
	var worn:String=h.get("accessory_id","")
	var current:Dictionary=profile.crew.item(worn)
	W.label(self,"Phụ kiện   ·   "+str(current.get("name","Ô trống")),19,W.GOLD)
	if worn!="": W.action(self,"Tháo toàn bộ (1 món)",desk.confirm.bind("Tháo phụ kiện của %s?" % h.name,desk.equip.bind("", "")))
	if profile.data.gear.is_empty(): W.label(self,"Kho chưa có phụ kiện. Có thể nhận khi vượt ải hoặc nhận thưởng AFK.",16,W.SOFT)
	var available:=""
	for item in profile.data.gear:
		var wearer:String=profile.crew.wearer(item.id)
		if wearer=="" and available=="": available=item.id
		var status: String="Trong kho" if wearer=="" else "Đang dùng · "+str(profile.crew.hero(wearer).name)
		var b:=W.action(self,"%s   ·   %s" % [item.name,status],desk.equip.bind(item.id,""),item.id==worn)
		b.disabled=item.id==worn
	if available!="" and worn=="": W.action(self,"Trang bị nhanh",desk.equip.bind(available,""),true)
	if not profile.data.gear.is_empty():
		var after:=h.duplicate(true)
		after.accessory_id="" if worn!="" else profile.data.gear[0].id
		W.label(self,"Sau khi tháo" if worn!="" else "Sau khi trang bị",16,W.SOFT)
		comparison(after)
		W.label(self,"Các phụ kiện hiện có cùng mức cộng %.0f%% HP và ATK cơ bản." % (C.progression.accessory_growth*100),14,W.SOFT)
	W.label(self,"Lệnh Chiêu Mộ   %d" % profile.data.guild.tickets,15,W.MINT)
	var shards:=PackedStringArray()
	for key in profile.data.guild.fragments:
		if C.all().has(key) and profile.data.guild.fragments[key]>0: shards.append("%s ×%d" % [C.all()[key].name,profile.data.guild.fragments[key]])
	if not shards.is_empty(): W.label(self,"Mảnh   ·   "+"   /   ".join(shards),14,W.SOFT)

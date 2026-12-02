extends RefCounted

const Profession = preload("res://game/party/profession_art.gd")

const C=preload("res://game/guild/catalog.gd")
const W=preload("res://game/guild/widgets.gd")
const Tech=preload("res://game/party/skill_runtime.gd")
const Room=preload("res://game/party/skill_room.gd")
var filters:Dictionary={}
var page:=0
var selected:=""

func open(ui) -> void:
	ui.heading.text="Thư tịch nhân vật"
	var all:=C.all()
	var owned:=0
	for id in all:
		if ui.profile.guild.roster_index(id)>=0: owned+=1
	W.label(ui.body,"Đã gặp %d / %d đồng đội" % [owned,all.size()],21,W.GOLD)
	var controls:=HFlowContainer.new()
	ui.body.add_child(controls)
	W.action(controls,"Cây nghề",ui._show.bind("job_tree"))
	var jobs:Dictionary=C.rules.recruitment.jobs
	var choices:={"class_id":{},"job_tier":{},"job_id":{},"rank":{},"combat_role":{},"owned":{"yes":"Đã sở hữu","no":"Chưa sở hữu"}}
	for row in all.values():
		choices.class_id[row.class_id]=row.job
		choices.job_tier[str(int(row.job_tier))]="Bậc %d" % row.job_tier
		if str(row.class_id)==filters.get("class_id",str(row.class_id)) and str(int(row.job_tier))==filters.get("job_tier",str(int(row.job_tier))):
			choices.job_id[row.job_id]=jobs[row.job_id].name
		choices.rank[row.rank]=row.rank
		choices.combat_role[row.combat_role]=row.combat_role
	var labels:=["Mọi lớp","Mọi bậc nghề","Mọi nhánh nghề","Mọi phẩm chất","Mọi vai trò","Bộ sưu tập"]
	var index:=0
	for key in choices:
		var menu:=OptionButton.new()
		controls.add_child(menu)
		menu.add_item(labels[index])
		index+=1
		var keys:Array=choices[key].keys()
		for k in keys: menu.add_item(choices[key][k])
		menu.select(keys.find(filters.get(key,""))+1)
		menu.item_selected.connect(func(i):
			if i==0: filters.erase(key)
			else: filters[key]=keys[i-1]
			if key in ["class_id","job_tier"]: filters.erase("job_id")
			page=0
			ui._show("roster"))
	var rows: Array=[]
	for row in all.values():
		var pass_filter:=true
		for k in filters:
			var value:String
			if k=="owned": value="yes" if ui.profile.guild.roster_index(row.id)>=0 else "no"
			elif k=="job_tier": value=str(int(row.job_tier))
			else: value=str(row[k])
			if value!=filters[k]: pass_filter=false; break
		if pass_filter: rows.append(row)
	var grid:GridContainer=ui._grid()
	var pages:=maxi(1,ceili(rows.size()/12.0))
	page=clampi(page,0,pages-1)
	for row in rows.slice(page*12,(page+1)*12):
		var col:=W.column(grid,3)
		var card_data:Dictionary=row.duplicate()
		card_data.job=jobs[row.job_id].name
		W.card(col,card_data,C.initial(row.rank),90)
		W.action(col,"Xem hồ sơ",func(): selected=row.id; ui._show("showcase"))
	if rows.is_empty(): W.label(ui.body,"Chưa có nhân vật khớp với bộ lọc.",16)
	if page>0: W.action(ui.footer,"‹ Trang trước",func(): page-=1; ui._show("roster"))
	var page_label:=W.label(ui.footer,"%d / %d" % [page+1,pages],16)
	page_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	page_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if page+1<pages: W.action(ui.footer,"Trang sau ›",func(): page+=1; ui._show("roster"))

func showcase(ui) -> void:
	var hero:Dictionary=C.all()[selected]
	ui.heading.text=hero.name
	var jobs:Dictionary=C.rules.recruitment.jobs
	var illustration:=W.picture(ui.body,selected,188)
	illustration.texture=load(hero.full_art_asset)
	W.label(ui.body,hero.title+"   ·   "+hero.rank,22,C.tint(hero.rank),true)
	W.label(ui.body,"%s  /  %s  ·  Bậc %d  ·  %s" % [hero.job,jobs[hero.job_id].name,hero.job_tier,hero.combat_role],17,W.MINT,true)
	W.label(ui.body,hero.biography,16)
	W.label(ui.body,"%s   ·   HP %d   ·   ATK %.1f   ·   Tầm %d" % [hero.weapon_type,hero.base_stats.hp,hero.base_stats.atk,hero.attack_range],16)
	var prob:Dictionary=ui.current_odds().get("heroes",{})
	W.label(ui.body,"Công Hội  ·  "+("%.3f%% trong lựa chọn hiện tại" % (100*prob[selected]) if prob.has(selected) else ("Ngoài danh sách hiện tại" if not prob.is_empty() else "Chờ thông tin tỷ lệ từ máy chủ")),15,W.GOLD)
	for id in hero.skills:
		var skill:Dictionary=Tech.BOOK.data[id]
		var button:=W.action(ui.body,skill.name+"   ›",func(): var room:=Room.new(); ui.body.add_child(room); room.open(hero,id,false); room.popup_centered_clamped(Vector2i(680,610)))
		button.icon=C.skill_icon(id)
		button.add_theme_constant_override("icon_max_width",36)
		W.label(ui.body,"%s · %s giây · %s năng lượng · %d%%\n%s" % [skill.skill_type,skill.cooldown,skill.mana_cost,roundi(skill.proc_chance*100),skill.description],15)
	if OS.is_debug_build() and "--character-lab" in OS.get_cmdline_user_args():
		W.action(ui.footer,"Phòng thử nghiệm",func(): var room:=Room.new(); ui.body.add_child(room); room.open(hero,hero.skills[0],true); room.popup_centered_clamped(Vector2i(760,700)))

func tree(ui) -> void:
	ui.heading.text="Cây nghề"
	var professions:Dictionary=C.rules.recruitment.jobs
	for cid in C.rules.recruitment.class_weights:
		var root_button:=W.action(ui.body,professions[cid].name+"   ·   "+str(cid).capitalize(),pick_job.bind(ui,cid),true)
		root_button.icon=Profession.crest({"job":professions[cid].name})
		root_button.add_theme_constant_override("icon_max_width",30)
		for branch in [0,1]:
			var line:=HFlowContainer.new()
			ui.body.add_child(line)
			for tier in [2,3,4]:
				for id in professions:
					var job:Dictionary=professions[id]
					if job.class_id==cid and int(job.branch)==branch and int(job.tier)==tier:
						var node:=W.action(line,"%d · %s" % [tier,job.name],pick_job.bind(ui,id))
						node.icon=Profession.crest({"job":professions[cid].name,"tier":tier,"branch":branch})
						node.add_theme_constant_override("icon_max_width",26)

func pick_job(ui,id:String) -> void:
	filters={"job_id":id}
	page=0
	ui._show("roster")

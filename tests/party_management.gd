extends SceneTree

const Progress = preload("res://game/progress.gd")
const C = preload("res://game/guild/catalog.gd")
const Tile = preload("res://game/party/formation_tile.gd")
const Combat = preload("res://game/battle.gd")

class TestProfile extends Progress:
	var fail_write := false
	func save_profile() -> Error:
		if fail_write: return ERR_FILE_CANT_WRITE
		return super.save_profile()

var profile
var folder: String
var checks := 0
var errors := 0

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",message)

func _initialize() -> void:
	run.call_deferred()

func add_batch(ids: Array) -> void:
	profile.data.guild.tickets+=ids.size()
	var order:Dictionary=profile.guild.reserve(ids.size())
	expect(order.ok,"reserve")
	var result:Dictionary=profile.guild.resolve({"id":order.order.id,"heroes":ids,"pity":0})
	expect(result.ok,"settlement")

func run() -> void:
	folder=OS.get_temp_dir().path_join("party-qa-"+Crypto.new().generate_random_bytes(6).hex_encode())
	DirAccess.make_dir_recursive_absolute(folder)
	profile=TestProfile.new(folder.path_join("progress.save"))
	profile.create_profile("Hải Minh","Swordsman","Nam")
	var legacy:Dictionary=profile.data.duplicate(true)
	legacy.erase("guild")
	legacy.erase("formations")
	legacy.erase("active_formation")
	legacy.formation=[1,0]
	legacy.gear=[Progress.GEAR[0],Progress.GEAR[0],Progress.GEAR[1]]
	legacy.equipped=Progress.GEAR[0]
	legacy.recruits[0].level=3
	for h in legacy.recruits:
		for key in ["guild_id","is_new","acquired_at","experience","evolution","quality"]: h.erase(key)
	profile.data=legacy
	profile.save_profile()
	expect(profile.load_profile(),"read legacy")
	var original:Array=profile.formations.active().duplicate()
	expect(original==["player","kael","","","lyra",""],"migrate physical 3x2 layout")
	expect(profile.crew.hero("lyra").level==3 and not profile.crew.hero("lyra").is_new,"preserve old level and ownership")
	expect(profile.data.hero.accessory_id==profile.data.gear[0].id and profile.data.gear[0].id!=profile.data.gear[1].id,"migrate individual copies")
	expect(profile.data.formations.size()==3 and profile.formations.valid(original),"three presets")

	add_batch(["nera","nera","torren","sable","sable","orin","orin","lam-vu","ha-san","hai-tran"])
	expect(profile.data.recruits.size()==9 and profile.formations.active()==original,"new bench members")
	expect(profile.crew.hero("nera").is_new and profile.crew.hero("nera").acquired_at>0,"new flag and acquisition time")
	expect(profile.data.guild.fragments.nera==20 and profile.data.guild.fragments.orin==60,"duplicates in same batch")
	expect(profile.crew.sorted_ids({"search":" NERa "})==["nera"],"search")
	expect(profile.crew.sorted_ids({"team":1}).size()==3 and profile.crew.sorted_ids({"team":2}).size()==7,"formation filters")
	expect(profile.crew.sorted_ids({"rank":"B","job":"Mage","stage":1})==["orin"],"combined filters")
	expect("nera" in profile.crew.sorted_ids({"up":true}),"upgrade filter")
	for key in ["name","rank","evolution","level","power","received"]:
		var asc:Array=profile.crew.sorted_ids({},key,true)
		var desc:Array=profile.crew.sorted_ids({},key,false)
		expect(asc.size()==10 and desc.size()==10 and asc[0]!=desc[0],"both directions "+key)
	profile.crew.mark_seen("nera")
	expect(not profile.crew.hero("nera").is_new,"seen persists")
	check_training()
	check_items()
	check_formations()
	var saved:Dictionary=profile.data.duplicate(true)
	expect(profile.load_profile() and profile.data.formations==saved.formations and profile.data.active_formation==saved.active_formation,"load active preset")
	expect(profile.data.gear==saved.gear and profile.data.recruits==saved.recruits,"load gear xp and timestamps")
	await check_ui()
	print("PARTY_CHECKS ",checks," FAILURES ",errors)
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	quit(1 if errors else 0)

func check_training() -> void:
	profile.data.hero.level=20
	profile.data.gold=10000
	var h:Dictionary=profile.crew.hero("kael")
	h.experience=10
	var old:=C.power(h)
	var q:Dictionary=profile.crew.training("kael",1)
	expect(q.gold==32 and q.level==2 and q.xp==0,"discount from earned XP")
	expect(profile.crew.train("kael",1,1).ok and profile.data.gold==9968 and C.power(h)>old,"single training")
	expect(not profile.crew.train("kael",1,1).ok and profile.data.gold==9968,"stale rapid request")
	var quoted:Dictionary=profile.crew.training("kael",5)
	expect(quoted.gold==440 and quoted.steps==5,"sum five individual prices")
	expect(profile.crew.train("kael",5,2).ok and h.level==7,"five levels")
	expect(profile.crew.train("kael",10,7).ok and h.level==17,"ten levels")
	profile.data.gold=0
	expect(not profile.crew.train("kael",1,17).ok and h.level==17,"insufficient gold")
	profile.data.gold=300
	expect(profile.crew.train("kael",-1,17).ok and h.level==18 and profile.data.gold==4,"max affordable")
	profile.data.gold=5000
	expect(profile.crew.train("kael",-1,18).ok and h.level==20,"max under player cap")
	expect(not profile.crew.train("kael",1,20).ok,"cannot cross cap")
	h.experience=0
	profile.crew.reward_exp(1200,["kael"])
	expect(h.experience==300 and h.level==20,"bank experience at cap")
	profile.data.hero.level=21
	profile.crew.reward_exp(0,[])
	expect(h.level==21 and h.experience==27,"apply stored XP preserve remainder")
	var before:Dictionary=profile.data.duplicate(true)
	profile.fail_write=true
	expect(not profile.crew.train("nera",1,1).ok and profile.data==before,"rollback training on save failure")
	profile.fail_write=false

func check_items() -> void:
	var item_id:String=profile.data.gear[0].id
	var old_power:=C.power(profile.crew.hero("kael"))
	expect(not profile.crew.equip("kael",item_id).ok and profile.crew.wearer(item_id)=="player","transfer requires confirmation")
	expect(profile.crew.equip("kael",item_id,"player").ok and profile.crew.wearer(item_id)=="kael","confirmed transfer")
	expect(C.power(profile.crew.hero("kael"))>old_power and profile.data.hero.get("accessory_id","")=="","power updates for both wearers")
	expect(not profile.crew.equip("lyra","missing").ok,"unknown item rejected")
	expect(profile.crew.equip("kael",profile.data.gear[1].id).ok and profile.crew.wearer(item_id)=="","swap copies")
	expect(profile.crew.equip("kael","").ok and C.power(profile.crew.hero("kael"))==old_power,"unequip")
	profile.crew.equip("lyra",item_id)
	var before:Dictionary=profile.data.duplicate(true)
	profile.fail_write=true
	expect(not profile.crew.equip("kael",item_id,"lyra").ok and profile.data==before,"rollback transfer")
	profile.fail_write=false

func check_formations() -> void:
	var manager=profile.formations
	var first:Array=manager.active().duplicate()
	var draft:Array=first.duplicate()
	expect(manager.assign(draft,"nera",2),"add by id")
	expect(manager.assign(draft,"nera",3) and draft[2]=="" and draft[3]=="nera","move to empty slot")
	expect(manager.assign(draft,"lyra",3) and draft[4]=="nera" and draft[3]=="lyra","swap slots")
	expect(manager.assign(draft,"torren",3) and "lyra" not in draft,"replace with bench")
	expect(not manager.assign(draft,"lyra",0),"cannot remove protagonist")
	var invalid:=draft.duplicate()
	invalid[2]="torren"
	expect(not manager.save("2",invalid,true).ok and profile.data.active_formation=="1","reject duplicates")
	invalid[2]="absent"
	expect(not manager.save("2",invalid,true).ok,"reject unowned")
	var auto:Array=manager.suggested()
	expect(manager.valid(auto) and "" not in auto,"auto full party")
	expect("kael" in auto.slice(0,2) and profile.crew.hero(auto[4]).job in ["Priest","Mage","Archer"],"role/power preference")
	expect(manager.save("2",draft,false).ok and manager.active()==first,"inactive save")
	expect(manager.save("2",draft,true).ok and profile.data.formations["1"]==first,"activate without overwriting other preset")
	var sum_power:=0
	var sum_base:=0
	var party:Array=profile.party()
	var battle:=Combat.new()
	battle.begin(party,3,false)
	for i in party.size():
		var member:Dictionary=party[i]
		var actor:Dictionary=battle.allies[i]
		var real:Dictionary=profile.crew.hero(member.character_id)
		sum_power+=C.power(real)
		sum_base+=C.base_power(real)
		expect(is_equal_approx(C.power_factor(real),float(C.power(real))/C.base_power(real)),"individual rating multiplier")
		expect(actor.pos==manager.slots_meta()[draft.find(member.character_id)].position and is_equal_approx(actor.max_hp,C.stats(real).hp) and actor.skill==(Progress.Jobs.skill(real) if member.character_id=="player" else preload("res://data/skills/expedition.json").data[C.all()[member.character_id].skills[2]].name),"live battle slot and stats "+member.character_id)
	expect(is_equal_approx(manager.power_factor(draft),float(sum_power)/sum_base),"team rating weighted by base power")
	party[0].level=999
	expect(profile.data.hero.level!=999 and manager.power(draft)==sum_power,"detached snapshot and team power")
	battle.free()
	profile.fail_write=true
	expect(not manager.save("1",auto,true).ok and profile.data.active_formation=="2","rollback preset")
	profile.fail_write=false
	profile.save_profile()

func settle() -> void:
	for frame in 5: await process_frame

func mouse(at: Vector2, pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.position=at
	event.global_position=at
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	root.push_input(event,true)

func capture(tag: String) -> void:
	if "--frames" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-party-"+tag+".png"))

func check_ui() -> void:
	var main=preload("res://game/main.tscn").instantiate()
	main.profile=profile
	root.add_child(main)
	main._open_guild("","list")
	var shell=main.guild_screen
	var panel=shell.crew_panel
	await settle()
	expect(panel.cards.get_child_count()==10,"owned grid through main lobby")
	var search:LineEdit=panel.find_children("*","LineEdit",true,false)[0]
	search.text="lyr"
	search.text_changed.emit(search.text)
	expect(panel.cards.get_child_count()==1 and panel.cards.get_child(0).get_child(-1).tooltip_text.ends_with("Lyra"),"live search updates visible cards")
	search.text=""
	search.text_changed.emit("")
	await settle()
	await capture("roster")
	var hit:Button
	for card in panel.cards.get_children():
		var candidate:Button=card.get_child(-1)
		if candidate.tooltip_text=="Mở hồ sơ Nera": hit=candidate
	if not is_instance_valid(hit): expect(false,"tap target exists"); main.free(); return
	panel.list_scroll.ensure_control_visible(hit)
	await settle()
	var cursor:=hit.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=cursor
	motion.global_position=cursor
	root.push_input(motion,true)
	mouse(cursor,true)
	mouse(cursor,false)
	await settle()
	expect(panel.selected=="nera" and panel.view=="detail","card button opens detail")
	panel.cycle(1)
	expect(panel.selected!="nera","cycle next")
	panel.cycle(-1)
	expect(panel.selected=="nera","cycle previous")
	for section in ["overview","level","skills","gear","evolution"]:
		panel.switch_detail(section)
		expect(is_instance_valid(panel.details) and panel.details.get_child_count()>2,"detail "+section)
	profile.data.guild.fragments.nera=80
	profile.crew.hero("nera").evolution=5
	panel.evolve(5)
	panel.evolve(6)
	expect(profile.crew.hero("nera").evolution==6 and profile.data.guild.fragments.nera==0,"rapid evolution guarded")
	await settle()
	await capture("moon")
	panel.switch_detail("gear")
	var copy_id:String=profile.data.gear[0].id
	panel.equip(copy_id,"")
	expect(is_instance_valid(panel.dialog) and profile.crew.wearer(copy_id)=="lyra","transfer confirmation displayed in detail")
	panel.dialog.confirmed.emit()
	expect(profile.crew.wearer(copy_id)=="nera","confirmed transfer in UI")
	panel.switch_detail("evolution")
	panel.go_guild()
	shell._back()
	panel=shell.crew_panel
	expect(panel.selected=="nera" and panel.tab=="evolution","guild round trip")
	panel.back()
	panel.navigate("formation")
	var board=panel.board
	var target:int=board.draft.find("torren")
	var button:Tile
	for node in board.find_children("*","Button",true,false):
		if node is Tile and node.slot==target: button=node
	var payload={"crew_board":board,"hero":"lyra"}
	expect(button._can_drop_data(Vector2.ZERO,payload),"accept owned drag")
	button._drop_data(Vector2.ZERO,payload)
	expect(board.draft[target]=="lyra" and board.dirty(),"drop into occupied slot")
	board.cell_pressed("lyra",target)
	board.remove_selected()
	expect(board.draft[target]=="","remove member by tap")
	board.clear_team()
	expect(board.draft.count("")==5 and board.draft.count("player")==1,"clear retains protagonist")
	board.request_preset("1")
	expect(is_instance_valid(panel.dialog) and board.preset=="2","unsaved changes confirmation")
	panel.dialog.canceled.emit()
	board.auto_arrange()
	board.save(true)
	expect(profile.formations.active()==board.draft,"save from board")
	var participant_xp:int=profile.crew.hero("torren").experience
	var bench_xp:int=profile.crew.hero("lyra").experience
	# Torren started this round in preset 2. The newly saved party contains Lyra instead.
	expect(main.battle.allies.any(func(a): return a.character_id=="torren") and "torren" not in board.draft,"round uses snapshot after formation edit")
	main._battle_result(true)
	expect(profile.crew.hero("torren").experience==participant_xp+12 and profile.crew.hero("lyra").experience==bench_xp,"reward earned by starting party")
	main._begin_round()
	expect(main.battle.allies.map(func(a): return a.character_id)==profile.party().map(func(h): return h.character_id),"new lineup enters next round")
	for dims in [Vector2i(390,844),Vector2i(320,568),Vector2i(844,390),Vector2i(1180,740)]:
		root.size=dims
		await settle()
		expect(board.get_global_rect().end.x<=shell.size.x+1,"formation fits "+str(dims))
		if dims.x==390: await capture("formation-mobile")
		panel.navigate("list")
		await settle()
		expect(panel.cards.get_global_rect().end.x<=shell.size.x+1,"roster fits "+str(dims))
		panel.open_detail("nera")
		panel.switch_detail("gear")
		await settle()
		expect(panel.details.get_global_rect().end.x<=shell.size.x+1,"equipment fits "+str(dims))
		panel.navigate("formation")
		board=panel.board
	shell._back()
	await settle()
	expect(main.guild_screen==null and main.harbor.visible,"back to main lobby")
	main.free()
	await settle()
	var solo=TestProfile.new(folder.path_join("solo.save"))
	solo.create_profile("Solo","Priest","Nữ")
	solo.data.recruits.clear()
	solo.migrate()
	expect(solo.crew.sorted_ids({})==["player"] and solo.party().size()==1,"empty roster playable")

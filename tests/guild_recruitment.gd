extends SceneTree

const Profile = preload("res://game/progress.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const Battle = preload("res://game/battle.gd")
const Jobs = preload("res://game/jobs.gd")

var checks := 0
var failures := 0
var folder: String
var profile
var guild

func expect(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)

func _initialize() -> void:
	run.call_deferred()

func apply_order(ids: Array) -> Dictionary:
	var reserved: Dictionary = guild.reserve(ids.size())
	expect(reserved.ok,"reserve %d" % ids.size())
	if not reserved.ok: return {}
	var receipt := {"id":reserved.order.id,"heroes":ids,"pity":0}
	var result: Dictionary = guild.resolve(receipt)
	expect(result.ok, "apply receipt")
	expect(not guild.resolve(receipt).ok, "cannot replay settled receipt")
	return result

func run() -> void:
	folder = OS.get_temp_dir().path_join("tinhhai-guild-"+Crypto.new().generate_random_bytes(6).hex_encode())
	DirAccess.make_dir_recursive_absolute(folder)
	profile = Profile.new(folder.path_join("profile.save"))
	profile.create_profile("Kiểm thử","Swordsman","Nam")
	guild = profile.guild
	var legacy := profile.data.duplicate(true) as Dictionary
	legacy.erase("guild")
	legacy.erase("formations")
	legacy.formation=[0,1]
	for hero in legacy.recruits:
		for key in ["guild_id","quality","evolution"]: hero.erase(key)
	legacy.recruits[0].level = 7
	profile.data = legacy
	profile.save_profile()
	expect(profile.load_profile(),"load old save")
	expect(profile.party().size()==3 and profile.data.recruits[0].level==7 and guild.roster_index("lyra")==0,"legacy identity and formation")
	expect(guild.state().tickets==10 and guild.state().history.is_empty(),"starting inventory")
	guild.state().tickets = 0
	expect(not guild.reserve(1).ok and not guild.reserve(10).ok, "insufficient tickets")
	expect(not guild.exchange().ok,"insufficient gold")
	profile.data.gold = int(Catalog.rules.ticket_gold)
	expect(guild.exchange().ok and profile.data.gold==0 and guild.state().tickets==1,"ticket exchange")
	profile.data.gold=9*int(Catalog.rules.ticket_gold)
	expect(not guild.exchange("standard",11).ok and guild.balance("standard")==1,"reject invalid top up")
	expect(guild.exchange("standard",9).ok and guild.balance("standard")==10 and profile.data.gold==0,"buy missing tickets together")
	guild.state().tickets=1
	var pending: Dictionary = guild.reserve(1).order
	expect(not guild.reserve(1).ok and not guild.exchange().ok, "double press blocked")
	var reload = Profile.new(profile.save_path)
	expect(reload.load_profile() and reload.guild.state().pending.id==pending.id,"unfinished order persisted")
	profile = reload
	guild = profile.guild
	expect(guild.reserve(10).order==pending,"resume original order")
	expect(not guild.resolve({"id":pending.id,"heroes":["unknown"],"pity":1}).ok and guild.state().tickets==1,"invalid receipt preserves ticket")
	guild.reserve(1)
	var first: Dictionary = guild.resolve({"id":pending.id,"heroes":["nera"],"pity":1})
	expect(first.ok and first.results[0]["new"] and guild.roster_index("nera")==2,"new recruit in roster")
	expect(guild.state().tickets==0 and profile.party().size()==3,"one ticket and saved formation unchanged")
	guild.state().tickets = 15
	var ten := apply_order(["torren","torren","torren","sable","sable","orin","orin","lyra","lam-vu","lam-vu"])
	expect(ten.results.size()==10 and ten.results[0]["new"] and not ten.results[1]["new"],"same batch duplicates")
	for pair in [["torren",40],["sable",20],["orin",60],["lyra",60],["lam-vu",80]]:
		expect(guild.state().fragments[pair[0]]==pair[1],"shards "+pair[0])
	expect(guild.state().tickets==5 and profile.party().size()==3 and "torren" not in profile.formations.active(),"saved formation unaffected by x10")
	for pair in [[1,20],[2,40],[3,60],[4,80],[5,80],[15,80]]:
		expect(Catalog.fragments_for(pair[0])==pair[1],"duplicate formula")
	for pair in [["F",1],["E",1],["D",1],["C",1],["B",3],["A",3],["S",4],["SS",4],["SSS",4]]:
		expect(Catalog.initial(pair[0])==pair[1],"native rank "+pair[0])
	var hero: Dictionary = profile.data.recruits[guild.roster_index("torren")]
	expect(not guild.upgrade("nera").ok and guild.state().fragments.torren==40,"shards cannot cross characters")
	guild.state().fragments.torren=1500
	var remainder := 1500
	for current in range(1,15):
		var cost := int([20,40,60][current-1]) if current<=3 else 80
		var stats := Catalog.stats(hero)
		remainder -= cost
		expect(guild.upgrade("torren").ok and hero.evolution==current+1 and guild.state().fragments.torren==remainder,"upgrade step %d" % current)
		expect(Catalog.stats(hero).hp>stats.hp and Catalog.stats(hero).atk>stats.atk and hero.quality=="F","stats step %d" % current)
		if current==5: expect(Catalog.evolution(hero.evolution)=="1 Trăng","moon threshold")
		if current==10: expect(Catalog.evolution(hero.evolution)=="1 Mặt Trời","sun threshold")
	expect(not guild.upgrade("torren").ok and hero.evolution==15,"max cap")
	apply_order(["torren"])
	expect(guild.state().fragments.torren==remainder+20,"surplus at max uses drawn level")
	var slots:Array=profile.formations.active().duplicate()
	profile.formations.place(slots,"torren")
	expect(profile.formations.save("1",slots,true).ok,"add recruited hero to saved lineup")
	var battle := Battle.new()
	battle.begin(profile.party(),1,false)
	var actor: Dictionary = battle.allies.filter(func(member): return member.character_id=="torren")[0]
	expect(is_equal_approx(actor.max_hp,Catalog.stats(hero).hp) and is_equal_approx(actor.atk,Catalog.stats(hero).atk),"battle consumes evolved stats")
	battle.free()
	var saved: Dictionary = profile.data.duplicate(true)
	expect(profile.load_profile() and profile.data.guild==saved.guild and profile.data.recruits==saved.recruits and profile.data.formations==saved.formations,"full save round trip")
	if "--online" in OS.get_cmdline_user_args():
		await play_interface()
	print("GUILD_CHECKS ",checks," FAILURES ",failures)
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	quit(1 if failures else 0)

func settle() -> void:
	for i in 5: await process_frame

func capture(label: String) -> void:
	if "--frames" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-guild-"+label+".png"))

func play_interface() -> void:
	var main = preload("res://game/main.tscn").instantiate()
	main.profile = Profile.new(folder.path_join("ui.save"))
	main.profile.create_profile("UI","Mage","Nữ")
	root.add_child(main)
	main._open_guild()
	var ui = main.guild_screen
	await settle()
	for i in 200:
		if not ui.loading_rates: break
		await create_timer(.03).timeout
	expect(ui.policy.has("rates"), "live config")
	if ui.policy.is_empty(): main.free(); return
	var before: int = main.profile.guild.state().tickets
	root.size = Vector2i(1180,740)
	await settle()
	await capture("hall")
	ui._show("rates")
	expect(ui.current_odds().rankRates.size()==3 and ui.body.get_child_count()>=6, "rank rates displayed")
	var floor_data := ui.next_guarantee(ui.current_odds(),{"D":9}) as Dictionary
	expect(floor_data.get("rank")=="D" and floor_data.get("rankRates",{}).get("D")==1.0,"server-supplied guaranteed next roll")
	ui._show("roster")
	expect(ui.card_grid.get_child_count()==12, "roster cards")
	ui._show("home")
	var api := OS.get_environment("TINH_HAI_GUILD_API")
	OS.set_environment("TINH_HAI_GUILD_API","http://127.0.0.1:1/api/v1")
	await ui._summon(10)
	if api.is_empty(): OS.unset_environment("TINH_HAI_GUILD_API")
	else: OS.set_environment("TINH_HAI_GUILD_API",api)
	expect(main.profile.guild.state().tickets==before and not main.profile.guild.state().pending.is_empty() and ui.message.visible, "offline order keeps funds and offers retry")
	ui._summon(10)
	ui._summon(10)
	expect(ui.waiting, "UI locks repeated click during network request")
	for i in 200:
		if not ui.waiting: break
		await create_timer(.03).timeout
	expect(ui.view_name=="results" and ui.results.size()==10 and ui.card_grid.columns==5, "real HTTP x10 desktop grid")
	if ui.view_name!="results": printerr(ui.message.text); main.free(); return
	expect(ui.repeat_button.disabled, "repeat blocked during reveal")
	ui._finish_reveal()
	expect(not ui.repeat_button.disabled and not ui.skip_button.visible, "skip unlocks repeat")
	await settle()
	await capture("ten")
	for dims in [Vector2i(390,844),Vector2i(320,568),Vector2i(844,390)]:
		root.size = dims
		await settle()
		var last: Rect2 = ui.card_controls.back().get_global_rect()
		expect(last.end.x<=ui.size.x+1 and ui.footer.get_global_rect().end.y<=ui.size.y+1,"grid bounds "+str(dims))
		expect(ui.size.x>=800 or ui.card_grid.columns<=2,"mobile columns "+str(dims))
		if dims.x==390: await capture("mobile")
	expect(ui.results.any(func(pick): return pick.rank=="D"),"first 10 starter rolls include a D")
	expect(main.profile.guild.state().tickets==before-10 and main.profile.guild.state().history.size()==1, "one debit for rapid clicks")
	ui._summon(10)
	expect(not ui.waiting and ui.message.visible, "insufficient tickets notice")
	ui._back()
	ui._show("history")
	ui._review(main.profile.guild.state().history[0])
	expect(ui.view_name=="results" and ui.history_batch, "view saved batch")
	ui._back()
	ui._back()
	main.profile.data.gold = int(Catalog.rules.ticket_gold)
	ui._exchange()
	await ui._summon(1)
	expect(ui.view_name=="results" and ui.card_controls.size()==1 and not is_instance_valid(ui.card_grid), "single draw centered")
	ui._finish_reveal()
	ui._back()
	ui._back()
	await settle()
	main._open_guild("kael")
	ui = main.guild_screen
	expect(ui.view_name=="crew" and ui.crew_panel.view=="detail","open from party")
	main.profile.guild.state().fragments.kael = 20
	ui.crew_panel.evolve(1)
	expect(main.profile.data.recruits[main.profile.guild.roster_index("kael")].evolution==2 and main.profile.guild.state().fragments.kael==0,"upgrade via detail")
	await create_timer(.3).timeout
	ui.crew_panel.evolve(2)
	expect(ui.message.text.contains("Chưa đủ"),"insufficient fragments UI")
	ui._back()
	await settle()
	expect(main.guild_screen==null and main.harbor.visible and main.current_tab=="harbor","return to party")
	main.profile.data.hero.tier=4
	main.profile.data.hero.branch=0
	main.profile.data.gold=3000
	main._open_guild()
	ui=main.guild_screen
	for i in 200:
		if not ui.loading_rates: break
		await create_timer(.03).timeout
	expect(ui.policy.get("tier",0)==4,"account banner preview for job tier")
	for key in ["job","premium"]:
		ui.select_banner(key)
		if key=="job": ui.chosen_job="knight"
		var ticket:String=ui.item_id()
		var gold_before:int=main.profile.data.gold
		expect(main.profile.guild.balance(ticket)==0,"new currency starts empty")
		await ui._summon(1)
		expect(ui.view_name=="home" and main.profile.data.gold==gold_before,"insufficient specialized ticket")
		ui._exchange()
		expect(main.profile.guild.balance(ticket)==1 and main.profile.data.gold==gold_before-int(Catalog.rules.recruitment.items[ticket].gold),"purchase correct currency")
		await ui._summon(1)
		expect(ui.view_name=="results" and main.profile.guild.balance(ticket)==0,"settle banner "+key)
		if ui.view_name!="results": break
		var entry:Dictionary=main.profile.guild.state().history.back()
		expect(entry.banner==key and entry.results[0].has("pity_triggered") and main.profile.guild.state().pity_pools.has(key),"history and persisted pity group")
		if key=="job": expect(entry.results[0].job_id=="knight","requested recruitment job")
		else: expect(entry.results[0].rank not in ["F","E","D"],"premium rank floor")
		ui._finish_reveal()
		ui._back()
	ui._back()
	await settle()
	main.free()
	await create_timer(.35).timeout
	await settle()

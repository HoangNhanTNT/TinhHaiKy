extends SceneTree

const Profile = preload("res://game/progress.gd")
const Art = preload("res://game/party/sanctum_art.gd")
const Catalog = preload("res://game/guild/catalog.gd")
var failures := 0
var checks := 0

class TrialProfile extends Profile:
	var reject_save := false
	func save_profile() -> Error:
		return ERR_FILE_CANT_WRITE if reject_save else super.save_profile()

func check(ok: bool, description: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 5: await process_frame

func run() -> void:
	var path:=OS.get_temp_dir().path_join("thk-sanctum-%d.save" % Time.get_ticks_usec())
	var p:=TrialProfile.new(path)
	check(p.create_profile("Người Giữ Ấn","Mage","Nữ")==OK,"profile")
	var h:Dictionary=p.crew.hero("lyra")
	var forge=p.reliquary
	check(not p.data.has("gem_bag") and not h.has("relic_level"),"legacy schema unchanged on read")
	check(not forge.change("lyra","craft","ruby",1).ok,"insufficient materials")
	p.data.materials=180
	p.data.hero.level=8
	p.data.gear.append(p.crew.gear_copy("Hộ phù tro"))
	check(p.crew.equip("lyra",p.data.gear[0].id).ok,"equip")
	var initial_power:=Catalog.power(h)
	for i in 3: check(forge.change("lyra","craft","ruby",1).ok,"craft")
	check(forge.change("lyra","merge","ruby",1).ok and forge.count("ruby",2)==1,"merge")
	check(not forge.change("lyra","merge","ruby",1).ok,"invalid merge")
	check(forge.change("lyra","craft","amber",1).ok,"craft amber")
	check(forge.change("lyra","auto","ruby",1).ok and forge.socket(h,"ruby")==2,"auto socket")
	check(not forge.change("lyra","auto","ruby",1).ok,"duplicate auto")
	check(forge.change("lyra","remove","ruby",2).ok and forge.count("ruby",2)==1,"remove")
	check(forge.change("lyra","set","ruby",2).ok,"set")
	check(forge.change("lyra","relic","",0).ok and not forge.change("lyra","relic","",0).ok,"relic once")
	check(Catalog.power(h)==initial_power,"unchanged combat budget")
	var drop:=p.clear_stage(["lyra","lyra"])
	check(drop.xp==52 and drop.gold==33 and drop.materials==6,"campaign bonuses once")
	p.reject_save=true
	var before:=p.data.duplicate(true)
	check(not forge.change("lyra","relic","",1).ok and p.data==before,"atomic rollback")
	p.reject_save=false
	check(p.load_profile() and forge.socket(p.crew.hero("lyra"),"ruby")==2,"reload")
	var locked:=p.crew.sorted_ids({"ownership":2,"role":Catalog.all().torren.combat_role})
	check("torren" in locked and "lyra" not in locked,"unowned role filter")
	# Use an established party to exercise two card rows and six occupied stage slots.
	var recruited:=["nera","torren","sable","orin","lam-vu","ha-san","hai-tran","nera","torren","orin"]
	p.data.guild.tickets+=recruited.size()
	var order:=p.guild.reserve(recruited.size())
	check(order.ok,"reserve demo recruits")
	if not order.ok:
		quit(1)
		return
	check(p.guild.resolve({"id":order.order.id,"heroes":recruited,"pity":0}).ok,"receive demo recruits")
	check(p.formations.save("1",p.formations.suggested(),true).ok,"active full party")
	var main=preload("res://game/main.tscn").instantiate()
	main.profile=p
	root.add_child(main)
	main._open_guild("lyra","list")
	var desk=main.guild_screen.crew_panel
	var detail=desk.details
	var figure=detail.figure
	var micros:=0
	for dims in [Vector2i(1920,1080),Vector2i(844,390),Vector2i(667,375),Vector2i(390,844)]:
		root.size=dims
		await settle()
		for tab in detail.TABS:
			var start:=Time.get_ticks_usec()
			detail.rail.get_node(tab).pressed.emit()
			micros+=Time.get_ticks_usec()-start
			await settle()
			check(detail==desk.details and figure==desk.details.figure,"persistent "+tab)
			check(desk.tab==tab and detail.body.get_child_count()>1,"real tab "+tab)
			check(detail.get_global_rect().end.x <= root.get_visible_rect().end.x+1,"width "+tab+str(dims))
			check(detail.sheet.size.x >= 128,"panel usable "+tab)
			if dims.x==844 and tab=="gems" and "--frames" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.forge/sanctum-mobile.png")
	desk.navigate("list")
	await settle()
	if "--frames" in OS.get_cmdline_user_args():
		root.size=Vector2i(1000,550)
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.forge/sanctum-roster.png")
	root.size=Vector2i(844,390)
	desk.navigate("formation")
	await settle()
	check(desk.board.stage_rows[0].columns==6,"six lateral deployment slots")
	check(desk.board.power_label.size.y<64 and desk.board.power_label.size.x>40,"power bar stays on one line")
	check(desk.board.bench.get_global_rect().position.y<root.get_visible_rect().end.y,"substitution cards visible")
	check(desk.board.draft.count("")==0,"six occupied positions")
	if "--frames" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.forge/sanctum-formation.png")
	main.queue_free()
	await settle()
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("SANCTUM checks=",checks," failures=",failures," mean_tab_build_us=",micros/32)
	quit(1 if failures else 0)

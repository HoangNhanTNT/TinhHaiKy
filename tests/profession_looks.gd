extends SceneTree

const Looks = preload("res://game/party/profession_art.gd")
const Jobs = preload("res://game/jobs.gd")
const Profile = preload("res://game/progress.gd")

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 6: await process_frame

func run() -> void:
	var crests := {}
	var models := {}
	for base in Jobs.JOBS:
		for tier in range(1,5):
			for branch in (1 if tier==1 else 2):
				var hero:=Jobs.create_hero("Test",base,"Nam")
				hero.tier=tier
				hero.branch=-1 if tier==1 else branch
				var title:=Jobs.title(hero)
				var seal:AtlasTexture=Looks.crest(hero)
				check(seal.region.has_area() and not crests.has(seal.region),"crest "+title)
				crests[seal.region]=title
				for gender in ["Nam","Nữ"]:
					hero.gender=gender
					var model:=Looks.full(hero)
					check(model!=null and not models.has(model),"unique model "+title+" "+gender)
					models[model]=true
					check(Looks.portrait(hero)!=null,"portrait "+title)
	check(crests.size()==42 and models.size()==84,"42 professions, 84 appearances")
	var path:=OS.get_temp_dir().path_join("hac-an-looks-%d.save" % Time.get_ticks_usec())
	var profile:=Profile.new(path)
	check(profile.create_profile("Lạc Ấn","Mage","Nữ")==OK,"create test profile")
	profile.data.hero.level=20
	profile.save_profile()
	var main=preload("res://game/main.tscn").instantiate()
	main.profile=profile
	root.add_child(main)
	main._open_guild("player","jobs")
	var desk=main.guild_screen.crew_panel
	var detail=desk.details
	root.size=Vector2i(844,390)
	await settle()
	var before=detail.figure.texture
	for tier in [2,3,4]:
		check(profile.promote(1),"promote to tier %d" % tier)
		await settle()
		var current:=Looks.full(profile.data.hero)
		check(current!=before and detail.figure.texture==current,"open profile refresh")
		check(detail.class_seal.texture==Looks.crest(profile.data.hero),"emblem refresh")
		check(main.harbor.crew[0].texture==current and main.hud_face.texture==Looks.portrait(profile.data.hero),"hub and HUD refresh")
		check(main.battle.allies[0].sheet==current and main.battle.allies[0].still,"live battle refresh")
		before=current
	for tab in ["jobs","level","overview"]:
		desk.switch_detail(tab)
		await settle()
		if tab=="level":
			var slots:=0
			for pic in detail.body.find_children("*","TextureRect",true,false):
				if pic.accessibility_name in profile.MAPS.chapters[0].items and pic.texture!=null: slots+=1
			check(slots==6,"six illustrated recipe slots")
		elif tab=="overview":
			var cells:=0
			for label in detail.body.find_children("*","Label",true,false):
				if label.has_meta("table_cell"): cells+=1
			check(cells>=25,"attribute table cells")
		if "--frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("hac-an-preview-"+tab+".png"))
	var restored:=Profile.new(path)
	check(restored.load_profile() and Looks.full(restored.data.hero)==before,"persisted profession appearance")
	main.queue_free()
	await settle()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("PROFESSION LOOKS: ",crests.size()," crests, ",models.size()," models, failures=",failures)
	quit(1 if failures else 0)

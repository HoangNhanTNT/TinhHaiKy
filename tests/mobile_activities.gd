extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main=preload("res://game/main.tscn").instantiate()
	var path:=OS.get_temp_dir().path_join("thk-activity-%d.save" % Time.get_ticks_usec())
	main.profile=preload("res://game/progress.gd").new(path)
	main.profile.create_profile("Test","Mage","Nữ")
	root.size=Vector2i(390,844)
	root.add_child(main)
	for i in 6: await process_frame
	main._open_activities()
	for i in 5: await process_frame
	assert(main.page.size.x<=root.get_visible_rect().size.x)
	main._challenge("tower",1)
	assert(main.battle.active and main.activity_kind=="tower")
	main.battle._finish(false)
	assert(main.profile.data.get("tower_cleared",0)==0)
	main._challenge("tower",1)
	main.battle._finish(true)
	assert(main.profile.data.tower_cleared==1 and main.profile.activity_reward("tower",1).is_empty())
	for n in range(2,501): assert(not main.profile.activity_reward("tower",n).is_empty())
	assert(not main.profile.activity_allowed("tower",501))
	for k in ["archive","forge","vault"]:
		main._challenge(k,10)
		assert(main.battle.enemies[0].enemy_kind=="boss")
		main.battle._finish(true)
	assert(main.profile.use_activity_book("exp_books") and main.profile.use_activity_book("rank_books"))
	for day in range(7):
		var team:Array=main.profile.daily_team(day)
		assert(not team.is_empty())
		for member in team:
			if day in [1,4]: assert(member.gender=="Nữ")
			if day in [2,5]: assert(member.job=="Fighter")
			if day in [3,6]: assert(member.job in ["Mage","Priest"])
		if day==0: assert(team.size()==main.profile.party().size())
	assert(not main.profile.activity_allowed("elite",1))
	main.profile.clear_stage()
	var prof=main.profile
	assert(prof.activity_reward("elite",1).drop==prof.map_item("elite",1))
	assert(not prof.grade_up("kael",0).ok)
	var energy:int=prof.data.stamina
	assert(prof.activity_reward("normal",1).drop==prof.map_item("normal",1))
	assert(prof.data.stamina==energy-3)
	for i in 18: assert(not prof.activity_reward("normal",1).is_empty())
	assert(prof.map_left("normal",1)==0 and prof.activity_reward("normal",1).is_empty())
	prof.data.map_day-=1
	assert(prof.map_left("normal",1)==20)
	prof.data.stamina=0
	assert(prof.activity_reward("shrine",1).is_empty())
	prof.data.stamina_at-=1500
	assert(prof.activity_reward("shrine",1).drop==prof.map_item("shrine",1))
	assert(prof.data.stamina==0)
	var unique:={}
	for grade in 22:
		for item in prof.MAPS.chapters[grade].items:
			assert(not unique.has(item))
			unique[item]=true
			prof.data.grade_bag[item]=1
		assert(prof.grade_up("kael",grade).ok)
		for item in prof.MAPS.chapters[grade].items: assert(prof.data.grade_bag[item]==0)
	assert(unique.size()==132 and not prof.grade_up("kael",22).ok)
	assert(main.profile.load_profile() and main.profile.crew.hero("kael").color_grade==22)
	assert(main.profile.load_profile() and main.profile.data.tower_cleared==500)
	print("ACTIVITIES PASS")
	main.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	quit()

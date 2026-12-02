extends SceneTree

const Profile = preload("res://game/progress.gd")

func _initialize() -> void:
	call_deferred("run")

func verify_profile(path: String) -> bool:
	var source := ConfigFile.new()
	assert(source.load(path) == OK)
	var before: Dictionary = source.get_value("game","profile")
	var profile := Profile.new(path)
	assert(profile.load_profile())
	for field in ["formations","active_formation","stage","best_stage","tower_cleared","voyage_cleared","voyage_elite_cleared","gold","xp","stamina","last_seen"]:
		if before.has(field): assert(profile.data[field] == before[field],field)
	for key in before.hero: assert(profile.data.hero[key] == before.hero[key],str(key))
	assert(profile.data.recruits.size() == before.recruits.size())
	for i in before.recruits.size():
		for key in before.recruits[i]:
			assert(profile.data.recruits[i][key] == before.recruits[i][key],str(key))
	if before.has("guild") and before.guild.has("profile_id"): assert(profile.data.guild.profile_id == before.guild.profile_id)
	assert(profile.data.gear.size() == before.gear.size())
	for i in before.gear.size():
		if before.gear[i] is Dictionary:
			assert(profile.data.gear[i].id == before.gear[i].id)
			assert(profile.data.gear[i].name == Profile.LEGACY_GEAR.get(before.gear[i].name,before.gear[i].name))
	var expected: Dictionary = before.get("grade_bag",{}).duplicate()
	for chapter in profile.MAPS.chapters:
		for i in chapter.get("legacy_items",[]).size():
			var old: String = chapter.legacy_items[i]
			if expected.has(old):
				var renamed: String = chapter.items[i]
				expected[renamed] = expected.get(renamed,0) + expected[old]
				expected.erase(old)
	assert(profile.data.grade_bag == expected)
	profile.migrate()
	assert(profile.data.grade_bag == expected)
	print("PROFILE VERIFIED: party=",profile.party().size()," stage=",profile.data.stage," highest=",profile.data.best_stage)

	return true

func run() -> void:
	var folder := OS.get_temp_dir().path_join("dungeon-upgrade-"+str(Time.get_ticks_usec()))
	var old_dir := folder.path_join("Tinh Hải Ký")
	assert(DirAccess.make_dir_recursive_absolute(old_dir) == OK)
	var old_path := old_dir.path_join("tinh_hai_ky.save")
	var current := folder.path_join("Hắc Ấn Mê Cung/tinh_hai_ky.save")
	var source := Profile.new(old_path)
	assert(source.create_profile("Test","Swordsman","Nam") == OK)
	source.data.grade_bag = {"Mảnh Ốc Trắng":6,"Mảnh Đá Trắng":2}
	source.data.gear = [{"id":"old-item","name":"Bùa hải đăng"}]
	source.data.hero.accessory_id = "old-item"
	source.data.stage = 11
	source.data.best_stage = 10
	assert(source.save_profile() == OK)
	assert(Profile.resolve_desktop_save(current) == old_path)
	assert(verify_profile(old_path))
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(old_path+suffix): DirAccess.remove_absolute(old_path+suffix)
	DirAccess.remove_absolute(old_dir)
	DirAccess.remove_absolute(folder)
	if "--active-profile" in OS.get_cmdline_user_args():
		var active := Profile.new()
		assert(verify_profile(active.save_path))
	print("DUNGEON UPGRADE PASS")
	quit()

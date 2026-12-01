extends RefCounted

const Jobs = preload("res://game/jobs.gd")
const SAVE := "user://tinh_hai_ky.save"
const AFK_CAP := 8 * 3600
const GuildRecruitment = preload("res://game/guild/recruitment.gd")
const START_RECRUITS := 2
const GEAR := ["Hộ phù san hô", "Nhẫn tinh thạch", "Tinh bàn bạc", "Bùa hải đăng"]

var data: Dictionary = {}

var save_path: String
const Crew = preload("res://game/party/crew.gd")
const Formations = preload("res://game/party/formations.gd")
var crew: Crew
var formations: Formations
var guild: GuildRecruitment

func _init(path: String = SAVE) -> void:
	save_path = path
	guild = GuildRecruitment.new(self)
	crew = Crew.new(self)
	formations = Formations.new(self)
	guild.changed.connect(crew.changed.emit)

func load_profile() -> bool:
	for path in [save_path, save_path + ".tmp", save_path + ".bak"]:
		var config := ConfigFile.new()
		if config.load(path) != OK:
			continue
		var profile: Variant = config.get_value("game", "profile", null)
		if profile is Dictionary and profile.has("hero"):
			data = profile
			migrate()
			return true
	return false

func create_profile(hero_name: String, job: String, gender: String) -> void:
	var recruits: Array = []
	for index in START_RECRUITS:
		var source: Dictionary = Jobs.COMPANIONS[index]
		recruits.append(Jobs.create_hero(source["name"], source["job"], source["gender"]))
	data = {
		"hero": Jobs.create_hero(hero_name, job, gender), "xp": 0, "gold": 60,
		"materials": 0, "gear": [], "equipped": "", "stage": 1, "best_stage": 0,
		"recruits": recruits, "formation": [0, 1], "auto_skill": true, "speed": 1,
		"last_seen": now(),
	}
	migrate()
	data.hero.acquired_at=now()
	for starter in data.recruits: starter.acquired_at=data.hero.acquired_at
	save_profile()

func migrate() -> void:
	guild.migrate(data)
	crew.migrate(data)
	formations.migrate(data)

func save_profile() -> Error:
	if data.is_empty():
		return OK
	var config := ConfigFile.new()
	var snapshot := data.duplicate(true)
	snapshot["last_seen"] = now()
	config.set_value("game", "profile", snapshot)
	var result := config.save(save_path + ".tmp")
	if result != OK:
		return result
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(save_path + ".bak"):
			result = DirAccess.remove_absolute(save_path + ".bak")
			if result != OK:
				return result
		result = DirAccess.rename_absolute(save_path, save_path + ".bak")
		if result != OK:
			return result
	result = DirAccess.rename_absolute(save_path + ".tmp", save_path)
	if result == OK:
		data.last_seen=snapshot.last_seen
	elif FileAccess.file_exists(save_path + ".bak") and not FileAccess.file_exists(save_path):
		DirAccess.rename_absolute(save_path + ".bak",save_path)
	return result

func claim_offline() -> Dictionary:
	var elapsed := clampi(now() - int(data["last_seen"]), 0, AFK_CAP)
	if elapsed < 60:
		return {}
	var minutes := elapsed / 60.0
	var cleared: int = data["best_stage"]
	var gear: Array = []
	if minutes >= 10.0 and randf() < minf(0.8, minutes / 360.0):
		gear.append(GEAR.pick_random())
	var reward := {
		"seconds": elapsed, "xp": floori(minutes * (2.0 + cleared * 0.45)),
		"gold": floori(minutes * (3.0 + cleared * 0.65)),
		"materials": floori(minutes * (1.0 + cleared * 0.12)), "gear": gear,
	}
	var previous := data.duplicate(true)
	grant(reward,formations.active())
	if save_profile() != OK:
		data = previous
		return {}
	crew.changed.emit()
	return reward

func clear_stage(participants: Array = []) -> Dictionary:
	var stage: int = data["stage"]
	var reward := {
		"xp": 42 + 8 * stage, "gold": 28 + 4 * stage, "materials": 4 + stage,
		"gear": [GEAR[(stage / 3 - 1) % GEAR.size()]] if stage % 3 == 0 else [],
	}
	var before := data.duplicate(true)
	grant(reward,participants)
	data["best_stage"] = maxi(data["best_stage"], stage)
	data["stage"] += 1
	return reward if crew.commit(before).ok else {}

func farm_stage(stage: int, participants: Array = []) -> Dictionary:
	var reward := {"xp": 18 + 4 * stage, "gold": 14 + 2 * stage, "materials": 2 + stage / 2, "gear": []}
	var before := data.duplicate(true)
	grant(reward,participants)
	return reward if crew.commit(before).ok else {}

func grant(reward: Dictionary, participants: Array = []) -> void:
	data["gold"] += reward["gold"]
	data["materials"] += reward["materials"]
	for name in reward.gear: data.gear.append(crew.gear_copy(name))
	data["xp"] += reward["xp"]
	while data["xp"] >= xp_goal():
		data["xp"] -= xp_goal()
		data["hero"]["level"] += 1
	crew.reward_exp(reward.xp,participants)

func xp_goal() -> int:
	return Crew.exp_goal(data.hero.level)

func promote(branch: int) -> bool:
	var hero: Dictionary = data["hero"]
	var tier: int = hero["tier"]
	if tier >= 4 or hero["level"] < Jobs.PROMOTION_LEVELS[tier - 1]:
		return false
	if tier == 1:
		if branch < 0 or branch > 1:
			return false
		hero["branch"] = branch
	hero["tier"] += 1
	save_profile()
	return true

func party() -> Array:
	return formations.snapshot()

static func now() -> int:
	return int(Time.get_unix_time_from_system())

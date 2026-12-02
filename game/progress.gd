extends RefCounted

const Routes = preload("res://game/sea_routes.gd")
const Jobs = preload("res://game/jobs.gd")
const SAVE := "user://tinh_hai_ky.save"
const AFK_CAP := 8 * 3600
const GuildRecruitment = preload("res://game/guild/recruitment.gd")
const START_RECRUITS := 2
const LEGACY_GEAR := {"Hộ phù san hô":"Hộ phù tro", "Bùa hải đăng":"Bùa đèn mộ"}
const GEAR := ["Hộ phù tro", "Nhẫn tinh thạch", "Tinh bàn bạc", "Bùa đèn mộ"]

var data: Dictionary = {}

var save_path: String
const Crew = preload("res://game/party/crew.gd")
const Formations = preload("res://game/party/formations.gd")
var crew: Crew
var formations: Formations
var mastery := preload("res://game/party/mastery.gd").new(self)
var reliquary := preload("res://game/party/reliquary.gd").new(self)
var guild: GuildRecruitment

func _init(path: String = SAVE) -> void:
	save_path = path
	if path == SAVE and OS.get_name() in ["Windows","Linux","macOS","FreeBSD","OpenBSD","NetBSD","BSD"]:
		save_path = resolve_desktop_save(ProjectSettings.globalize_path(path))
	guild = GuildRecruitment.new(self)
	crew = Crew.new(self)
	formations = Formations.new(self)
	guild.changed.connect(crew.changed.emit)

# Follow the original on-disk profile after changing the Godot application name.
static func resolve_desktop_save(current: String) -> String:
	var legacy := current.get_base_dir().get_base_dir().path_join("Tinh Hải Ký").path_join(current.get_file())
	for location in [current, legacy]:
		for suffix in ["", ".tmp", ".bak"]:
			if FileAccess.file_exists(location + suffix):
				return location
	return current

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

func create_profile(hero_name: String, job: String, gender: String) -> Error:
	var previous := data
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
	var result := save_profile()
	if result != OK: data = previous
	return result

func migrate() -> void:
	data.hero.get_or_add("adventure_rank", data.get("adventure_rank", data.hero.get("quality", "F")))
	data.get_or_add("grade_bag",{})
	data.get_or_add("stamina",MAPS.stamina_cap)
	data.get_or_add("stamina_at",now())
	guild.migrate(data)
	crew.migrate(data)
	# Apply display-name changes after legacy equipment has been linked by its old name.
	for item in data.gear:
		item.name = LEGACY_GEAR.get(item.name,item.name)
	for chapter in MAPS.chapters:
		var previous_names: Array = chapter.get("legacy_items",[])
		for i in previous_names.size():
			var old: String = previous_names[i]
			if data.grade_bag.has(old):
				var renamed: String = chapter.items[i]
				data.grade_bag[renamed] = int(data.grade_bag.get(renamed,0)) + int(data.grade_bag[old])
				data.grade_bag.erase(old)
	guild.trim_history(data.guild)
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

func _offline_loot(elapsed:int) -> Dictionary:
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
	return reward

# Capture only time spent away. Online autosaves may move last_seen freely after this.
func store_offline() -> void:
	var chest:Dictionary=data.get("afk_chest",{})
	var room:=AFK_CAP-int(chest.get("seconds",0))
	var elapsed:=clampi(now()-int(data.last_seen),0,room)
	if elapsed<60: return
	var loot:=_offline_loot(elapsed)
	var before:=data.duplicate(true)
	for key in ["seconds","gold","xp","materials"]:
		chest[key]=int(chest.get(key,0))+int(loot[key])
	chest.get_or_add("gear",[]).append_array(loot.gear)
	data.afk_chest=chest
	if save_profile()!=OK: data=before

func claim_offline() -> Dictionary:
	var reward:Dictionary=data.get("afk_chest",{})
	if reward.is_empty(): return {}
	var previous:=data.duplicate(true)
	data.erase("afk_chest")
	grant(reward,formations.active())
	if save_profile()!=OK:
		data=previous
		return {}
	crew.changed.emit()
	return reward

func clear_stage(participants: Array = []) -> Dictionary:
	var stage: int = data["stage"]
	var reward := {
		"xp": 42 + 8 * stage, "gold": 28 + 4 * stage, "materials": 4 + stage,
		"gear": [GEAR[(stage / 3 - 1) % GEAR.size()]] if stage % 3 == 0 else [],
	}
	var before:=data.duplicate(true)
	if not spend_map("normal",stage): return {}
	award_drop("normal",stage,reward)
	reliquary.add_spoils(reward,participants)
	grant(reward,participants)
	data["best_stage"] = maxi(data["best_stage"], stage)
	data["stage"] += 1
	return reward if crew.commit(before).ok else {}

func farm_stage(stage: int, participants: Array = []) -> Dictionary:
	var reward := {"xp": 18 + 4 * stage, "gold": 14 + 2 * stage, "materials": 2 + stage / 2, "gear": []}
	var before:=data.duplicate(true)
	if not spend_map("normal",stage): return {}
	award_drop("normal",stage,reward)
	reliquary.add_spoils(reward,participants)
	grant(reward,participants)
	return reward if crew.commit(before).ok else {}

func grant(reward: Dictionary, participants: Array = []) -> void:
	data["grade_stones"]=data.get("grade_stones",0)+reward.get("grade_stones",0)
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
	var before := data.duplicate(true)
	if tier == 1:
		if branch < 0 or branch > 1:
			return false
		hero["branch"] = branch
	hero["tier"] += 1
	return crew.commit(before).ok

func party() -> Array:
	return formations.snapshot()

static func now() -> int:
	return int(Time.get_unix_time_from_system())

const TIER_UNLOCKS=[0,10,25,50,100,150,225,300,400,500]

func activity_allowed(kind:String,level:int) -> bool:
	var cleared:=int(data.get("tower_cleared",0))
	if kind in ["voyage", "voyage_elite"]:
		var route := Routes.encounter(kind, level)
		if route.is_empty(): return false
		var reached := int(data.get("voyage_cleared", 0))
		return level <= reached + 1 if kind == "voyage" else reached >= (int(route.chapter) + 1) * 2
	if kind=="normal": return level>=1 and level<=int(data.stage)
	if kind=="shrine": return level>=1 and level<=22 and int(data.best_stage)>=(level-1)*3+1
	if kind=="elite": return level>=1 and level<=44 and floori((level-1)/2.0)*3+(level-1)%2+1<=int(data.best_stage) and level<=int(data.get("elite_cleared",0))+1
	if kind=="tower": return level==cleared+1 and level<=500
	return kind in ["archive","forge","vault"] and level>=1 and level<=10 and cleared>=TIER_UNLOCKS[level-1]

func activity_loot(kind:String,level:int) -> Dictionary:
	if kind in ["normal","elite","shrine"]: return {}
	return {"gold":260*level if kind=="vault" else (50+6*level if kind=="tower" else 0),
		"exp_books":3+2*level if kind=="archive" else (1+floori(level/25.0) if kind=="tower" else 0),
		"rank_books":1+level if kind=="forge" else (2+floori(level/10.0) if kind=="tower" and level%10==0 else 0)}

func activity_reward(kind:String,level:int,participants:Array=[]) -> Dictionary:
	if not activity_allowed(kind,level): return {}
	if kind in ["voyage", "voyage_elite"]:
		var backup := data.duplicate(true)
		var quest := Routes.promotion_quest(data.hero)
		if not spend_map(kind, level): return {}
		var bonus := 2 if kind == "voyage_elite" else 1
		var spoils := {"gold":(14 + level * 2) * bonus, "xp":(18 + level * 4) * bonus, "materials":2 * bonus, "gear":[]}
		award_drop(kind, level, spoils)
		reliquary.add_spoils(spoils,participants)
		grant(spoils, participants)
		if kind == "voyage":
			data.voyage_cleared = maxi(int(data.get("voyage_cleared", 0)), level)
		else:
			data.get_or_add("voyage_boss_wins", {})[str(level)] = true
			if not quest.is_empty() and quest.eligible and quest.boss == level:
				data.voyage_promotion = quest.rank
		return spoils if crew.commit(backup).ok else {}
	if kind=="normal": return clear_stage(participants) if level==int(data.stage) else farm_stage(level,participants)
	var before:=data.duplicate(true)
	if not spend_map(kind,level): return {}
	var reward:=activity_loot(kind,level)
	for k in reward: data[k]=data.get(k,0)+reward[k]
	award_drop(kind,level,reward)
	if kind=="elite": data.elite_cleared=maxi(level,int(data.get("elite_cleared",0)))
	if kind=="tower": data.tower_cleared=level
	return reward if crew.commit(before).ok else {}

func claim_voyage_promotion() -> bool:
	var quest := Routes.promotion_quest(data.hero)
	if quest.is_empty() or not quest.eligible or data.get("voyage_promotion", "") != quest.rank: return false
	var before := data.duplicate(true)
	data.hero.adventure_rank = quest.rank
	data.erase("voyage_promotion")
	return crew.commit(before).ok

func use_activity_book(key:String) -> bool:
	if key not in ["exp_books","rank_books"] or data.get(key,0)<1: return false
	var before:=data.duplicate(true)
	data[key]-=1
	if key=="exp_books":
		grant({"xp":100,"gold":0,"materials":0,"gear":[]})
	else:
		var grade:=int(data.hero.get("training_grade",0))
		if grade>=20 or int(before[key])<grade+1:
			data[key]+=1
			return false
		data[key]-=grade
		data.hero.training_grade=grade+1
	return crew.commit(before).ok

const COLOR_GRADES=preload("res://data/party/color_grades.json")
const DAILY_LABEL=["Mọi tướng","Tướng nữ","Sát thương vật lý","Sát thương phép","Tướng nữ","Sát thương vật lý","Sát thương phép"]
func daily_day() -> int:
	return int(Time.get_datetime_dict_from_unix_time(now()+7*3600).weekday)

func daily_team(day:int) -> Array:
	var result:=[]
	for unit in party():
		var def:Dictionary=crew.Catalog.all().get(unit.get("guild_id",""),{})
		var damage:String=def.get("attack_type","phép" if unit.job in ["Mage","Priest"] else "vật lý")
		if day==0 or (day in [1,4] and unit.gender=="Nữ") or (day in [2,5] and damage=="vật lý") or (day in [3,6] and damage=="phép"):
			result.append(unit)
	return result

func grade_up(id:String,expected:int) -> Dictionary:
	var member:=crew.hero(id)
	if member.is_empty() or expected!=int(member.get("color_grade",0)) or expected<0 or expected>=COLOR_GRADES.data.size()-1:
		return {"ok":false,"message":"Bậc đồng đội đã thay đổi hoặc đạt tối đa."}
	if not has_recipe(expected): return {"ok":false,"message":"Chưa đủ nguyên liệu của bậc này."}
	var before:=data.duplicate(true)
	for item in MAPS.chapters[expected].items: data.grade_bag[item]-=1
	member.color_grade=expected+1
	return crew.commit(before)

const MAP_FILE=preload("res://data/party/grade_maps.json")
static var MAPS:Dictionary=MAP_FILE.data

func has_recipe(grade:int) -> bool:
	for item in MAPS.chapters[grade].items:
		if data.grade_bag.get(item,0)<1: return false
	return true

func refresh_energy() -> void:
	var t:=now()
	var ticks:=floori(float(maxi(0,t-int(data.stamina_at)))/MAPS.regen_seconds)
	data.stamina=mini(int(MAPS.stamina_cap),int(data.stamina)+ticks)
	if data.stamina==MAPS.stamina_cap: data.stamina_at=t
	else: data.stamina_at+=ticks*int(MAPS.regen_seconds)
	var day:=floori(float(t+7*3600)/86400)
	if day>int(data.get("map_day",-1)):
		data.map_day=day
		data.map_runs={}

func map_left(kind:String,level:int) -> int:
	refresh_energy()
	return int(MAPS.limits[kind])-int(data.map_runs.get("%s:%d"%[kind,level],0))

func map_ready(kind:String,level:int) -> bool:
	return kind=="tower" or (map_left(kind,level)>0 and data.stamina>=MAPS.cost[kind])

func spend_map(kind:String,level:int) -> bool:
	if kind=="tower": return true
	if not map_ready(kind,level): return false
	var key:="%s:%d"%[kind,level]
	data.stamina-=int(MAPS.cost[kind])
	data.map_runs[key]=int(data.map_runs.get(key,0))+1
	return true

func map_item(kind:String,level:int) -> String:
	var chapter:int
	var slot:int
	match kind:
		"voyage", "voyage_elite":
			var route := Routes.encounter(kind, level)
			if route.is_empty(): return ""
			chapter = route.chapter
			slot = int(route.stage.drop_slot)
		"normal": chapter=floori((level-1)/3.0); slot=(level-1)%3
		"elite": chapter=floori((level-1)/2.0); slot=3+(level-1)%2
		"shrine": chapter=level-1; slot=5
		_: return ""
	return MAPS.chapters[chapter].items[slot] if chapter>=0 and chapter<22 else ""

func award_drop(kind:String,level:int,reward:Dictionary) -> void:
	var item:=map_item(kind,level)
	if item!="":
		data.grade_bag[item]=int(data.grade_bag.get(item,0))+1
		reward.drop=item

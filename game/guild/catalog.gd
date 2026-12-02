extends RefCounted

const FILE := preload("res://data/guild/companions.json")
const JOBS = preload("res://game/jobs.gd")
static var rules: Dictionary = FILE.data
static var progression: Dictionary = preload("res://data/party/progression.json").data
static var entries: Dictionary = {}
static var portraits: Dictionary = {}

static func all() -> Dictionary:
	if entries.is_empty():
		for hero in rules.heroes:
			entries[hero.id] = hero
	return entries

static func initial(rank_name: String) -> int:
	return int(rules.ranks[rank_name][0])

static func tint(rank_name: String) -> Color:
	return Color(rules.ranks[rank_name][1])

static func cost(level: int) -> int:
	return int(rules.evolution_costs[level-1]) if level >= 1 and level <= rules.evolution_costs.size() else 0

static func evolution(level: int) -> String:
	var tier := clampi(level,1,15)-1
	return "%d %s" % [tier%5+1,["Sao","Trăng","Mặt Trời"][floori(tier/5.0)]]

static func badge(level: int) -> String:
	return "★" if level<=5 else ("☾" if level<=10 else "☀")

static func badge_color(level: int) -> Color:
	return Color("#f6d178") if level<=5 else (Color("#bfbbfc") if level<=10 else Color("#ffa94c"))

static func fragments_for(pulled_level: int) -> int:
	return mini(pulled_level*20,80)

static func portrait(id: String) -> Texture2D:
	if not portraits.has(id):
		if portraits.size() >= 32: portraits.erase(portraits.keys()[0])
		portraits[id] = load(all()[id].portrait_asset)
	return portraits[id]

static func stats(hero: Dictionary, equipped := false, preview := 0) -> Dictionary:
	var spec: Dictionary = all().get(hero.get("guild_id",""),{}).get("base_stats",JOBS.JOBS[hero.job])
	var factors := sources(hero, equipped, preview)
	var factor := 0.0
	for contribution in factors.values(): factor += float(contribution)
	return {"hp":float(spec.hp)*factor, "atk":float(spec.atk)*factor, "pace":spec.pace, "speed":spec.speed, "reach":spec.reach}

static func sources(hero: Dictionary, equipped := false, preview := 0) -> Dictionary:
	var evolution_bonus := 0.0
	if rules.ranks.has(hero.get("quality","")):
		var step := int(hero.evolution) if preview==0 else preview
		evolution_bonus = maxf(0,step-initial(hero.quality))*float(rules.growth_per_step)
	return {
		"color_grade":0.025*int(hero.get("color_grade",0)), "base":1.0+0.02*hero.get("training_grade",0), "level":(hero.level-1)*all().get(hero.get("guild_id",""),{}).get("growth_stats",{}).get("per_level",progression.level_growth),
		"job":(hero.tier-1)*progression.job_growth, "evolution":evolution_bonus,
		"gear":(float(progression.accessory_growth)+float(progression.item_tempering.step)*int(hero.get("equipped_temper",0))) if equipped or not str(hero.get("accessory_id","")).is_empty() else 0.0
	}

# Every native companion technique uses its catalog ID. Job-specific ultimates
# keep their own training records when the main character changes profession.
static func techniques(hero: Dictionary) -> Array:
	var entry: Dictionary = all().get(hero.get("guild_id",""),{})
	return entry.skills if not entry.is_empty() else ["basic","ultimate:"+JOBS.title(hero)]

static func skill_multiplier(levels: Dictionary, key: String) -> float:
	return 1.0 + (clampi(int(levels.get(key,1)),1,int(progression.skill_training.cap))-1)*float(progression.skill_training.step)

static func power(hero: Dictionary) -> int:
	var values := stats(hero)
	var levels: Dictionary = hero.get("skill_levels",{})
	if not levels.is_empty():
		var keys := techniques(hero)
		var gain := 0.0
		for key in keys: gain += skill_multiplier(levels,key)-1.0
		# Average mastery of the active kit contributes to the offensive rating only.
		values.atk *= 1.0 + gain/keys.size()
	return power_score(values, int(hero.tier))

static func power_score(values: Dictionary, tier: int) -> int:
	var damage_per_second := normal_damage(values.atk,tier) / float(values.pace)
	return roundi(values.hp * progression.power_hp_weight + damage_per_second * progression.power_attack_per_second_weight)

static func base_power(hero: Dictionary) -> int:
	return power_score(JOBS.JOBS[hero.job], 1)

static func power_factor(hero: Dictionary) -> float:
	return float(power(hero)) / base_power(hero)

static func normal_damage(attack: float, tier: int) -> float:
	return attack * (1.0 + 0.06 * (tier - 1))

static func skill_force(attack: float, tier: int, job: String, branch: int) -> float:
	var force := attack * (1.85 + 0.38 * (tier - 1))
	if branch == 0 and job in ["Swordsman","Fighter","Archer","Rogue"]: force *= 1.25
	return force

static func skill_icon(id: String) -> Texture2D:
	var skill:Dictionary=preload("res://data/skills/expedition.json").data[id]
	var atlas:=AtlasTexture.new()
	atlas.atlas=load(skill.icon_asset)
	if not atlas.atlas: return null
	var grid:Array=skill.get("icon_grid",[7,9])
	var dim:=atlas.atlas.get_size()/Vector2(grid[0],grid[1])
	atlas.region=Rect2(Vector2(skill.icon_cell[0],skill.icon_cell[1])*dim,dim)
	return atlas

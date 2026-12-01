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
		var tex := AtlasTexture.new()
		tex.atlas = load(all()[id].sheet)
		tex.region = Rect2(0,0,256,256)
		portraits[id] = tex
	return portraits[id]

static func stats(hero: Dictionary, equipped := false, preview := 0) -> Dictionary:
	var spec: Dictionary = JOBS.JOBS[hero.job]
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
		"base":1.0, "level":(hero.level-1)*progression.level_growth,
		"job":(hero.tier-1)*progression.job_growth, "evolution":evolution_bonus,
		"gear":progression.accessory_growth if equipped or not str(hero.get("accessory_id","")).is_empty() else 0.0
	}

static func power(hero: Dictionary) -> int:
	var values := stats(hero)
	return roundi(values.hp * progression.power_hp_weight + values.atk / values.pace * progression.power_attack_per_second_weight)

static func normal_damage(attack: float, tier: int) -> float:
	return attack * (1.0 + 0.06 * (tier - 1))

static func skill_force(attack: float, tier: int, job: String, branch: int) -> float:
	var force := attack * (1.85 + 0.38 * (tier - 1))
	if branch == 0 and job in ["Swordsman","Fighter","Archer","Rogue"]: force *= 1.25
	return force

extends Resource

const SLOTS := ["basic", "skill1", "skill2", "skill3", "skill4", "ultimate"]
static var SHAPES := "arc dash reverse cleave spiral sweep guard charge crown fist fissure dust shatter drop quake surge rubble crater orb rune ember nova sigil icicle cage lightning orbit meteor stars ray bloom cross halo dome notes blessing pillar domain wings arrow fork gust lance net thorns reticle volley rain gale crosscut smoke blink fang venom echo eclipse".split(" ")
const ACTIONS := ["damage", "heal", "status", "blink"]
const TARGETS := ["nearest", "backline", "line", "chain", "splash", "enemies", "weak_ally", "allies", "self"]
const TRIGGERS := ["under_attack", "low_hp", "third_cast", "ally_wounded", "third_basic", "second_basic"]
var heroes: Dictionary
var jobs: Dictionary
var skills: Dictionary
var animations: Dictionary
var vfx: Dictionary
var statuses: Dictionary
var readability: Dictionary
var errors := PackedStringArray()

func _init() -> void:
	heroes = read_table("characters/crew")
	jobs = read_table("jobs/combat_profiles")
	skills = read_table("skills/crew")
	animations = read_table("animations/crew")
	vfx = read_table("vfx/crew")
	readability = read_table("vfx/readability")
	for id in skills:
		var s: Dictionary = skills[id]
		var visual: Array = readability.get(s.character_id, {}).get(s.slot, [])
		if visual.size() != 3 or not vfx.has(s.vfx):
			errors.append("Missing visual identity: " + id)
			continue
		vfx[s.vfx].merge({"footprint":visual[0], "intent":visual[1], "emblem":visual[2], "slot":s.slot})
	statuses = read_table("buffs/crew")
	statuses.merge(read_table("debuffs/crew"))
	validate()

func read_table(path: String) -> Dictionary:
	var file := FileAccess.open("res://data/" + path + ".json", FileAccess.READ)
	if file:
		var result = JSON.parse_string(file.get_as_text())
		if result is Dictionary:
			return result
	errors.append("Invalid or missing table: " + path)
	return {}

func validate() -> void:
	for hero_id in heroes:
		var hero: Dictionary = heroes[hero_id]
		if not jobs.has(hero.get("job")) or not ResourceLoader.exists(hero.get("sheet", "")) or hero.get("skills", []).size() != 6:
			errors.append("Invalid hero: " + hero_id)
		for i in hero.get("skills", []).size():
			var id: String = hero.skills[i]
			if not skills.has(id) or skills[id].get("character_id") != hero_id or i >= SLOTS.size() or skills[id].get("slot") != SLOTS[i]:
				errors.append("Invalid loadout: " + id)
	for id in skills:
		var s: Dictionary = skills[id]
		if not heroes.has(s.get("character_id")) or not jobs.has(s.get("job")) or s.get("action") not in ACTIONS or s.get("target") not in TARGETS:
			errors.append("Invalid identity: " + id)
		if s.get("type") == "passive" and s.get("trigger") not in TRIGGERS:
			errors.append("Invalid trigger: " + id)
		if s.get("status", "") != "" and not statuses.has(s.status):
			errors.append("Unknown status: " + id)
		if not animations.has(s.get("animation")) or not vfx.has(s.get("vfx")) or not vfx.has(s.get("sfx")):
			errors.append("Invalid presentation reference: " + id)
			continue
		var a: Dictionary = animations[s.animation]
		if a.get("state") not in heroes.get(s.character_id, {}).get("states", []) or a.get("keys", []).size() < 2:
			errors.append("Invalid animation state or keys: " + id)
		var last := -1.0
		for hit in s.get("hits", []):
			if float(hit) < last or float(hit) < 0 or float(hit) > float(s.get("duration", 0)):
				errors.append("Invalid hit timing: " + id)
			last = hit
		if last < 0:
			errors.append("Missing hit: " + id)
		var fx: Dictionary = vfx[s.vfx]
		if not ResourceLoader.exists(fx.get("sheet", "")) or fx.get("timeline", []).is_empty():
			errors.append("Missing VFX: " + id)
		for cue in fx.get("timeline", []):
			if cue.get("kind") not in SHAPES or float(cue.get("at", -1)) < 0 or float(cue.at) > float(s.duration):
				errors.append("Invalid VFX cue: " + id)

func effect(id: String) -> Dictionary:
	return vfx.get(id, {"color":"ffffff","scale":1.0,"particles":4,"timeline":[{"at":0.0,"kind":"stars","anchor":"path","layer":"front","life":0.3}],"impact_duration":0.24,"shake":0.0,"flash":0.0,"zoom":1.0,"sheet":""})

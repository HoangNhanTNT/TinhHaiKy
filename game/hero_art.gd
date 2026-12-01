extends RefCounted

const SWORDSMAN_MALE := preload("res://art/characters/swordsman-male.png")
const SWORDSMAN_FEMALE := preload("res://art/characters/swordsman-female.png")

const SHEETS := {
	"Swordsman_Nam": preload("res://art/characters/swordsman-male-sheet.png"),
	"Swordsman_Nữ": preload("res://art/characters/swordsman-female-sheet.png"),
	"Fighter": preload("res://art/characters/kael-sheet.png"),
	"Priest": preload("res://art/characters/lyra-sheet.png"),
	"Archer": preload("res://art/characters/nera-sheet.png"),
	"Mage": preload("res://art/characters/orin-sheet.png"),
	"Rogue": preload("res://art/characters/sable-sheet.png"),
}

const ENEMY_SHEETS := {
	"melee": preload("res://art/characters/raider-sheet.png"),
	"ranged": preload("res://art/characters/gunner-sheet.png"),
	"diver": preload("res://art/characters/diver-sheet.png"),
	"boss": preload("res://art/characters/warden-sheet.png"),
}

const SKILL_ICONS := {
	"Swordsman_ult": preload("res://art/skills/swordsman-ult.png"),
	"Swordsman_skill": preload("res://art/skills/swordsman-skill.png"),
	"Fighter_ult": preload("res://art/skills/kael-ult.png"),
	"Fighter_skill": preload("res://art/skills/kael-skill.png"),
	"Priest_ult": preload("res://art/skills/lyra-ult.png"),
	"Priest_skill": preload("res://art/skills/lyra-skill.png"),
	"Archer_ult": preload("res://art/skills/nera-ult.png"),
	"Archer_skill": preload("res://art/skills/nera-skill.png"),
	"Mage_ult": preload("res://art/skills/orin-ult.png"),
	"Mage_skill": preload("res://art/skills/orin-skill.png"),
	"Rogue_ult": preload("res://art/skills/sable-ult.png"),
	"Rogue_skill": preload("res://art/skills/sable-skill.png"),
	"boss": preload("res://art/skills/warden-sweep.png"),
	"broken": preload("res://art/skills/status-broken.png"),
}

const VFX_SHEETS := {
	"Swordsman": preload("res://art/vfx/vfx-slash-teal.png"),
	"Fighter": preload("res://art/vfx/vfx-impact-gold.png"),
	"Priest": preload("res://art/vfx/vfx-heal-aqua.png"),
	"Archer": preload("res://art/vfx/vfx-arrow-gale.png"),
	"Mage": preload("res://art/vfx/vfx-starfall.png"),
	"Rogue": preload("res://art/vfx/vfx-shadow-cross.png"),
	"heal": preload("res://art/vfx/vfx-heal-aqua.png"),
	"melee": preload("res://art/vfx/vfx-cutlass-red.png"),
	"ranged": preload("res://art/vfx/vfx-arrow-gale.png"),
	"diver": preload("res://art/vfx/vfx-shadow-cross.png"),
	"boss": preload("res://art/vfx/vfx-anchor-sweep.png"),
}

static var _atlas_cache: Dictionary = {}

static func sheet_texture(job: String, gender: String) -> Texture2D:
	if job == "Swordsman":
		return SHEETS["Swordsman_Nữ"] if gender == "Nữ" else SHEETS["Swordsman_Nam"]
	return SHEETS.get(job, SHEETS["Swordsman_Nam"])

static func enemy_sheet(kind: String) -> Texture2D:
	return ENEMY_SHEETS.get(kind, ENEMY_SHEETS["melee"])

const GENERATED_STARTERS := {"Priest_Nam":"truc-cam","Archer_Nam":"nera","Rogue_Nam":"duong-vi","Fighter_Nữ":"mai-dang","Mage_Nữ":"yen-ha"}
static func uses_starter_master(job: String, gender: String) -> bool:
	return GENERATED_STARTERS.has(job+"_"+gender)

static func starter_texture(job: String, gender: String) -> Texture2D:
	if job == "Swordsman":
		return SWORDSMAN_FEMALE if gender == "Nữ" else SWORDSMAN_MALE
	var key := "%s_%s" % [job, gender]
	if key=="Archer_Nam": return load("res://art/expedition/starters/archer-male.webp")
	if GENERATED_STARTERS.has(key): return load("res://art/expedition/%s/%s.webp" % [job.to_lower(),GENERATED_STARTERS[key]])
	if _atlas_cache.has(key):
		return _atlas_cache[key]
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet_texture(job, gender)
	atlas.region = Rect2(0, 0, 256, 256)
	_atlas_cache[key] = atlas
	return atlas

static func skill_icon(job: String, ultimate := true) -> Texture2D:
	if job == "boss" or job == "broken":
		return SKILL_ICONS[job]
	var key := "%s_%s" % [job, "ult" if ultimate else "skill"]
	return SKILL_ICONS.get(key, SKILL_ICONS["Swordsman_ult"])

static func vfx_sheet(job: String, heal := false, enemy_kind := "") -> Texture2D:
	if heal:
		return VFX_SHEETS["heal"]
	if not enemy_kind.is_empty():
		return VFX_SHEETS.get(enemy_kind, VFX_SHEETS["melee"])
	return VFX_SHEETS.get(job, VFX_SHEETS["Swordsman"])

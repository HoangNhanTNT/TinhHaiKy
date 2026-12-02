extends RefCounted

const Jobs = preload("res://game/jobs.gd")
const Art = preload("res://game/hero_art.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const LOOKS = preload("res://data/party/job_looks.json")
const EMBLEMS = preload("res://art/sanctum/job-emblems.webp")
# Columns follow the six founding orders. Rows follow base, branch A, branch B.
const ORDERS := ["Swordsman","Fighter","Mage","Priest","Archer","Rogue"]
static var tiles := {}

static func illustration_id(hero: Dictionary) -> String:
	var companion: String = hero.get("guild_id","")
	if Catalog.all().has(companion): return companion
	if int(hero.get("tier",1)) == 1: return ""
	var key := Jobs.title(hero).to_lower().replace(" ","-")
	return LOOKS.data[key][hero.gender]

static func full(hero: Dictionary) -> Texture2D:
	var id := illustration_id(hero)
	if id.is_empty(): return Art.starter_texture(hero.job,hero.gender)
	return load(Catalog.all()[id].full_art_asset)

static func portrait(hero: Dictionary) -> Texture2D:
	var id := illustration_id(hero)
	return Art.starter_texture(hero.job,hero.gender) if id.is_empty() else Catalog.portrait(id)

static func crest(hero: Dictionary) -> Texture2D:
	var tier := int(hero.get("tier",1))
	var row := 0 if tier == 1 else 1 + int(hero.branch)*3 + tier-2
	return tile(ORDERS.find(hero.job),row)

static func material(slot: int) -> Texture2D:
	return tile(slot,7)

static func tile(column: int, row: int) -> Texture2D:
	var cell := Vector2i(column,row)
	if not tiles.has(cell):
		var region := AtlasTexture.new()
		region.atlas = EMBLEMS
		var size := EMBLEMS.get_size()/Vector2(6,8)
		region.region = Rect2(Vector2(cell)*size,size)
		region.filter_clip = true
		tiles[cell] = region
	return tiles[cell]

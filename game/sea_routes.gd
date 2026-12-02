extends RefCounted

const Catalog = preload("res://game/guild/catalog.gd")
const REGIONS = preload("res://data/party/sea_routes.json")
const GRADES = preload("res://data/party/color_grades.json")
const RANKS = ["F","E","D","C","B","A","S","SS","SSS"]

# One elite victory at the milestone qualifies the captain for the next rank.
const PROMOTION_LEVELS = [10, 30, 50, 70, 90, 120, 150, 0]

static func promotion_quest(hero: Dictionary) -> Dictionary:
	var rank := RANKS.find(hero.get("adventure_rank", "F"))
	if rank < 0 or rank >= PROMOTION_LEVELS.size(): return {}
	var final_rank := rank == PROMOTION_LEVELS.size() - 1
	return {"rank": RANKS[rank + 1], "eligible": int(hero.tier) == 4 if final_rank else int(hero.level) >= PROMOTION_LEVELS[rank],
		"level": PROMOTION_LEVELS[rank], "boss": 2 if final_rank or rank % 2 == 1 else 1}

static func encounter(kind: String, level: int) -> Dictionary:
	for i in REGIONS.data.size():
		var region: Dictionary = REGIONS.data[i]
		for stage in region.stages:
			if stage.kind == kind and int(stage.level) == level:
				return {"region":region, "stage":stage, "chapter":i}
	return {}

static func enemy_rating(hero: Dictionary, offset: int) -> Dictionary:
	var step := clampi(offset, 0, 3)
	var rank := maxi(0, RANKS.find(hero.get("adventure_rank", hero.get("quality", "F"))))
	var grade := int(hero.get("color_grade", 0))
	return {
		"rank_index":mini(rank + step, RANKS.size() - 1),
		"color_grade":clampi(grade + step, 0, GRADES.data.size() - 1),
		"training_grade":clampi(int(hero.get("training_grade", 0)) + step, 0, 20),
		"tier":clampi(int(hero.get("tier", 1)) + step, 1, 4),
	}

static func badge(rating: Dictionary) -> String:
	return "%s · %s" % [RANKS[rating.rank_index], GRADES.data[rating.color_grade].name.vi]

static func enemy_stats(leader: Dictionary, activity: String, stage: int, index: int, boss: bool) -> Dictionary:
	var factor := 1.0 + (.009 if activity != "" else .093) * (stage - 1)
	var rating := {}
	if activity in ["normal", "elite", "voyage", "voyage_elite"] and not leader.is_empty():
		var offset := index % 2
		if activity in ["elite", "voyage_elite"]:
			offset = 3 if boss else 1 + offset
		elif boss:
			offset = 1
		rating = enemy_rating(leader, offset)
		factor = (1.0 + (int(leader.level) - 1) * float(Catalog.progression.level_growth)
			+ rating.rank_index * .04 + rating.color_grade * .025 + rating.training_grade * .02
			+ (int(leader.tier) - 1) * float(Catalog.progression.job_growth))
	return {"hp": (160.0 if boss else 91.0) * factor, "atk": (21.0 if boss else 13.0) * factor,
		"pace": 1.30, "tier": rating.get("tier", 2 if boss else 1), "rating": rating}

static func encounter_power(leader: Dictionary, stage: Dictionary) -> int:
	var total := 0
	for index in stage.enemies.size():
		var stats := enemy_stats(leader, stage.kind, stage.level, index, stage.enemies[index] == "boss")
		total += Catalog.power_score(stats, stats.tier)
	return total

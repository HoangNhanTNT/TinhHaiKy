extends SceneTree

const Routes = preload("res://game/sea_routes.gd")
const Progress = preload("res://game/progress.gd")
const Arena = preload("res://game/battle.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := OS.get_temp_dir().path_join("thk-voyage-%s.save" % Time.get_ticks_usec())
	var profile := Progress.new(path)
	assert(profile.create_profile("Thủy thủ", "Swordsman", "Nam") == OK)
	var arena := Arena.new()
	root.add_child(arena)
	assert(not profile.activity_allowed("voyage", 2))
	assert(not profile.activity_allowed("voyage_elite", 1))
	assert(not profile.activity_allowed("voyage", 5))
	for region in Routes.REGIONS.data:
		for stage in region.stages:
			var before := int(profile.data.stamina)
			assert(profile.activity_allowed(stage.kind, stage.level))
			arena.begin(profile.party(), stage.level, false, -1, stage.kind)
			assert(arena.arena_texture.resource_path == stage.get("arena",region.arena))
			assert(arena.enemies.size() == stage.enemies.size())
			var enemy_power := 0
			for enemy in arena.enemies:
				enemy_power += arena.Catalog.power_score(enemy,enemy.tier)
			assert(enemy_power == Routes.encounter_power(profile.data.hero,stage))
			for i in arena.enemies.size():
				assert(arena.enemies[i].enemy_kind == stage.enemies[i])
			for tick in 1550:
				if not arena.active: break
				arena._process(.05)
			assert(not arena.active and arena.played_seconds >= 20.0)
			if stage.level == 1 and stage.kind == "voyage":
				assert(arena.enemies.all(func(e): return e.hp <= 0))
			var reward := profile.activity_reward(stage.kind, stage.level)
			assert(reward.drop == profile.map_item(stage.kind, stage.level))
			assert(profile.data.stamina == before - int(profile.MAPS.cost[stage.kind]))
	assert(profile.data.best_stage == 0 and profile.load_profile() and profile.data.voyage_cleared == 4)
	var leader: Dictionary = profile.data.hero
	leader.level = 10
	assert(not profile.claim_voyage_promotion())
	assert(not profile.activity_reward("voyage_elite", 1).is_empty())
	assert(profile.claim_voyage_promotion() and leader.adventure_rank == "E")
	assert(not profile.claim_voyage_promotion())
	for item in profile.MAPS.chapters[0].items: profile.data.grade_bag[item] = 1
	assert(profile.grade_up("player", 0).ok)
	assert(profile.load_profile() and profile.data.hero.color_grade == 1)
	for kind in ["normal","elite","voyage","voyage_elite"]:
		for base in [[1,1,3,2],[7,21,19,4],[8,22,20,4]]:
			var team := profile.party()
			var captain: Dictionary = team.pop_front()
			captain.merge({"adventure_rank":Routes.RANKS[base[0]],"color_grade":base[1],"training_grade":base[2],"tier":base[3]},true)
			team.append(captain)
			arena.begin(team, 1, false, int(kind == "elite"), kind)
			for enemy in arena.enemies:
				for i in 4:
					var value: int = enemy[["rank_index","color_grade","training_grade","tier"][i]]
					assert(value >= base[i] and value <= mini(base[i]+3,[8,22,20,4][i]))
				if enemy.enemy_kind == "boss": assert(enemy.rank_index == mini(base[0]+3,8))
	# Tap the far enemy on a scaled viewport, then verify natural targeting resumes on defeat.
	arena.size = Vector2(900,350)
	arena.begin(profile.party(),1,false,1,"voyage_elite")
	var selected: Dictionary = arena.enemies.back()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = arena.field_transform() * (selected.pos + Vector2(0,-15))
	arena._gui_input(touch)
	assert(is_same(arena.combat_target(arena.allies[0],arena.enemies),selected))
	selected.hp = 0
	assert(not is_same(arena.combat_target(arena.allies[0],arena.enemies),selected))
	for activity in ["voyage_elite","normal"]:
		var level := 5 if activity == "normal" else 1
		arena.begin(profile.party(),level,false,-1,activity)
		arena.auto_skill = false
		while arena.casting_boss.is_empty() and arena.active: arena._process(.05)
		assert(arena.active and arena.clock < arena.cast_deadline)
		var boss := arena.casting_boss
		arena.cast_ready(false)
		assert(is_same(arena.casting_boss,boss))
		while not arena.allies.any(arena.ultimate_ready) and not arena.casting_boss.is_empty(): arena._process(.05)
		assert(not arena.casting_boss.is_empty())
		arena.cast_ready()
		assert(arena.casting_boss.is_empty() and is_same(arena.focus_target,boss))
		# With no ready ultimate the cast stays live and deals damage on expiry.
		arena.begin(profile.party(),level,false,-1,activity)
		while arena.casting_boss.is_empty() and arena.active: arena._process(.05)
		assert(arena.active)
		for ally in arena.allies: ally.energy = 0
		arena.cast_ready()
		assert(not arena.casting_boss.is_empty())
		var victim := arena.allies[0]
		var health: float = victim.hp
		arena.clock = arena.cast_deadline
		arena._update_boss_cast()
		assert(arena.casting_boss.is_empty() and victim.hp < health)
		health = victim.hp
		arena._update_boss_cast()
		assert(victim.hp == health)
	arena.auto_skill = true
	var strong := profile.party()
	for unit in strong: unit.level = 180
	var battle_ticks := []
	for speed in [1,2,3]:
		seed(75)
		arena.speed = speed
		arena.begin(strong,1,false,1,"voyage_elite")
		while arena.active: arena._process(.05)
		assert(arena.played_seconds >= 20 and arena.enemies.all(func(e): return e.hp <= 0))
		battle_ticks.append(arena.clock)
	assert(battle_ticks[0] == battle_ticks[1] and battle_ticks[1] == battle_ticks[2])
	arena.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	print("SEA ROUTES PASS")
	quit()

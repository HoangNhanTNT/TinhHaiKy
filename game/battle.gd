extends Control

signal resolved(victory: bool)

const Motion=preload("res://game/party/skill_motion.gd")
const Sound=preload("res://scripts/vfx/director.gd")
const Notes={"tap":320,"chord":470,"crest":740,"chime":580}
var spell_cache:Dictionary={}
var notes:Dictionary={}
var status_icons:Dictionary={}
var channels:Array[AudioStreamPlayer]=[]
const Techniques = preload("res://game/party/skill_runtime.gd")
const Jobs = preload("res://game/jobs.gd")
const HeroArt = preload("res://game/hero_art.gd")
const Catalog = preload("res://game/guild/catalog.gd")
const FIELD := Vector2(720, 326)
const Routes = preload("res://game/sea_routes.gd")
const QUAY = preload("res://art/dungeon/ash-crypt.webp")
const EMBLEMS = preload("res://art/vfx/tidal-signatures.webp")
const JOB_EMBLEMS := {"Swordsman":0, "Fighter":1, "Mage":2, "Priest":3, "Archer":4, "Rogue":5}
const LINE_X := [192.0, 140.0, 84.0]

var arena_texture: Texture2D = QUAY
var allies: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var vfx_sprites: Array[Dictionary] = []
var recycled_vfx:Array[Dictionary]=[]
var recycled_labels:Array[Dictionary]=[]
var cutin := {}
var status := "Đang chờ xuất trận"
var speed := 1
var auto_skill := true
var active := false
var preview_crit := false
var stage := 1
var pacing := preload("res://game/battle_pacing.gd").new()
var clock := 0.0
const STEP := 0.05
var step_bank := 0.0
var played_seconds := 0.0
var focus_target := {}
var boss_move := {}
var casting_boss := {}
var cast_deadline := 0.0

func begin(heroes: Array, stage_number: int, equipped: bool, boss_override := -1, activity := "") -> void:
	allies.clear()
	enemies.clear()
	effects.clear()
	vfx_sprites.clear()
	cutin.clear()
	stage = stage_number
	clock = 0.0
	pacing.reset()
	step_bank = 0.0
	played_seconds = 0.0
	var route := Routes.encounter(activity, stage)
	focus_target = {}
	casting_boss = {}
	boss_move = route.get("stage", {}).get("boss_cast", {})
	if activity == "normal" and stage == 5 and boss_override != 0:
		boss_move = Techniques.BALANCE.data.campaign_boss_cast
	arena_texture = QUAY if route.is_empty() else load(route.stage.get("arena",route.region.arena))
	match activity:
		"tower": arena_texture = preload("res://art/dungeon/hollow-throne.webp")
		"forge": arena_texture = preload("res://art/arenas/rune-forge.webp")
		"archive": arena_texture = preload("res://art/arenas/tide-archive.webp")
		"vault": arena_texture = preload("res://art/arenas/sunken-vault.webp")
	var leader: Dictionary = {}
	var used_slots := [0, 0, 0]
	for index in heroes.size():
		var hero: Dictionary = heroes[index]
		var spec: Dictionary = Jobs.JOBS[hero["job"]]
		var stats := Catalog.stats(hero, index == 0 and equipped)
		var pos: Vector2
		if hero.has("battle_position"): pos = hero.battle_position
		else: pos = _spawn_position(hero.job,spec.reach,used_slots)
		var actor := _actor(hero["name"], hero["job"], hero["gender"], pos, stats.hp, stats.atk, Color(spec["color"]))
		actor.merge({
			"character_id":hero.get("character_id",""),
			"skill_levels":hero.get("skill_levels",{}).duplicate(),
			"ultimate_key":"ultimate:"+Jobs.title(hero),
			"reach": stats.reach,
			"pace": stats.pace,
			"speed": stats.speed,
			"tier": hero["tier"],
			"branch": hero["branch"],
			"skill": Jobs.skill(hero),
			"sheet": load(Catalog.all()[hero.guild_id].sheet) if Catalog.all().has(hero.get("guild_id","")) else HeroArt.sheet_texture(hero["job"], hero["gender"]),
			"portrait": Catalog.portrait(hero.guild_id) if Catalog.all().has(hero.get("guild_id","")) else HeroArt.starter_texture(hero["job"], hero["gender"]),
			"skill_icon": HeroArt.skill_icon(hero["job"], true),
		})
		var definition:Dictionary=Catalog.all().get(hero.get("guild_id",""),{})
		if not definition.is_empty():
			actor.kit = definition.skills
			actor.spell_texture=spell_texture(definition.vfx_asset)
			actor.spell_cell=definition.vfx_cell
			actor.still = definition.animation_config == "illustrated"
			actor.skill = Techniques.BOOK.data[actor.kit[2]].name
			actor.skill_icon = Catalog.skill_icon(actor.kit[2])
			actor.ult_ready_at = float(Techniques.BOOK.data[actor.kit[2]].initial_cooldown)
			actor.next_skill = float(Techniques.BOOK.data[actor.kit[1]].initial_cooldown)
		elif hero.job!="Swordsman" and HeroArt.uses_starter_master(hero.job,hero.gender):
			actor.sheet=HeroArt.starter_texture(hero.job,hero.gender)
			actor.still=true
		if hero.get("character_id","player" if index==0 else "")=="player":
			actor["is_player"] = true
			leader = hero
		if actor["tier"] >= 3:
			actor["energy"] = 25.0 if actor["tier"] == 3 else 50.0
		actor.side = 0
		pacing.health[0] += actor.max_hp
		allies.append(actor)
	var count := mini(5, 2 + ceili(stage / 4.0))
	if not route.is_empty(): count = route.stage.enemies.size()
	for index in count:
		var boss := index == 0 and (stage % 5 == 0 if boss_override<0 else boss_override==1)
		var ranged := index % 3 == 2
		var diver := not boss and not ranged and index % 2 == 1
		if activity=="archive": ranged=index!=1
		if activity=="vault": diver=index!=1
		var enemy_kind := "boss" if boss else ("ranged" if ranged else ("diver" if diver else "melee"))
		if not route.is_empty():
			enemy_kind = route.stage.enemies[index]
			boss = enemy_kind == "boss"
			ranged = enemy_kind == "ranged"
		var stats := Routes.enemy_stats(leader, activity, stage, index, boss)
		var enemy_name: String = "Vua Rỗng" if boss else ("Nỏ thủ cổ mộ" if ranged else ("Sát thủ tro" if enemy_kind == "diver" else "Vệ binh xương"))
		if not route.is_empty(): enemy_name = route.region.monsters[enemy_kind]
		var enemy := _actor(enemy_name, "", "", Vector2(548 + 45 * (index % 2), 104 + (index - (count - 1) / 2.0) * 43 + 42), stats.hp, stats.atk, Color("#ff7889"))
		enemy.merge({
			"reach": 151.0 if ranged else 37.0,
			"pace": stats.pace,
			"speed": 88.0,
			"tier": stats.tier,
			"branch": -1,
			"skill": "Cuồng kích",
			"enemy_kind": enemy_kind,
			"sheet": HeroArt.enemy_sheet(enemy_kind),
			"skill_icon": HeroArt.skill_icon("boss") if boss else null,
		})
		enemy.still = true
		enemy.merge(stats.rating, true)
		enemy.side = 1
		pacing.health[1] += enemy.max_hp
		enemies.append(enemy)
	status = enemies[0].name if enemies[0].enemy_kind=="boss" else "Giao chiến"
	active = true
	for unit in allies:
		_trait(unit,allies,enemies,"opening")
	queue_redraw()

func _spawn_position(job: String, reach: float, used_slots: Array) -> Vector2:
	var priority := [0, 1, 2]
	if reach > 100.0:
		priority = [2, 1, 0]
	elif job == "Rogue":
		priority = [1, 0, 2]
	for line in priority:
		var slot: int = used_slots[line]
		if slot < 2:
			used_slots[line] += 1
			return Vector2(LINE_X[line], 119.0 + slot * 93.0)
	return Vector2(84.0, 257.0)

func _actor(unit_name: String, job: String, gender: String, pos: Vector2, hp: float, attack: float, color: Color) -> Dictionary:
	return {
		"name": unit_name, "job": job, "gender": gender, "pos": pos,
		"hp": hp, "max_hp": hp, "atk": attack, "color": color,
		"states":{}, "kit":[], "next_skill":0.0, "trait_ready":0.0, "still":false, "last_skill":"",
		"cooldown": 0.45, "energy": 0.0, "shield": 0.0,
		"anim_pose": 0, "anim_until": 0.0, "lunge_x": 0.0,
		"flash_until": 0.0, "moving_until": 0.0,
	}

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05) * pacing.step_speed(speed)
	for index in range(effects.size() - 1, -1, -1):
		effects[index]["life"] -= dt
		if effects[index]["life"] <= 0.0:
			recycled_labels.append(effects[index])
			effects.remove_at(index)
	for index in range(vfx_sprites.size() - 1, -1, -1):
		vfx_sprites[index]["age"] += dt
		if vfx_sprites[index]["age"] >= vfx_sprites[index]["life"]:
			recycled_vfx.append(vfx_sprites[index])
			vfx_sprites.remove_at(index)
	if not cutin.is_empty():
		cutin["life"] -= minf(delta, 0.05)
		if cutin["life"] <= 0.0:
			cutin.clear()
	for actor in allies + enemies:
		actor["lunge_x"] = float(actor["lunge_x"]) * pow(0.002, dt)
		if absf(float(actor["lunge_x"])) < 0.2:
			actor["lunge_x"] = 0.0
	if active:
		played_seconds += delta
		step_bank += dt
	while active and step_bank >= STEP:
		step_bank -= STEP
		clock += STEP
		pacing.elapsed = clock
		for unit in allies+enemies:
			if unit.hp>0: Techniques.tick(self,unit,STEP)
		_step(allies, enemies, STEP, true)
		_update_boss_cast()
		_step(enemies, allies, STEP, false)
		if _nearest(Vector2.ZERO, enemies).is_empty():
			_finish(true)
		elif _nearest(Vector2.ZERO, allies).is_empty() or clock >= 75.0:
			_finish(false)
	if active or not effects.is_empty() or not vfx_sprites.is_empty() or not cutin.is_empty():
		queue_redraw()

func _finish(victory: bool) -> void:
	active = false
	casting_boss = {}
	focus_target = {}
	status = "Chiến thắng" if victory else "Đội đã rút lui"
	queue_redraw()
	resolved.emit(victory)

func _step(group: Array[Dictionary], opponents: Array[Dictionary], dt: float, player_side: bool) -> void:
	for actor in group:
		if actor.hp <= 0 or actor.states.has("stun") or is_same(actor,casting_boss):
			continue
		if actor.hp <= actor.max_hp*.5: _trait(actor,group,opponents,"low_hp")
		_trait(actor,group,opponents,"interval")
		var pos: Vector2 = actor["pos"]
		var target := combat_target(actor, opponents)
		if target.is_empty():
			return
		var tempo := 1.0 + (float(Techniques.BALANCE.data.speed_change) if actor.states.has("haste") else 0.0) - (float(Techniques.BALANCE.data.speed_change) if actor.states.has("slow") else 0.0)
		actor["cooldown"] -= dt*tempo
		var target_pos: Vector2 = target["pos"]
		if pos.distance_to(target_pos) > float(actor["reach"]):
			actor["pos"] = pos.move_toward(target_pos, float(actor["speed"]) * dt * tempo)
			actor["moving_until"] = clock + 0.14
			continue
		if not actor.kit.is_empty() and clock >= actor.next_skill:
			var tech:Dictionary=Techniques.BOOK.data[actor.kit[1]]
			if actor.energy >= tech.mana_cost:
				actor.energy -= tech.mana_cost
				actor.next_skill = clock + maxf(.5,tech.cooldown)
				_perform(actor,tech,group,opponents)
		if actor["cooldown"] <= 0.0:
			actor["cooldown"] = actor["pace"]
			actor["anim_pose"] = 2
			actor["anim_until"] = clock + 0.32
			actor["lunge_x"] = 10.0 if player_side else -10.0
			var amount := Catalog.normal_damage(actor.atk,actor.tier) * float(Techniques.BALANCE.data.battle_force_scale)
			if actor.kit.is_empty(): _damage(actor, target, amount * Catalog.skill_multiplier(actor.get("skill_levels",{}),"basic"), false)
			else:
				var basic:Dictionary=Techniques.BOOK.data[actor.kit[0]]
				if actor.energy >= basic.mana_cost:
					actor.cooldown=maxf(actor.pace,basic.cooldown)
					actor.energy-=basic.mana_cost
					_perform(actor,basic,group,opponents)
			actor["energy"] = minf(100.0, float(actor["energy"]) + 25.0)
			if ultimate_ready(actor):
				if not player_side and actor.enemy_kind == "boss" and not boss_move.is_empty():
					casting_boss = actor
					cast_deadline = clock + float(boss_move.seconds)
					actor.energy = 0.0
				elif not player_side or (auto_skill and casting_boss.is_empty()):
					_cast(actor, group, opponents)

func ultimate_ready(actor:Dictionary) -> bool:
	if actor.hp<=0 or actor.states.has("stun"): return false
	if actor.kit.is_empty(): return actor.energy>=100
	return actor.energy>=Techniques.BOOK.data[actor.kit[2]].mana_cost and clock>=actor.ult_ready_at

func _update_boss_cast() -> void:
	if casting_boss.is_empty(): return
	if casting_boss.hp <= 0:
		casting_boss = {}
	elif clock >= cast_deadline:
		var boss := casting_boss
		casting_boss = {}
		boss.cooldown = boss.pace
		for ally in allies:
			if ally.hp > 0:
				_damage(boss, ally, boss.atk * boss_move.multiplier * Techniques.BALANCE.data.battle_force_scale, true)
		_flash(boss.pos,boss.pos,boss.color,boss_move.name,.8)

func combat_target(actor: Dictionary, opponents: Array[Dictionary]) -> Dictionary:
	if actor.side == 0 and focus_target.get("hp",0) > 0:
		return focus_target
	return _nearest(actor.pos, opponents)

func _gui_input(event: InputEvent) -> void:
	if not active or size.x <= 0 or size.y <= 0: return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	elif event is InputEventScreenTouch:
		if not event.pressed: return
	else: return
	var point: Vector2 = field_transform().affine_inverse() * event.position
	var closest := 42.0
	focus_target = {}
	for enemy in enemies:
		var at: Vector2 = enemy.pos + Vector2(enemy.lunge_x,-15)
		var distance := point.distance_to(at)
		if enemy.hp > 0 and distance < closest:
			closest = distance
			focus_target = enemy
	queue_redraw()
	accept_event()

func cast_ready(manual := true) -> void:
	if not active or (not manual and not casting_boss.is_empty()):
		return
	if manual and not casting_boss.is_empty() and allies.any(ultimate_ready):
		focus_target = casting_boss
		_flash(casting_boss.pos,casting_boss.pos,Color("#ffe391"),"Đã ngắt chiêu",1.2)
		status = "Đã ngắt " + str(boss_move.name)
		casting_boss.cooldown = casting_boss.pace
		casting_boss = {}
	for actor in allies:
		if ultimate_ready(actor):
			_cast(actor, allies, enemies)

func _nearest(pos: Vector2, group: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var distance := INF
	for actor in group:
		var target_pos: Vector2 = actor["pos"]
		var candidate := pos.distance_squared_to(target_pos)
		if actor["hp"] > 0.0 and candidate < distance:
			distance = candidate
			best = actor
	return best

func _cast(actor: Dictionary, group: Array[Dictionary], opponents: Array[Dictionary]) -> void:
	var target := combat_target(actor, opponents)
	if target.is_empty():
		return
	if actor.kit.is_empty(): actor.energy=0
	else:
		var ult:Dictionary=Techniques.BOOK.data[actor.kit[2]]
		actor.energy=maxf(0,actor.energy-ult.mana_cost)
		actor.ult_ready_at=clock+maxf(.5,ult.cooldown)
	var is_ally := not String(actor["job"]).is_empty()
	actor["anim_pose"] = 4
	actor["anim_until"] = clock + 0.56
	actor["lunge_x"] = 18.0 if is_ally else -18.0
	if is_ally:
		cutin = {
			"name": actor["name"],
			"skill": actor["skill"],
			"color": actor["color"],
			"portrait": actor.get("portrait"),
			"icon": actor.get("skill_icon"),
			"life": 1.05,
			"total": 1.05,
		}
	if not actor.kit.is_empty():
		_perform(actor,Techniques.BOOK.data[actor.kit[2]],group,opponents)
		_trait(actor,group,opponents,"after_ultimate")
		return
	var tier: int = actor["tier"]
	var branch: int = actor["branch"]
	var job: String = actor["job"]
	var force := Catalog.skill_force(actor.atk,tier,job,branch) * float(Techniques.BALANCE.data.battle_force_scale)
	force *= Catalog.skill_multiplier(actor.get("skill_levels",{}),actor.get("ultimate_key",""))
	if job == "Priest":
		var weakest := actor
		for ally in group:
			if ally["hp"] > 0 and float(ally["hp"]) / ally["max_hp"] < float(weakest["hp"]) / weakest["max_hp"]:
				weakest = ally
		_heal(actor, weakest, force * 1.35)
		if branch == 0:
			weakest["shield"] = minf(float(weakest["max_hp"]) * 0.35, float(weakest["shield"]) + force * 0.55)
		if branch == 1 or tier >= 3:
			for ally in group:
				if ally["hp"] > 0 and ally != weakest:
					_heal(actor, ally, force * 0.38)
	else:
		if job == "Rogue":
			for enemy in opponents:
				if focus_target.get("hp",0) <= 0 and enemy["hp"] > 0 and enemy["hp"] < target["hp"]:
					target = enemy
			actor["pos"] = Vector2(target["pos"]) + Vector2(-29, 0)
		_damage(actor, target, force, true)
		if job == "Mage" or (branch == 1 and job in ["Fighter", "Archer"]):
			for enemy in opponents:
				if enemy != target and enemy["hp"] > 0:
					_damage(actor, enemy, force * (0.67 if job == "Mage" and branch == 0 else 0.42), true)
		if branch == 1 and job in ["Swordsman", "Rogue"]:
			actor["shield"] = minf(float(actor["max_hp"]) * 0.45, float(actor["shield"]) + force * 0.72)
		if tier >= 3 or (job == "Mage" and branch == 1):
			_heal(actor, actor, force * (0.19 if tier < 4 else 0.32))
	_flash(actor["pos"], actor["pos"], actor["color"], actor["skill"], 0.72)

func _trait(actor: Dictionary, friends: Array, foes: Array, event: String) -> void:
	if actor.kit.is_empty() or clock < actor.trait_ready: return
	var skill:Dictionary=Techniques.BOOK.data[actor.kit[3]]
	if skill.trigger_event != event or actor.energy < skill.mana_cost: return
	actor.trait_ready=clock+maxf(1.0,skill.cooldown)
	actor.energy-=skill.mana_cost
	_perform(actor,skill,friends,foes)

func _perform(actor: Dictionary, skill: Dictionary, friends: Array, foes: Array) -> void:
	actor.spell_texture=spell_texture(skill.vfx_asset)
	actor.spell_cell=skill.vfx_cell
	actor.motion=skill.animation_id
	actor.motion_start=clock
	if skill.skill_slot>1: _play_note(skill.get("sfx_id",""))
	actor.anim_pose=2 if skill.skill_slot==1 else 4
	actor.anim_until=clock+(.26 if skill.skill_slot==1 else .5)
	Techniques.run(self,skill,actor,friends,foes)
	if skill.skill_slot>1:
		_flash(actor.pos,actor.pos,actor.color,skill.name,.55)

func spell_texture(path:String) -> Texture2D:
	if not spell_cache.has(path): spell_cache[path]=load(path)
	return spell_cache[path]

func _play_note(id:String) -> void:
	if not Notes.has(id) or not is_inside_tree() or DisplayServer.get_name()=="headless": return
	if not notes.has(id): notes[id]=Sound.tone({"frequency":Notes[id],"tail":.16,"wave":"chime"})
	var channel:AudioStreamPlayer
	for available in channels:
		if not available.playing: channel=available; break
	if not channel:
		if channels.size()>=3: return
		channel=AudioStreamPlayer.new()
		channel.volume_db=-20
		add_child(channel)
		channels.append(channel)
	channel.stream=notes[id]
	channel.play()

func _damage(actor: Dictionary, target: Dictionary, amount: float, special := false) -> void:
	if preview_crit and randf()<.25: amount*=1.5
	if actor.states.has("weaken"): amount *= 1.0-float(Techniques.BALANCE.data.attack_change)
	if target.states.has("expose"): amount *= 1.0+float(Techniques.BALANCE.data.defense_change)
	var dealt := take_hit(target, amount)
	if clock >= float(target["anim_until"]):
		target["anim_pose"] = 5
		target["anim_until"] = clock + 0.28
	target["flash_until"] = clock + 0.08
	var is_ally := not String(target["job"]).is_empty()
	target["lunge_x"] = -7.0 if is_ally else 7.0
	_spawn_vfx(actor, target, false, special)
	_flash(actor["pos"], target["pos"], actor["color"], str(roundi(dealt)) + ("!" if special else ""), 0.52 if special else 0.30)

func take_hit(target: Dictionary, amount: float) -> float:
	var absorbed := minf(float(target.shield), amount)
	target.shield -= absorbed
	var dealt := pacing.health_damage(target.side, target.hp, amount - absorbed)
	target.hp -= dealt
	if target.hp <= 0: target.fall_time = clock
	return dealt

func _heal(actor: Dictionary, target: Dictionary, amount: float) -> void:
	var restored := minf(amount, float(target["max_hp"]) - float(target["hp"]))
	_spawn_vfx(actor, target, true, true)
	if restored >= 1.0:
		target["hp"] += restored
		_flash(actor["pos"], target["pos"], Color("#77eec0"), "+" + str(roundi(restored)), 0.52)

func _spawn_vfx(actor: Dictionary, target: Dictionary, heal: bool, special: bool) -> void:
	var job := String(actor["job"])
	var enemy_kind := String(actor.get("enemy_kind", ""))
	var sheet := HeroArt.vfx_sheet(job, heal, enemy_kind)
	var travel := (not heal) and (job == "Archer" or (job == "Mage" and not special) or enemy_kind == "ranged")
	var sky_drop := (not heal) and job == "Mage" and special
	var life := 0.22 if travel else (0.42 if special else 0.30)
	var vscale := 0.42 if special else 0.28
	if enemy_kind == "boss":
		vscale = 0.50 if special else 0.34
	var sprite:=reuse_effect(vfx_sprites,recycled_vfx,96)
	sprite.merge({
		"sheet": sheet,
		"spell_texture":actor.get("spell_texture"), "cell":actor.get("spell_cell",[]),
		"emblem": JOB_EMBLEMS.get(job,-1) if heal or job!="Priest" else -1,
		"from": Vector2(actor["pos"]) + Vector2(0, -14),
		"to": Vector2(target["pos"]) + Vector2(0, -14),
		"age": 0.0,
		"life": life,
		"travel": travel,
		"drop_y": 36.0 if sky_drop else 0.0,
		"scale": vscale,
		"flip_x": enemy_kind == "ranged",
		"tint": Color("#88e6ff") if enemy_kind == "ranged" else Color.WHITE,
	},true)

func _flash(from: Vector2, to: Vector2, color: Color, caption: String, lifetime: float) -> void:
	var label:=reuse_effect(effects,recycled_labels,64)
	label.merge({"from": from, "to": to, "color": color, "caption": caption, "life": lifetime, "total": lifetime},true)

func reuse_effect(live:Array[Dictionary],free:Array[Dictionary],limit:int) -> Dictionary:
	var record:Dictionary={}
	if not free.is_empty(): record=free.pop_back()
	elif live.size()>=limit: record=live.pop_front()
	live.append(record)
	return record

func field_transform() -> Transform2D:
	var k:=minf(size.x/FIELD.x,size.y/FIELD.y)
	return Transform2D(0,Vector2.ONE*k,0,(size-FIELD*k)*.5)

func _draw() -> void:
	var src:=arena_texture.get_size()
	var crop:=size/maxf(.001,maxf(size.x/src.x,size.y/src.y))
	draw_texture_rect_region(arena_texture,Rect2(Vector2.ZERO,size),Rect2((src-crop)*.5,crop))
	draw_set_transform_matrix(field_transform())
	var font := ThemeDB.fallback_font
	var actors := allies + enemies
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].y < b["pos"].y)
	for actor in actors:
		_draw_actor(actor, font)
	for effect in effects:
		var opacity: float = effect["life"] / effect["total"]
		var tint: Color = effect["color"]
		tint.a = opacity * 0.88
		var to: Vector2 = effect["to"]
		if effect["from"] != to:
			draw_line(effect["from"], to, Color(tint.r, tint.g, tint.b, tint.a * 0.55), 1.8, true)
		draw_arc(to, 13.0 + 14.0 * (1.0 - opacity), 0, TAU, 24, tint, 1.1, true)
		draw_string(font, to + Vector2(-10, -32 - 22 * (1.0 - opacity)), effect["caption"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
	for vfx in vfx_sprites:
		var p: float = clampf(float(vfx["age"]) / float(vfx["life"]), 0.0, 1.0)
		var frame := mini(3, int(p * 4.0))
		var center: Vector2 = vfx["from"].lerp(vfx["to"], p) if vfx["travel"] else vfx["to"] + Vector2(0, -float(vfx["drop_y"]) * (1.0 - p))
		var box_size := Vector2(256, 256) * float(vfx["scale"])
		var draw_size := Vector2(-box_size.x if vfx["flip_x"] else box_size.x, box_size.y)
		var dest := Rect2(center - box_size * 0.5, draw_size)
		var vtint: Color = vfx["tint"]
		vtint.a = (1.0 - p) * 3.5 if p > 0.72 else 1.0
		if vfx.get("spell_texture") != null:
			var tex:Texture2D=vfx.spell_texture
			var dim:=tex.get_size()/Vector2(7,3)
			var source:=Rect2(Vector2(vfx.cell[0],vfx.cell[1])*dim,dim)
			var extent:Vector2=box_size*(.53+.45*sin(p*PI))
			draw_texture_rect_region(tex,Rect2(center-extent*.5,extent),source,vtint)
		elif int(vfx["emblem"])>=0:
			var tile: int = vfx["emblem"]
			var width := box_size.x * (.52 + .16 * sin(p * PI))
			draw_texture_rect_region(EMBLEMS, Rect2(center-Vector2.ONE*width/2,Vector2.ONE*width),Rect2(tile%3*320,floori(tile/3.0)*320,320,320),vtint)
		else:
			draw_texture_rect_region(vfx["sheet"], dest, Rect2(frame * 256, 0, 256, 256), vtint)
	if not cutin.is_empty():
		_draw_cutin(font)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not casting_boss.is_empty():
		var remaining := maxf(0,cast_deadline-clock)
		var width := minf(size.x, 248)
		var left := size.x-width
		var top := 48.0 if size.x < 600 else 0.0
		draw_rect(Rect2(left,top,width,28),Color("#41212cef"))
		draw_rect(Rect2(left,top+25,width*clampf(remaining/float(boss_move.seconds),0,1),3),Color("#ffab77"))
		draw_string(font,Vector2(left+6,top+18),"%s · %.1f" % [boss_move.name,remaining],HORIZONTAL_ALIGNMENT_CENTER,width-12,14,Color("#fff0c8"))
	var stamp:="%s · %02ds" % [status,floori(played_seconds)]
	var width:=minf(size.x,font.get_string_size(stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+16)
	draw_rect(Rect2(0,size.y-22,width,22),Color("#132632dc"))
	draw_string(font,Vector2(8,size.y-6),stamp,HORIZONTAL_ALIGNMENT_LEFT,width-12,13,Color("#f5dab4"))

func _draw_cutin(font: Font) -> void:
	var p: float = 1.0 - float(cutin["life"]) / float(cutin["total"])
	var alpha := clampf(p / 0.15, 0.0, 1.0) if p < 0.15 else clampf((1.0 - p) / 0.22, 0.0, 1.0)
	var slide := -22.0 * (1.0 - minf(1.0, p / 0.16))
	var accent: Color = cutin["color"]
	var box := Rect2(18 + slide, 40, 224, 48)
	draw_rect(box, Color(0.06, 0.15, 0.21, 0.90 * alpha))
	draw_rect(box, Color(accent.r, accent.g, accent.b, 0.95 * alpha), false, 1.6)
	var portrait: Texture2D = cutin.get("portrait")
	if portrait != null:
		draw_texture_rect(portrait, Rect2(24 + slide, 44, 40, 40), false, Color(1, 1, 1, alpha))
	var icon: Texture2D = cutin.get("icon")
	if icon != null:
		draw_texture_rect(icon, Rect2(68 + slide, 48, 32, 32), false, Color(1, 1, 1, alpha))
	draw_string(font, Vector2(106 + slide, 60), String(cutin["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.97, 0.85, 0.55, alpha))
	draw_string(font, Vector2(106 + slide, 77), String(cutin["skill"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.88, 0.98, 0.95, alpha))

func _draw_actor(actor: Dictionary, font: Font) -> void:
	if actor.hp<=0 and (not actor.has("fall_time") or clock-actor.fall_time>.4): return
	var pos: Vector2 = actor["pos"]
	var tint: Color = actor["color"]
	var is_ally := not String(actor["job"]).is_empty()
	var is_boss := String(actor.get("enemy_kind", "")) == "boss"
	var radius := 19.0 if is_boss else (15.0 if actor["gender"] == "Nữ" else 16.0)
	var draw_pos := pos + Vector2(float(actor["lunge_x"]), 0)
	draw_circle(draw_pos + Vector2(0, 7), radius + 4, Color("#080d17"), true, -1.0, true)
	if active and is_same(actor,focus_target):
		draw_arc(draw_pos+Vector2(0,3),radius+8,0,TAU,40,Color("#ffe28d"),2.5,true)
	if actor["shield"] > 0.0 or actor["tier"] > 1:
		draw_arc(draw_pos, radius + 4 + actor["tier"], 0, TAU, 24, tint.darkened(0.15), 1.5, true)

	var frame := 0
	if clock < float(actor["anim_until"]):
		frame = int(actor["anim_pose"])
	elif clock < float(actor["moving_until"]):
		frame = 1
	var bob := -absf(sin(clock * 14.0)) * 3.2 if frame == 1 else sin(clock * 3.6 + pos.x * 0.05) * 1.4
	var sheet: Texture2D = actor.get("sheet")
	if sheet != null:
		var sprite_dim := (104.0 if is_boss else 84.0) * (1.13 if size.y<235 else 1.0)
		var sprite_size := Vector2(sprite_dim, sprite_dim)
		var feet := draw_pos + Vector2(0, 20 + bob)
		var mod := Color(1.5, 1.5, 1.5, 1.0) if clock < float(actor["flash_until"]) else Color.WHITE
		if actor.get("still",false):
			var dim:=sheet.get_size()
			dim *= (sprite_dim*.92)/maxf(dim.x,dim.y)
			draw_set_transform_matrix(field_transform()*Motion.pose(actor,clock,feet))
			draw_texture_rect(sheet,Rect2(-dim*Vector2(.5,1),dim),false,mod)
			draw_set_transform_matrix(field_transform())
		else:
			draw_texture_rect_region(sheet, Rect2(feet - sprite_size * Vector2(0.5, 0.94), sprite_size), Rect2(frame * 256, 0, 256, 256), mod)
	else:
		draw_circle(draw_pos, radius, tint.darkened(0.58), true, -1.0, true)
		draw_arc(draw_pos, radius, 0, TAU, 28, tint, 1.6, true)

	var shown:=0
	for state in actor.states:
		if shown>=3: break
		if not Techniques.BALANCE.data.status_icons.has(state): continue
		if not status_icons.has(state):
			var loc:Array=Techniques.BALANCE.data.status_icons[state]
			var tx:=AtlasTexture.new()
			tx.atlas=load("res://art/expedition/icons/%s.webp" % loc[0])
			var cell:=tx.atlas.get_size()/Vector2(7,9)
			tx.region=Rect2(Vector2(loc[1],loc[2])*cell,cell)
			status_icons[state]=tx
		var at:=draw_pos+Vector2(-18+shown*13,-55)
		draw_texture_rect(status_icons[state],Rect2(at,Vector2(12,12)),false)
		draw_rect(Rect2(at+Vector2(0,12),Vector2(minf(1,actor.states[state].left/3)*12,1)),tint)
		shown+=1

	if actor.get("is_player", false):
		draw_circle(draw_pos + Vector2(-23, 24), 2.5, Color("#f5cc83"), true, -1.0, true)
	if actor.has("rank_index"):
		var caption := Routes.badge(actor)
		var origin := draw_pos + Vector2(-45, 45)
		draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 90, 11, 3, Color("#10192c"))
		draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 90, 11, Color("#ffeabc"))
	var health_color := Color("#73dfbd") if is_ally else Color("#ff7889")
	draw_rect(Rect2(draw_pos + Vector2(-18, 22), Vector2(36, 4)), Color("#060c13"))
	draw_rect(Rect2(draw_pos + Vector2(-18, 22), Vector2(36 * float(actor["hp"]) / actor["max_hp"], 4)), health_color)
	draw_rect(Rect2(draw_pos + Vector2(-18, 28), Vector2(36 * float(actor["energy"]) / 100.0, 2)), Color("#f6d287"))

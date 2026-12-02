extends RefCounted

const BOOK = preload("res://data/skills/expedition.json")
const BALANCE = preload("res://data/characters/expedition-balance.json")
const GOOD := ["heal", "ward", "charge", "haste", "cleanse"]
const HARMFUL := ["burn","poison","bleed","slow","expose","weaken","stun","mark"]

static func select_targets(key: String, actor: Dictionary, friends: Array, foes: Array, preferred := {}) -> Array:
	if key == "self": return [actor]
	if key == "nearest" and preferred.get("hp",0) > 0: return [preferred]
	var friendly := key in ["ally","front","rear","team"]
	var pool: Array = (friends if friendly else foes).filter(func(a): return a.hp > 0)
	if pool.is_empty() or key == "team": return pool
	pool.sort_custom(func(a,b):
		match key:
			"ally","wounded": return a.hp/a.max_hp < b.hp/b.max_hp
			"strong": return a.hp > b.hp
			"front": return a.pos.x > b.pos.x
			"rear": return a.pos.x < b.pos.x
			"marked":
				if a.states.has("mark") != b.states.has("mark"): return a.states.has("mark")
			"far","line": return actor.pos.distance_squared_to(a.pos) > actor.pos.distance_squared_to(b.pos)
		return actor.pos.distance_squared_to(a.pos) < actor.pos.distance_squared_to(b.pos))
	return pool.slice(0,2 if key in ["pair","line"] else 1)

static func meets(condition: String, target: Dictionary) -> bool:
	match condition:
		"marked": return target.states.has("mark")
		"unmarked": return not target.states.has("mark")
		"wounded": return target.hp/target.max_hp <= .5
		"healthy": return target.hp/target.max_hp > .5
		"shielded": return target.shield > 0
		"unshielded": return target.shield <= 0
		"energized": return target.energy >= 50
	return condition.is_empty()

static func run(arena, skill: Dictionary, actor: Dictionary, friends: Array, foes: Array) -> void:
	if not skill.is_enabled or actor.hp <= 0: return
	if float(skill.proc_chance) < 1 and randf() >= float(skill.proc_chance): return
	var cfg: Dictionary = BALANCE.data
	var mastery := preload("res://game/guild/catalog.gd").skill_multiplier(actor.get("skill_levels",{}),skill.skill_id)
	actor.last_skill = skill.skill_id
	var preferred: Dictionary = arena.focus_target if actor.get("side",1) == 0 else {}
	for effect in skill.effects:
		for t in select_targets(effect.target,actor,friends,foes,preferred):
			if not meets(effect.get("condition",""),t): continue
			var force: float = actor.atk * effect.power * cfg.battle_force_scale * mastery
			match effect.module:
				"strike","siphon","spend":
					if effect.module == "spend" and t.states.has("mark"):
						force *= 1 + .45 * t.states.mark.stacks
						t.states.erase("mark")
					var hp_before: float = t.hp
					for hit in clampi(int(skill.hit_count),1,5):
						if t.hp > 0: arena._damage(actor,t,force,skill.skill_slot==3)
					if effect.module == "siphon": arena._heal(actor,actor,(hp_before-t.hp)*.45)
				"heal": arena._heal(actor,t,force)
				"ward":
					t.shield = minf(t.max_hp*cfg.shield_cap,t.shield+force)
					t.states.ward={"source":actor.get("character_id",""),"left":float(effect.get("duration",cfg.status_duration))*mastery,"stacks":1,"force":force,"tick":1.0}
				"charge": t.energy = minf(100,t.energy+12*effect.power*mastery)
				"drain": t.energy = maxf(0,t.energy-18*effect.power*mastery)
				"purge": t.shield = 0
				"cleanse":
					for tag in HARMFUL: t.states.erase(tag)
				_:
					var old: Dictionary=t.states.get(effect.module,{})
					t.states[effect.module]={"source":actor.get("character_id",""),"force":force,
						"left":float(effect.get("duration",.6 if effect.module=="stun" else cfg.status_duration))*mastery,
						"stacks":mini(int(effect.get("stack_cap",cfg.status_stack_cap)),int(old.get("stacks",0))+1),
						"tick":float(old.get("tick",cfg.tick_interval))}
			if effect.module not in ["strike","heal","siphon","spend"]:
				arena._spawn_vfx(actor,t,effect.module in GOOD,skill.skill_slot==3)

static func tick(arena, actor: Dictionary, dt: float) -> void:
	for key in actor.states.keys():
		var state: Dictionary = actor.states[key]
		var active_time := minf(dt,state.left)
		state.left -= dt
		if key in ["burn","poison","bleed"]:
			state.tick -= active_time
			if state.tick <= .0001 and actor.hp>0:
				state.tick += BALANCE.data.tick_interval
				var damage:float=state.force*state.stacks*BALANCE.data.status_power
				var dealt:float=arena.take_hit(actor,damage)
				arena._flash(actor.pos,actor.pos,Color("#e9a779"),str(roundi(dealt)),.36)
		if state.left <= 0:
			if key=="ward": actor.shield=0
			actor.states.erase(key)

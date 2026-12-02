extends RefCounted

signal event_received(event: Dictionary)

const Jobs = preload("res://game/jobs.gd")
const BOUNDS := Rect2(38, 95, 920, 330)
const STEP := 1.0 / 30.0
var book
var units: Array = []
var pending: Array = []
var blocked: Array[Rect2] = []
var clock := 0.0
var pacing := preload("res://game/battle_pacing.gd").new()
var tick := 0
var serial := 0
var auto := true
var sandbox := false
var ended := false
var focus := -1
var rng := RandomNumberGenerator.new()

func _init(catalog) -> void:
	book = catalog

func start(preview := false, selected := "", seed_value := 117) -> void:
	pacing.reset()
	units.clear()
	pending.clear()
	clock = 0
	tick = 0
	serial = 0
	ended = false
	focus = -1
	sandbox = preview
	rng.seed = seed_value
	var crew := ["swordsman-female","kael","orin","lyra","nera","sable"]
	if preview:
		crew = [selected]
	for side in 2:
		for i in crew.size():
			var id: String = crew[i]
			var hero: Dictionary = book.heroes[id]
			var job: Dictionary = book.jobs[hero.job]
			var stats: Dictionary = Jobs.JOBS[hero.job]
			var point := Vector2([334,302,170,105,197,260][i], [224,332,171,271,367,398][i])
			if preview:
				point = Vector2(375,270)
			if side == 1:
				point.x = 1000 - point.x
				point.y += 8
			var hp := float(stats.hp) * 6
			pacing.health[side] += hp
			units.append({"id":units.size(),"hero":id,"side":side,"pos":point,"home":point,"facing":1 if side == 0 else -1,"hp":hp,"max_hp":hp,"power":stats.atk,"speed":stats.speed,"reach":job.reach,"rage":100.0 if preview else 64.0,"busy":0.0,"ready":0.0,"cool":{},"statuses":{},"basic_count":0,"casts":0,"wounds":0,"cycle":0,"moving":false,"cast_serial":-1,"hidden":false})
			var u: Dictionary = units.back()
			for n in range(1,4):
				u.cool[hero.skills[n]] = 1.0 + n*0.9 + i*0.18

func emit_event(kind: String, source: int, target: int, skill := "", extra := {}) -> void:
	var e := {"kind":kind,"source":source,"target":target,"skill":skill,"time":clock}
	e.merge(extra)
	event_received.emit(e)

func living(id: int) -> bool:
	return id >= 0 and id < units.size() and units[id].hp > 0

func disabled(u: Dictionary) -> bool:
	return u.statuses.has("stun") or u.statuses.has("freeze")

func amount(u: Dictionary, key: String) -> float:
	return float(book.statuses[key].value) * int(u.statuses[key].stacks) if u.statuses.has(key) else 0.0

func candidates(u: Dictionary, allied: bool) -> Array:
	return units.filter(func(v): return v.hp > 0 and ((u.side == v.side) == allied))

func primary(u: Dictionary, rule: String) -> int:
	if rule == "self":
		return u.id
	var allies := rule in ["weak_ally","allies"]
	var pool := candidates(u, allies)
	if pool.is_empty():
		return -1
	if not allies and u.side == 0 and living(focus) and units[focus].side != u.side and rule != "backline":
		return focus
	pool.sort_custom(func(a,b):
		if allies:
			return float(a.hp)/a.max_hp < float(b.hp)/b.max_hp
		if rule == "backline":
			var ap := ["Priest","Mage"].find(book.heroes[a.hero].job)
			var bp := ["Priest","Mage"].find(book.heroes[b.hero].job)
			ap = ap if ap >= 0 else 2
			bp = bp if bp >= 0 else 2
			if ap != bp: return ap < bp
			if a.power != b.power: return a.power > b.power
			if a.hp != b.hp: return a.hp < b.hp
		return u.pos.distance_squared_to(a.pos) < u.pos.distance_squared_to(b.pos))
	return pool[0].id

func targets(u: Dictionary, anchor: int, rule: String) -> Array:
	if rule in ["self","weak_ally","nearest","backline"]:
		return [units[anchor]]
	var pool := candidates(u, rule == "allies")
	if rule == "chain":
		pool.sort_custom(func(a,b): return units[anchor].pos.distance_squared_to(a.pos) < units[anchor].pos.distance_squared_to(b.pos))
		return pool.slice(0,3)
	if rule == "splash":
		return pool.filter(func(v): return units[anchor].pos.distance_to(v.pos) <= 145)
	if rule == "line":
		var end: Vector2 = u.pos + u.pos.direction_to(units[anchor].pos)*1050
		return pool.filter(func(v): return Geometry2D.get_closest_point_to_segment(v.pos,u.pos,end).distance_to(v.pos) <= 49)
	return pool

func safe(point: Vector2) -> bool:
	if not BOUNDS.has_point(point): return false
	for area in blocked:
		if area.grow(10).has_point(point): return false
	return true

func behind(u: Dictionary, v: Dictionary) -> Vector2:
	for dy in [0,-28,28,-48,48]:
		var p: Vector2 = v.pos + Vector2(-v.facing*48,dy)
		if safe(p) and units.all(func(other): return other.id == u.id or other.id == v.id or other.hp <= 0 or other.pos.distance_to(p) >= 16):
			return p
	return u.pos

func status(u: Dictionary, key: String, source: int) -> void:
	if key == "" or not living(u.id): return
	var spec: Dictionary = book.statuses[key]
	var old: Dictionary = u.statuses.get(key,{})
	var stacks := mini(int(old.get("stacks",0))+1, int(spec.max_stacks))
	u.statuses[key] = {"until":clock+float(spec.duration),"next":old.get("next",clock+float(spec.tick)),"stacks":stacks,"source":source,"barrier":u.max_hp*float(spec.value) if key == "shield" else 0.0}
	emit_event("status",source,u.id,"",{"status":key})

func damage(source: int, victim: Dictionary, value: float, skill: String) -> void:
	if not living(victim.id): return
	var hit := maxf(1,value*(1.0-amount(victim,"defense")+amount(victim,"armor_break")))
	if not sandbox: hit *= float(pacing.CONFIG.data.arena_force_scale)
	if victim.statuses.has("shield"):
		var shield: Dictionary = victim.statuses.shield
		var absorbed := minf(shield.barrier, hit)
		shield.barrier -= absorbed
		hit -= absorbed
		if shield.barrier <= 0:
			victim.statuses.erase("shield")
			emit_event("expired",source,victim.id,"",{"status":"shield"})
	if not sandbox: hit = pacing.health_damage(victim.side,victim.hp,hit)
	victim.hp = maxf(0, victim.hp-hit)
	victim.wounds += 1
	victim.rage = minf(100, victim.rage+3)
	emit_event("damage",source,victim.id,skill,{"value":int(round(hit))})
	if victim.hp <= 0:
		victim.hidden = false
		victim.statuses.clear()
		emit_event("death",source,victim.id)

func heal(source: int, victim: Dictionary, value: float, skill: String) -> void:
	if not living(victim.id): return
	var gain := minf(value,victim.max_hp-victim.hp)
	victim.hp += gain
	emit_event("heal",source,victim.id,skill,{"value":int(round(gain))})

func passive_ready(u: Dictionary, trigger: String) -> bool:
	match trigger:
		"under_attack": return u.wounds >= 2
		"low_hp": return u.hp < u.max_hp*.72
		"third_cast": return u.casts >= 3
		"ally_wounded":
			var a := primary(u,"weak_ally")
			return living(a) and units[a].hp < units[a].max_hp*.8
		"third_basic": return u.basic_count >= 3
		"second_basic": return u.basic_count >= 2
	return false

func cast(id: int, slot: int, isolated := false) -> bool:
	if ended or not living(id) or slot < 0 or slot >= 6: return false
	var u: Dictionary = units[id]
	var key: String = book.heroes[u.hero].skills[slot]
	var s: Dictionary = book.skills[key]
	if not isolated:
		if disabled(u) or u.busy > clock or u.cool.get(key,0.0) > clock or u.rage < s.energy_cost: return false
		if u.statuses.has("silence") and slot != 0: return false
		if s.type == "passive" and not passive_ready(u,s.trigger): return false
	var target := primary(u,s.target)
	if not living(target): return false
	serial += 1
	u.cast_serial = serial
	u.busy = clock + float(s.duration)
	u.cool[key] = clock+float(s.cooldown)/(1.0+amount(u,"haste"))
	u.rage = clampf(u.rage-float(s.energy_cost)+(8 if slot == 0 else 4),0,100)
	if slot == 0: u.basic_count += 1
	if slot in [1,2,3]: u.casts += 1
	if s.type == "passive":
		match s.trigger:
			"under_attack": u.wounds = 0
			"third_basic","second_basic": u.basic_count = 0
			"third_cast": u.casts = 0
	if slot != 4 and u.pos.x != units[target].pos.x: u.facing = signf(units[target].pos.x-u.pos.x)
	u.moving = false
	emit_event("cast",id,target,key,{"from":u.pos,"to":units[target].pos})
	var base := {"source":id,"target":target,"skill":key,"serial":serial,"origin":u.pos}
	if s.has("relocation"):
		for phase in ["depart","arrive","retreat"]:
			pending.append(base.merged({"due":clock+float(s.relocation[phase]),"phase":phase}))
	for at in s.hits:
		pending.append(base.merged({"due":clock+float(at),"phase":"hit"}))
	pending.append(base.merged({"due":clock+float(s.duration),"phase":"finish"}))
	pending.sort_custom(func(a,b): return a.due < b.due)
	return true

func resolve(e: Dictionary) -> void:
	if not living(e.source): return
	var u: Dictionary = units[e.source]
	var s: Dictionary = book.skills[e.skill]
	if u.cast_serial != e.serial: return
	if e.phase == "finish":
		u.hidden = false
		emit_event("finish",u.id,e.target,e.skill)
		return
	if e.phase == "retreat":
		u.hidden = false
		if not disabled(u) and safe(e.origin): u.pos = e.origin
		return
	if disabled(u): 
		u.hidden = false
		return
	var t: int = e.target if living(e.target) else primary(u,s.target)
	if not living(t):
		u.hidden = false
		return
	if e.phase == "depart":
		u.hidden = true
		return
	if e.phase == "arrive":
		u.hidden = false
		u.pos = behind(u,units[t])
		return
	for v in targets(u,t,s.target):
		if s.action in ["damage","blink"]:
			var power: float = u.power*float(s.coefficient)*(1+amount(u,"attack"))
			damage(u.id,v,power*(1.5 if rng.randf()<amount(u,"crit") else 1.0),e.skill)
		elif s.action == "heal":
			heal(u.id,v,u.power*float(s.coefficient),e.skill)
		status(v,s.status,u.id)

func advance() -> void:
	if ended: return
	pacing.elapsed += STEP
	tick += 1
	clock = tick*STEP
	for u in units:
		if u.hp <= 0: continue
		for key in u.statuses.keys():
			if not u.statuses.has(key): continue
			var state: Dictionary = u.statuses[key]
			if state.until < clock:
				u.statuses.erase(key)
				emit_event("expired",u.id,u.id,"",{"status":key})
			elif state.next <= clock:
				state.next += float(book.statuses[key].tick)
				var source: Dictionary = units[state.source]
				match key:
					"poison","burn": damage(source.id,u,source.power*amount(u,key),"")
					"regen": heal(source.id,u,u.max_hp*amount(u,key),"")
					"energy": u.rage = minf(100,u.rage+amount(u,key))
	while not pending.is_empty() and pending[0].due <= clock:
		resolve(pending.pop_front())
	if sandbox: return
	for u in units:
		u.moving = false
		if u.hp <= 0 or u.busy > clock or disabled(u): continue
		var t := primary(u,"nearest")
		if t < 0:
			ended = true
			emit_event("victory",u.id,u.id)
			return
		if u.pos.distance_to(units[t].pos) > u.reach:
			var p: Vector2 = u.pos.move_toward(units[t].pos,STEP*u.speed*(1-amount(u,"slow"))*(1+amount(u,"haste")))
			if safe(p): u.pos = p
			u.moving = true
			u.facing = 1 if units[t].pos.x > u.pos.x else -1
			continue
		if (u.side == 1 or auto) and cast(u.id,5): continue
		if cast(u.id,4): continue
		var used := false
		for offset in 3:
			var slot := 1+(int(u.cycle)+offset)%3
			if cast(u.id,slot):
				u.cycle = slot%3
				used = true
				break
		if not used: cast(u.id,0)

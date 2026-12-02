extends RefCounted

const RULES = preload("res://data/party/reliquary.json")
var owner_ref: WeakRef

func _init(profile) -> void:
	owner_ref = weakref(profile)

func bag() -> Dictionary:
	return owner_ref.get_ref().data.get("gem_bag",{})

func key(kind: String, level: int) -> String:
	return "%s-%d" % [kind,level]

func count(kind: String, level: int) -> int:
	return int(bag().get(key(kind,level),0))

func socket(hero: Dictionary, kind: String) -> int:
	var item: Dictionary = owner_ref.get_ref().crew.item(hero.get("accessory_id",""))
	return int(item.get("sockets",{}).get(kind,0))

func change(id: String, action: String, kind: String, level: int) -> Dictionary:
	var p = owner_ref.get_ref()
	var h: Dictionary = p.crew.hero(id)
	var rules: Dictionary = RULES.data
	var fail := {"ok":false,"message":"Điều kiện đã thay đổi. Kiểm tra vật phẩm và nguyên liệu."}
	if h.is_empty(): return fail
	var before: Dictionary = p.data.duplicate(true)
	if action == "relic":
		if level != int(h.get("relic_level",0)) or level < 0 or level >= rules.relic.costs.size(): return fail
		var price := int(rules.relic.costs[level])
		if p.data.materials < price: return fail
		p.data.materials -= price
		h.relic_level = level + 1
		return p.crew.commit(before)
	if not rules.gems.has(kind) or level < 1 or level > rules.max_gem_level: return fail
	var stock := bag().duplicate()
	var code := key(kind,level)
	var owned := count(kind,level)
	var item: Dictionary = p.crew.item(h.get("accessory_id",""))
	match action:
		"craft":
			if level != 1 or p.data.materials < rules.gem_cost: return fail
			p.data.materials -= int(rules.gem_cost)
			stock[code] = owned + 1
		"merge":
			if owned < rules.merge_count or level >= rules.max_gem_level: return fail
			stock[code] = owned - int(rules.merge_count)
			stock[key(kind,level+1)] = count(kind,level+1) + 1
		"set","remove":
			if item.is_empty(): return fail
			var old := socket(h,kind)
			if action == "set" and (owned < 1 or old == level): return fail
			if action == "remove" and old != level: return fail
			var slots: Dictionary = item.get("sockets",{}).duplicate()
			if old > 0: stock[key(kind,old)] = count(kind,old) + 1
			if action == "set":
				slots[kind] = level
				stock[code] = owned - 1
			else: slots.erase(kind)
			item.sockets = slots
		"auto":
			if item.is_empty(): return fail
			var slots: Dictionary = item.get("sockets",{}).duplicate()
			var changed := false
			for type in rules.gems:
				var old := socket(h,type)
				for grade in range(int(rules.max_gem_level),old,-1):
					if count(type,grade) < 1: continue
					stock[key(type,grade)] = count(type,grade)-1
					if old > 0: stock[key(type,old)] = count(type,old)+1
					slots[type] = grade
					changed = true
					break
			if not changed: return fail
			item.sockets = slots
		_: return fail
	p.data.gem_bag = stock
	return p.crew.commit(before)

# Per victorious campaign encounter. Bonus values are flat rewards per participating hero.
func add_spoils(reward: Dictionary, participants: Array) -> void:
	var p = owner_ref.get_ref()
	var seen := {}
	for id in participants:
		if id == "" or seen.has(id): continue
		seen[id] = true
		var h: Dictionary = p.crew.hero(id)
		if h.is_empty(): continue
		for kind in RULES.data.gems:
			var stat: String = RULES.data.gems[kind].stat
			reward[stat] += socket(h,kind)
		reward.materials += int(h.get("relic_level",0))

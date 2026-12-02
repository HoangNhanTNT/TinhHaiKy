extends RefCounted

const Catalog = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
const PLAYER := "player"
var owner_ref: WeakRef

func _init(profile) -> void:
	owner_ref = weakref(profile)

func slots_meta() -> Array:
	var cells := []
	for line in Catalog.progression.lines:
		for y in line.y:
			cells.append({"line":line.name, "position":Vector2(line.x,y)})
	return cells

func empty() -> Array:
	var slots := []
	slots.resize(slots_meta().size())
	slots.fill("")
	return slots

func preference(hero: Dictionary) -> Array:
	var lines: Array = Catalog.progression.lines
	var first := 0
	if Jobs.JOBS[hero.job].reach > 100: first = lines.size()-1
	elif hero.job == "Rogue": first = mini(1,lines.size()-1)
	var result := []
	for line in lines.size(): result.append(line)
	result.sort_custom(func(a,b): return absi(a-first)<absi(b-first) or (absi(a-first)==absi(b-first) and a<b))
	return result

func place(slots: Array, id: String, only_preferred := false) -> bool:
	var profile = owner_ref.get_ref()
	var priorities := preference(profile.crew.hero(id))
	if only_preferred: priorities.resize(1)
	var meta := slots_meta()
	for line in priorities:
		for cell in slots.size():
			if slots[cell]=="" and meta[cell].line==Catalog.progression.lines[line].name:
				slots[cell]=id
				return true
	return false

func migrate(data: Dictionary) -> void:
	if not data.has("formations"):
		var initial := empty()
		place(initial,PLAYER)
		for index in data.get("formation",[]):
			if typeof(index)==TYPE_INT and index>=0 and index<data.recruits.size():
				var id: String = data.recruits[index].guild_id
				if id not in initial: place(initial,id)
		data.formations = {"1":initial}
		data.active_formation = "1"
	data.erase("formation")
	for n in int(Catalog.progression.presets):
		var key := str(n+1)
		if not data.formations.get(key) is Array:
			data.formations[key]=empty()
			place(data.formations[key],PLAYER)
		elif not valid(data.formations[key]):
			var old: Array = data.formations[key]
			var repaired := empty()
			for i in mini(old.size(),repaired.size()):
				if old[i] is String and old[i]!="" and old[i] not in repaired and not owner_ref.get_ref().crew.hero(old[i]).is_empty():
					repaired[i]=old[i]
			if PLAYER not in repaired:
				if "" not in repaired: repaired[-1]=""
				place(repaired,PLAYER)
			data.formations[key]=repaired
	if str(data.get("active_formation","")).to_int() not in range(1,int(Catalog.progression.presets)+1): data.active_formation="1"

func active() -> Array:
	var data: Dictionary = owner_ref.get_ref().data
	return data.formations[data.active_formation]

func valid(slots: Array) -> bool:
	if slots.size()!=slots_meta().size() or slots.count(PLAYER)!=1: return false
	var seen := {}
	for id in slots:
		if id=="": continue
		if not id is String or seen.has(id) or owner_ref.get_ref().crew.hero(id).is_empty(): return false
		seen[id]=true
	return true

func assign(slots: Array, id: String, target: int) -> bool:
	if target<0 or target>=slots.size() or owner_ref.get_ref().crew.hero(id).is_empty(): return false
	var previous := slots.find(id)
	if slots[target]==PLAYER and previous<0: return false
	if previous>=0: slots[previous]=slots[target]
	slots[target]=id
	return true

func suggested() -> Array:
	var crew = owner_ref.get_ref().crew
	var ids: Array = crew.sorted_ids({}, "power", false)
	ids.erase(PLAYER)
	var slots := empty()
	place(slots,PLAYER)
	for id in ids: place(slots,id,true)
	for id in ids:
		if id not in slots: place(slots,id)
	return slots

func save(key: String, slots: Array, activate: bool) -> Dictionary:
	var profile = owner_ref.get_ref()
	if not profile.data.formations.has(key) or not valid(slots):
		return {"ok":false,"message":"Đội hình cần một nhân vật chính và các đồng đội khác nhau."}
	var before: Dictionary = profile.data.duplicate(true)
	profile.data.formations[key] = slots.duplicate()
	if activate: profile.data.active_formation=key
	return profile.crew.commit(before)

func power(slots: Array) -> int:
	var total := 0
	for id in slots:
		if id!="": total+=Catalog.power(owner_ref.get_ref().crew.combat_record(id))
	return total

func power_factor(slots: Array) -> float:
	var base := 0
	for id in slots:
		if id != "": base += Catalog.base_power(owner_ref.get_ref().crew.hero(id))
	return float(power(slots)) / base if base > 0 else 0.0

func snapshot() -> Array:
	var slots := active()
	if not valid(slots): return []
	var result := []
	var meta := slots_meta()
	for id in [PLAYER]+slots.filter(func(value): return value!="" and value!=PLAYER):
		var record: Dictionary = owner_ref.get_ref().crew.combat_record(id).duplicate(true)
		record.battle_position=meta[slots.find(id)].position
		record.character_id=id
		result.append(record)
	return result

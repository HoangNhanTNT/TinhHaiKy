extends RefCounted

signal changed
const Catalog = preload("res://game/guild/catalog.gd")
const Player := "player"
var owner_ref: WeakRef

func _init(profile) -> void:
	owner_ref = weakref(profile)

func gear_copy(item: String) -> Dictionary:
	return {"id":Crypto.new().generate_random_bytes(12).hex_encode(),"name":item}

func migrate(data: Dictionary) -> void:
	var first_seen := {}
	for batch in data.guild.history:
		for result in batch.results:
			if result["new"] and not first_seen.has(result.id): first_seen[result.id]=batch.time
	for record in data.recruits:
		if not record.has("guild_id"): record.guild_id = "legacy-"+Crypto.new().generate_random_bytes(8).hex_encode()
		record.get_or_add("experience",0)
		record.get_or_add("is_new",false)
		record.get_or_add("acquired_at",first_seen.get(record.guild_id,0))
	for i in data.gear.size():
		if data.gear[i] is String: data.gear[i]=gear_copy(data.gear[i])
	if data.has("equipped"):
		for item in data.gear:
			if item.name==data.equipped:
				data.hero.accessory_id=item.id
				break
		data.erase("equipped")

func initialize_recruit(record: Dictionary) -> void:
	record.experience=0
	record.acquired_at=int(Time.get_unix_time_from_system())
	record.is_new=true

func hero(id: String) -> Dictionary:
	var profile = owner_ref.get_ref()
	if id==Player: return profile.data.hero
	var index: int = profile.guild.roster_index(id)
	return profile.data.recruits[index] if index>=0 else {}

func ids() -> Array:
	var result := [Player]
	for h in owner_ref.get_ref().data.recruits: result.append(h.guild_id)
	return result

func commit(before: Dictionary) -> Dictionary:
	var profile = owner_ref.get_ref()
	if profile.save_profile()!=OK:
		profile.data=before
		return {"ok":false,"message":"Chưa thể lưu thay đổi. Vui lòng thử lại."}
	changed.emit()
	return {"ok":true}

func mark_seen(id: String) -> Dictionary:
	var h := hero(id)
	if not h.get("is_new",false): return {"ok":true}
	var before: Dictionary = owner_ref.get_ref().data.duplicate(true)
	h.is_new=false
	return commit(before)

static func exp_goal(level: int) -> int:
	return int(Catalog.progression.need_exp_base + (level-1)*Catalog.progression.need_exp_step)

func level_limit() -> int:
	var rule = Catalog.progression.level_limit
	if rule is String and rule=="player_level": return int(owner_ref.get_ref().data.hero.level)
	return maxi(1,int(rule))

func training(id: String, count: int) -> Dictionary:
	var h := hero(id)
	if h.is_empty() or id==Player: return {"ok":false,"message":"Nhân vật chính nhận EXP từ chiến đấu."}
	var cap := level_limit()
	var level := int(h.level)
	var xp := int(h.get("experience",0))
	var gold := 0
	var funds: int = owner_ref.get_ref().data.gold
	var steps := 0
	if count==0 or count < -1: return {"ok":false,"message":"Số cấp không hợp lệ."}
	while level<cap and (count==-1 or steps<count):
		var goal := exp_goal(level)
		var full_price := int(Catalog.progression.gold_base+Catalog.progression.gold_per_level*level)
		var price := ceili(full_price*maxi(0,goal-xp)/float(goal))
		if count==-1 and gold+price>funds: break
		gold+=price
		xp=maxi(0,xp-goal)
		level+=1
		steps+=1
	var complete := steps>0 and (count==-1 or steps==count)
	var message := ""
	if not complete: message="Đồng đội đã chạm giới hạn cấp của nhân vật chính." if h.level>=cap or (count>0 and count>cap-h.level) else "Chưa đủ vàng để nâng cấp."
	elif gold>funds: message="Cần %d vàng, hiện có %d." % [gold,funds]
	return {"ok":complete and gold<=funds,"message":message,"level":level,"xp":xp,"gold":gold,"steps":steps}

func train(id: String, count: int, expected_level: int) -> Dictionary:
	var h := hero(id)
	if h.get("level",0)!=expected_level: return {"ok":false,"message":"Cấp đã thay đổi. Hãy xem lại chi phí."}
	var quote := training(id,count)
	if not quote.ok: return quote
	var profile = owner_ref.get_ref()
	var before: Dictionary = profile.data.duplicate(true)
	profile.data.gold-=quote.gold
	h.level=quote.level
	h.experience=quote.xp
	return commit(before)

func reward_exp(amount: int, participants: Array) -> void:
	var share := floori(amount * float(Catalog.progression.battle_exp_share))
	for h in owner_ref.get_ref().data.recruits:
		if h.guild_id in participants: h.experience+=share
		while h.level<level_limit() and h.experience>=exp_goal(h.level):
			h.experience-=exp_goal(h.level)
			h.level+=1

func evolvable(id: String) -> bool:
	var h := hero(id)
	var price := Catalog.cost(int(h.get("evolution",0)))
	return price>0 and int(owner_ref.get_ref().data.guild.fragments.get(id,0))>=price

func item(item_id: String) -> Dictionary:
	for copy in owner_ref.get_ref().data.gear:
		if copy.id==item_id: return copy
	return {}

func wearer(item_id: String) -> String:
	if item_id!="":
		for id in ids():
			if hero(id).get("accessory_id","")==item_id: return id
	return ""

func equip(id: String, item_id: String, from_id := "") -> Dictionary:
	var h := hero(id)
	if h.is_empty() or (item_id!="" and item(item_id).is_empty()):
		return {"ok":false,"message":"Trang bị hoặc nhân vật không còn trong kho."}
	var source := wearer(item_id)
	if source!="" and source!=id and source!=from_id:
		return {"ok":false,"message":"Cần xác nhận chuyển phụ kiện từ "+str(hero(source).name)+".","from":source}
	var before: Dictionary = owner_ref.get_ref().data.duplicate(true)
	if source!="" and source!=id: hero(source).erase("accessory_id")
	h.accessory_id=item_id
	return commit(before)

# Read-only stat inputs. The inventory copy is the sole persisted source of enhancement.
func combat_record(id: String) -> Dictionary:
	var record := hero(id)
	var accessory: String = record.get("accessory_id","")
	if accessory.is_empty(): return record
	var level := int(item(accessory).get("temper",0))
	if level==0: return record
	var result := record.duplicate()
	result.equipped_temper=level
	return result

func display_hero(id: String) -> Dictionary:
	var owned := combat_record(id)
	if not owned.is_empty(): return owned
	var entry: Dictionary = Catalog.all().get(id,{})
	if entry.is_empty(): return {}
	return {"name":entry.name,"job":entry.job,"gender":entry.gender,"guild_id":id,
		"level":1,"quality":entry.rank,"tier":int(entry.job_tier),"branch":int(entry.job_branch),"evolution":Catalog.initial(entry.rank)}

func sorted_ids(filters: Dictionary, order := "power", ascending := false) -> Array:
	var selected := []
	var query := str(filters.get("search","")).strip_edges().to_lower()
	var profile = owner_ref.get_ref()
	var owned := ids()
	var pool := owned.duplicate()
	var ownership := int(filters.get("ownership",1))
	if ownership in [2,3]:
		if ownership==2: pool.clear()
		for entry in Catalog.all():
			if entry not in owned: pool.append(entry)
	for id in pool:
		var h := display_hero(id)
		var definition:Dictionary=Catalog.all().get(id,{})
		if filters.has("profession") and Catalog.JOBS.title(h)!=filters.profession: continue
		if filters.has("role") and definition.get("combat_role",Catalog.JOBS.JOBS[h.job].role)!=filters.role: continue
		var stage := ceili(int(h.get("evolution",0))/5.0)
		var active: Array=profile.formations.active()
		var on_team: bool = id in active
		if filters.has("line"):
			var line:int=floori(active.find(id)/2.0) if on_team else int(profile.formations.preference(h)[0])
			if line!=filters.line: continue
		var rank: String = h.get("quality",h.get("adventure_rank","F"))
		if not query.is_empty() and not str(h.name).to_lower().contains(query): continue
		if filters.get("rank","")!="" and rank!=filters.rank: continue
		if filters.get("job","")!="" and h.job!=filters.job: continue
		if filters.get("stage",0)!=0 and stage!=filters.stage: continue
		if filters.get("team",0)==1 and not on_team: continue
		if filters.get("team",0)==2 and on_team: continue
		if filters.get("up",false) and (id not in owned or (not evolvable(id) and not training(id,1).ok and not profile.has_recipe(int(h.get("color_grade",0))))): continue
		var key: Variant
		match order:
			"rank": key=Catalog.rules.ranks.keys().find(rank)
			"level": key=h.level
			"evolution": key=h.get("evolution",0)
			"name": key=str(h.name).to_lower()
			"received": key=h.get("acquired_at",0)
			_: key=Catalog.power(h)
		selected.append({"id":id,"key":key})
	selected.sort_custom(func(a,b):
		if a.key==b.key: return a.id<b.id
		return a.key<b.key if ascending else a.key>b.key)
	return selected.map(func(row): return row.id)

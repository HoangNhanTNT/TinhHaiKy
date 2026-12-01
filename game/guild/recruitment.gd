extends RefCounted

signal changed
const Catalog = preload("res://game/guild/catalog.gd")
const Jobs = preload("res://game/jobs.gd")
var profile
var locked := false

func _init(owner_profile) -> void:
	profile = weakref(owner_profile)

func migrate(data: Dictionary) -> void:
	if not data.has("guild"):
		data.guild = {"tickets":int(Catalog.rules.starting_tickets),"fragments":{},"history":[],"pending":{},"pity":0}
	if not data.guild.has("profile_id"):
		data.guild.profile_id = Crypto.new().generate_random_bytes(16).hex_encode()
	if not data.guild.pending.is_empty():
		data.guild.pending.profileId = data.guild.profile_id
		data.guild.pending.erase("pity")
	for companion in data.recruits:
		if companion.has("guild_id"): continue
		for item in Catalog.all().values():
			if companion.name == item.name and companion.job == item.job:
				identify(companion,item)
				break

func identify(companion: Dictionary, entry: Dictionary) -> void:
	companion.guild_id = entry.id
	companion.quality = entry.rank
	companion.evolution = Catalog.initial(entry.rank)

func state() -> Dictionary:
	return profile.get_ref().data.guild

func roster_index(id: String) -> int:
	var roster: Array = profile.get_ref().data.recruits
	for i in roster.size():
		if roster[i].get("guild_id","")==id: return i
	return -1

func fail(message: String) -> Dictionary:
	return {"ok":false,"message":message}

func commit(before: Dictionary) -> bool:
	var owner = profile.get_ref()
	if owner.save_profile()!=OK:
		owner.data = before
		return false
	changed.emit()
	return true

func exchange() -> Dictionary:
	var owner = profile.get_ref()
	var price := int(Catalog.rules.ticket_gold)
	if locked or not state().pending.is_empty(): return fail("Hãy hoàn tất lượt chiêu mộ đang chờ.")
	if owner.data.gold < price: return fail("Chưa đủ vàng để đổi Lệnh.")
	locked = true
	var before: Dictionary = owner.data.duplicate(true)
	owner.data.gold -= price
	state().tickets += 1
	var saved := commit(before)
	locked = false
	return {"ok":true} if saved else fail("Chưa lưu được giao dịch.")

func reserve(count: int) -> Dictionary:
	var owner = profile.get_ref()
	if locked: return fail("Đang chiêu mộ.")
	var g := state()
	if not g.pending.is_empty():
		locked = true
		return {"ok":true,"order":g.pending.duplicate(true)}
	if count not in [1,10]: return fail("Lượt chiêu mộ không hợp lệ.")
	if g.tickets<count: return fail("Cần %d Lệnh Chiêu Mộ. Hiện có %d." % [count,g.tickets])
	var before: Dictionary = owner.data.duplicate(true)
	locked = true
	g.pending={"id":Crypto.new().generate_random_bytes(16).hex_encode(),"count":count,"job":int(owner.data.hero.tier),"profileId":g.profile_id}
	if not commit(before):
		locked = false
		return fail("Chưa lưu được lượt chiêu mộ.")
	return {"ok":true,"order":g.pending.duplicate(true)}

func connection_failed() -> Dictionary:
	locked = false
	return fail("Chưa kết nối được Công Hội. Lệnh vẫn còn, hãy tiếp tục lượt đang chờ.")

func resolve(receipt: Dictionary) -> Dictionary:
	var owner = profile.get_ref()
	var g := state()
	var pending: Dictionary = g.pending
	if not locked or pending.is_empty():
		return fail("Không có lượt chiêu mộ đang chờ.")
	if receipt.get("id","")!=pending.id:
		locked = false
		return fail("Lượt chiêu mộ không khớp.")
	var ids = receipt.get("heroes")
	var next_pity = receipt.get("pity")
	var valid_pity: bool = typeof(next_pity) in [TYPE_INT, TYPE_FLOAT] and next_pity >= 0 and next_pity == int(next_pity)
	if not valid_pity or not ids is Array or ids.size() != pending.count or g.tickets < pending.count:
		locked=false
		return fail("Kết quả máy chủ chưa hợp lệ. Có thể thử lại.")
	for id in ids:
		if not id is String or not Catalog.all().has(id):
			locked=false
			return fail("Danh sách đồng đội cần cập nhật.")
	var before: Dictionary = owner.data.duplicate(true)
	var results: Array = []
	for id in ids:
		var entry: Dictionary = Catalog.all()[id]
		var level := Catalog.initial(entry.rank)
		var fresh := roster_index(id)<0
		var fragments := 0
		if fresh:
			var hero := Jobs.create_hero(entry.name,entry.job,entry.gender)
			identify(hero,entry)
			owner.crew.initialize_recruit(hero)
			owner.data.recruits.append(hero)
		else:
			fragments = Catalog.fragments_for(level)
			g.fragments[id] = int(g.fragments.get(id,0))+fragments
		results.append({"id":id,"rank":entry.rank,"level":level,"new":fresh,"fragments":fragments})
	g.tickets -= pending.count
	g.pending = {}
	g.pity = int(receipt.pity)
	g.history.append({"id":pending.id,"time":int(Time.get_unix_time_from_system()),"results":results})
	var saved := commit(before)
	locked=false
	return {"ok":true,"results":results} if saved else fail("Chưa lưu được kết quả. Thử lại cùng lượt này.")

func upgrade(id: String) -> Dictionary:
	var owner = profile.get_ref()
	var index := roster_index(id)
	if index<0 or locked: return fail("Chưa thể nâng đồng đội này.")
	var hero: Dictionary = owner.data.recruits[index]
	var price := Catalog.cost(hero.evolution)
	if price==0: return fail("Đã đạt 5 Mặt Trời.")
	var available := int(state().fragments.get(id,0))
	if available<price: return fail("Chưa đủ mảnh của %s." % hero.name)
	locked=true
	var before: Dictionary = owner.data.duplicate(true)
	state().fragments[id] = available-price
	hero.evolution += 1
	var saved := commit(before)
	locked=false
	return {"ok":true} if saved else fail("Chưa lưu được lần tiến hóa.")

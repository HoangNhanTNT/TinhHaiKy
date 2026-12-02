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
	data.guild.get_or_add("extra_tickets",{})
	data.guild.get_or_add("pity_pools",{})
	data.guild.get_or_add("revision",0)
	for companion in data.recruits:
		if Catalog.all().has(companion.get("guild_id","")):
			var definition:Dictionary=Catalog.all()[companion.guild_id]
			companion.tier=int(definition.job_tier)
			companion.branch=int(definition.job_branch)
			continue
		for item in Catalog.all().values():
			if companion.name == item.name and companion.job == item.job:
				identify(companion,item)
				break

func trim_history(g: Dictionary) -> void:
	var limit:=int(Catalog.rules.recruitment.history_limit)
	if g.history.size()>limit: g.history=g.history.slice(-limit)

func identify(companion: Dictionary, entry: Dictionary) -> void:
	companion.guild_id = entry.id
	companion.tier = int(entry.job_tier)
	companion.branch = int(entry.job_branch)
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

func balance(item: String) -> int:
	return int(state().tickets) if item=="standard" else int(state().extra_tickets.get(item,0))

func change_balance(item: String, delta: int) -> void:
	if item=="standard": state().tickets+=delta
	else: state().extra_tickets[item]=balance(item)+delta

func exchange(item := "standard", count := 1) -> Dictionary:
	var owner = profile.get_ref()
	if count < 1 or count > 10: return fail("Chỉ đổi từ 1 đến 10 lệnh mỗi lần.")
	if not Catalog.rules.recruitment.items.has(item): return fail("Loại Lệnh không hợp lệ.")
	var price := int(Catalog.rules.recruitment.items[item].gold) * count
	if locked or not state().pending.is_empty(): return fail("Hãy hoàn tất lượt chiêu mộ đang chờ.")
	if owner.data.gold < price: return fail("Chưa đủ vàng để đổi Lệnh.")
	locked = true
	var before: Dictionary = owner.data.duplicate(true)
	owner.data.gold -= price
	change_balance(item,count)
	var saved := commit(before)
	locked = false
	return {"ok":true} if saved else fail("Chưa lưu được giao dịch.")

func reserve(count: int, banner := "standard", chosen_job := "") -> Dictionary:
	var owner = profile.get_ref()
	if locked: return fail("Đang chiêu mộ.")
	var g := state()
	if not g.pending.is_empty():
		locked = true
		return {"ok":true,"order":g.pending.duplicate(true)}
	if count not in [1,10]: return fail("Lượt chiêu mộ không hợp lệ.")
	var definitions:Dictionary=Catalog.rules.recruitment.banners
	if not definitions.has(banner) or not definitions[banner].enabled: return fail("Banner chưa mở.")
	var item:String=definitions[banner].item
	if balance(item)<count: return fail("Cần %d %s. Hiện có %d." % [count,Catalog.rules.recruitment.items[item].name,balance(item)])
	var before: Dictionary = owner.data.duplicate(true)
	locked = true
	g.pending={"id":Crypto.new().generate_random_bytes(16).hex_encode(),"count":count,"job":int(owner.data.hero.tier),"profileId":g.profile_id,"banner":banner,"chosenJob":chosen_job,"item":item,"sequence":int(g.revision)+1}
	if not commit(before):
		locked = false
		return fail("Chưa lưu được lượt chiêu mộ.")
	return {"ok":true,"order":g.pending.duplicate(true)}

func connection_failed() -> Dictionary:
	locked = false
	return fail("Chưa kết nối được Công Hội. Lệnh vẫn còn, hãy tiếp tục lượt đang chờ.")

func reject_order() -> Dictionary:
	var owner=profile.get_ref()
	var before:Dictionary=owner.data.duplicate(true)
	state().pending={}
	var saved:=commit(before)
	locked=false
	return fail("Banner đã đóng hoặc không có đồng đội hợp lệ. Lệnh được giữ nguyên." if saved else "Chưa lưu được thay đổi. Hãy thử lại.")

func resolve(receipt: Dictionary) -> Dictionary:
	var owner = profile.get_ref()
	var g := state()
	var pending: Dictionary = g.pending
	if not locked or pending.is_empty():
		return fail("Không có lượt chiêu mộ đang chờ.")
	if receipt.get("id","")!=pending.id:
		locked = false
		return fail("Lượt chiêu mộ không khớp.")
	var banner:String=pending.get("banner","standard")
	var item:String=pending.get("item","standard")
	var picked_job:String=pending.get("chosenJob","")
	if receipt.get("banner",banner)!=banner or receipt.get("chosenJob",picked_job)!=picked_job:
		locked=false
		return fail("Kết quả không khớp banner đang chờ.")
	var ids = receipt.get("heroes")
	var next_pity = receipt.get("pity")
	var valid_pity: bool = typeof(next_pity) in [TYPE_INT, TYPE_FLOAT] and next_pity >= 0 and next_pity == int(next_pity)
	if not valid_pity or not ids is Array or ids.size() != pending.count or balance(item) < pending.count:
		locked=false
		return fail("Kết quả máy chủ chưa hợp lệ. Có thể thử lại.")
	for id in ids:
		if not id is String or not Catalog.all().has(id):
			locked=false
			return fail("Danh sách đồng đội cần cập nhật.")
	if receipt.has("picks"):
		var picks=receipt.picks
		if not picks is Array or picks.size()!=ids.size() or not receipt.get("pools") is Dictionary:
			locked=false
			return fail("Kết quả bảo hiểm chưa hợp lệ. Hãy thử lại.")
		for i in ids.size():
			if not picks[i] is Dictionary or picks[i].get("id","")!=ids[i] or not picks[i].get("pity_triggered") is String:
				locked=false
				return fail("Dữ liệu thẻ không khớp. Hãy thử lại.")
			if picks[i].has("rank") and (not Catalog.rules.ranks.has(picks[i].rank) or not (Catalog.rules.recruitment.jobs.has(picks[i].get("job_id","")) or Catalog.rules.recruitment.legacy_jobs.has(picks[i].get("job_id",""))) or int(picks[i].get("star_level",0)) not in range(1,16)):
				locked=false
				return fail("Danh mục phẩm chất và nghề cần cập nhật.")
	var before: Dictionary = owner.data.duplicate(true)
	var results: Array = []
	var metadata:Array=receipt.get("picks",[])
	for id in ids:
		var entry: Dictionary = Catalog.all()[id]
		var snap:Dictionary=metadata[results.size()] if results.size()<metadata.size() else {}
		var rank:String=snap.get("rank",entry.rank)
		var level:=int(snap.get("star_level",Catalog.initial(entry.rank)))
		var fresh := roster_index(id)<0
		var fragments := 0
		if fresh:
			var hero := Jobs.create_hero(entry.name,entry.job,entry.gender)
			identify(hero,entry)
			hero.quality=rank
			hero.evolution=level
			owner.crew.initialize_recruit(hero)
			owner.data.recruits.append(hero)
		else:
			fragments = Catalog.fragments_for(level)
			g.fragments[id] = int(g.fragments.get(id,0))+fragments
		results.append({"id":id,"rank":rank,"level":level,"new":fresh,"fragments":fragments,"job_id":snap.get("job_id",entry.job_id),"pity_triggered":snap.get("pity_triggered","")})
	change_balance(item,-int(pending.count))
	g.pending = {}
	g.pity = int(receipt.pity)
	if receipt.has("sequence"): g.revision=int(receipt.sequence)
	if receipt.has("pools"): g.pity_pools=receipt.pools
	g.history.append({"id":pending.id,"time":int(receipt.get("time",Time.get_unix_time_from_system())),"banner":banner,"chosen_job":picked_job,"results":results})
	trim_history(g)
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

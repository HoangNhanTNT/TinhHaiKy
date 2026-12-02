extends RefCounted

const Catalog = preload("res://game/guild/catalog.gd")
var owner_ref: WeakRef

func _init(profile) -> void:
	owner_ref=weakref(profile)

# count=-1 selects the highest affordable level. Even an unaffordable single
# step includes its price and preview, so the player can see what to earn.
func quote(id: String, kind: String, key: String, count := 1) -> Dictionary:
	var p=owner_ref.get_ref()
	var crew=p.crew
	var hero: Dictionary=crew.combat_record(id)
	var error := {"ok":false,"message":"Nhân vật, kỹ năng hoặc trang bị không còn khả dụng."}
	if hero.is_empty() or count not in [1,-1]: return error
	var level: int
	var rules: Dictionary
	var wearer := ""
	if kind=="skill":
		if key not in Catalog.techniques(hero): return error
		rules=Catalog.progression.skill_training
		level=int(hero.get("skill_levels",{}).get(key,rules.initial))
	elif kind=="gear":
		var item: Dictionary=crew.item(key)
		if item.is_empty(): return error
		rules=Catalog.progression.item_tempering
		level=int(item.get("temper",rules.initial))
		wearer=crew.wearer(key)
		hero=crew.combat_record(wearer if wearer!="" else id).duplicate()
		hero.accessory_id=key
		hero.equipped_temper=level
	else: return error
	if level>=int(rules.cap):
		return {"ok":false,"message":"Đã đạt cấp tối đa.","capped":true,"level":level}
	var gold:=0
	var materials:=0
	var target:=level
	while target<int(rules.cap):
		var step:=target-int(rules.initial)+1
		var next_gold:=gold+step*int(rules.gold)
		var next_materials:=materials+step*int(rules.materials)
		if target>level and (next_gold>p.data.gold or next_materials>p.data.materials): break
		target+=1
		gold=next_gold
		materials=next_materials
		if count==1 or gold>p.data.gold or materials>p.data.materials: break
	var after:=hero.duplicate(true)
	if kind=="skill": after.get_or_add("skill_levels",{})[key]=target
	else: after.equipped_temper=target
	var enough:bool=gold<=p.data.gold and materials<=p.data.materials
	return {"ok":enough,"message":"" if enough else "Chưa đủ tài nguyên.","id":id,"kind":kind,"key":key,
		"count":count,"level":level,"target":target,"gold":gold,"materials":materials,"wearer":wearer,
		"name":hero.name,"power":Catalog.power(hero),"next_power":Catalog.power(after)}

func purchase(shown: Dictionary) -> Dictionary:
	if not shown.get("ok",false): return {"ok":false,"message":"Chưa thể nâng cấp."}
	var fresh:=quote(shown.id,shown.kind,shown.key,shown.count)
	if fresh!=shown: return {"ok":false,"message":"Cấp, người mặc hoặc chi phí đã đổi. Hãy xem lại."}
	var p=owner_ref.get_ref()
	var previous:Dictionary=p.data.duplicate(true)
	p.data.gold-=fresh.gold
	p.data.materials-=fresh.materials
	if fresh.kind=="skill":
		p.crew.hero(fresh.id).get_or_add("skill_levels",{})[fresh.key]=fresh.target
	else:
		p.crew.item(fresh.key).temper=fresh.target
	return p.crew.commit(previous)

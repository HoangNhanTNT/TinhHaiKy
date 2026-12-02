extends SceneTree

const Profile=preload("res://game/progress.gd")
const Catalog=preload("res://game/guild/catalog.gd")
const Battle=preload("res://game/battle.gd")
var checks:=0
var failures:=0

class Trial extends Profile:
	var reject:=false
	func save_profile() -> Error:
		return ERR_FILE_CANT_WRITE if reject else super.save_profile()

func check(ok:bool, caption:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(caption)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path:=OS.get_temp_dir().path_join("hac-an-mastery-%d.save" % Time.get_ticks_usec())
	var p:=Trial.new(path)
	check(p.create_profile("Học việc","Mage","Nữ")==OK,"create")
	var m=p.mastery
	var key:=str(Catalog.techniques(p.data.hero)[1])
	var lyra_key:String=Catalog.techniques(p.crew.hero("lyra"))[0]
	check(not m.quote("lyra","skill",key).ok,"reject another actor's technique")
	check(not m.quote("player","skill",key).ok,"insufficient materials")
	p.data.gold=10000
	p.data.materials=500
	var a:=p.crew.gear_copy("Nhẫn")
	var b:=p.crew.gear_copy("Nhẫn")
	p.data.gear.append_array([a,b])
	check(p.crew.equip("player",a.id).ok,"equip A")
	var arena:=Battle.new()
	root.add_child(arena)
	var base_damage:=ult_hit(arena,p.party())
	var old_team:=p.formations.power(p.formations.active())
	var q:Dictionary=m.quote("player","skill",key)
	check(q.gold==30 and q.materials==1 and q.next_power>q.power,"first skill quote")
	check(m.purchase(q).ok and p.data.gold==9970 and p.data.materials==499,"charge once")
	check(not m.purchase(q).ok and p.data.gold==9970,"no repeated payment")
	check(p.data.hero.skill_levels.size()==1 and Catalog.power(p.crew.combat_record("player"))==q.next_power,"preview matches committed skill power")
	check(p.formations.power(p.formations.active())==old_team+q.next_power-q.power,"formation preview")
	check(is_equal_approx(ult_hit(arena,p.party())/base_damage,1.08),"ultimate affects live damage")
	var before_skill:=kit_hit(arena,p.party(),lyra_key)
	check(m.purchase(m.quote("lyra","skill",lyra_key)).ok,"companion training")
	var after_skill:=kit_hit(arena,p.party(),lyra_key)
	check(before_skill>0 and is_equal_approx(after_skill/before_skill,1.08),"companion skill in real combat")
	var equip_q:Dictionary=m.quote("lyra","gear",a.id)
	check(equip_q.wearer=="player" and equip_q.gold==40 and equip_q.materials==3,"preview actual wearer")
	var saved_stats:=Catalog.stats(p.crew.combat_record("player"))
	check(m.purchase(equip_q).ok and a.temper==1 and not b.has("temper"),"individual identical items")
	check(equip_q.next_power==Catalog.power(p.crew.combat_record("player")),"enhanced power matches")
	arena.begin(p.party(),1,false)
	check(arena.allies[0].max_hp>saved_stats.hp and is_equal_approx(arena.allies[0].atk,Catalog.stats(p.crew.combat_record("player")).atk),"enhancement enters battle")
	var before_swap:Dictionary=m.quote("player","gear",a.id)
	check(p.crew.equip("lyra",a.id,"player").ok and not m.purchase(before_swap).ok,"wearer change invalidates preview")
	check(p.crew.combat_record("lyra").equipped_temper==1 and not p.crew.combat_record("player").has("equipped_temper"),"item bonus follows transfer")
	var loose_power:=p.formations.power(p.formations.active())
	var bag_q:Dictionary=m.quote("player","gear",b.id)
	check(bag_q.wearer=="" and bag_q.next_power>bag_q.power and m.purchase(bag_q).ok,"enhance unequipped item")
	check(p.formations.power(p.formations.active())==loose_power,"bag item grants no stats")
	p.reject=true
	var backup:=p.data.duplicate(true)
	check(not m.purchase(m.quote("player","gear",b.id)).ok and p.data==backup,"save failure rollback")
	p.reject=false
	var bulk:Dictionary=m.quote("player","skill",key,-1)
	check(bulk.target==10 and m.purchase(bulk).ok,"bulk and max")
	check(m.quote("player","skill",key).get("capped",false),"cannot pass skill cap")
	check(p.load_profile() and p.data.hero.skill_levels[key]==10 and p.crew.item(a.id).temper==1,"reload")
	var cap:Dictionary=m.quote("lyra","gear",a.id,-1)
	check(cap.target==15 and m.purchase(cap).ok and m.quote("lyra","gear",a.id).get("capped",false),"gear cap")
	arena.free()
	await verify_ui(p)
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("MASTERY checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func ult_hit(arena:Battle,party:Array) -> float:
	arena.begin(party,3,false)
	var foe:Dictionary=arena.enemies[0]
	arena.focus_target=foe
	var hp:float=foe.hp
	arena._cast(arena.allies[0],arena.allies,arena.enemies)
	return hp-foe.hp

func kit_hit(arena:Battle,party:Array,key:String) -> float:
	arena.begin(party,3,false)
	var caster:Dictionary=arena.allies.filter(func(h): return h.character_id=="lyra")[0]
	var rear:Dictionary=arena.Techniques.select_targets("rear",caster,arena.allies,arena.enemies)[0]
	rear.hp=rear.max_hp*.4
	var hp:float=rear.hp
	arena._perform(caster,arena.Techniques.BOOK.data[key],arena.allies,arena.enemies)
	return rear.hp-hp

func verify_ui(p:Trial) -> void:
	var main=preload("res://game/main.tscn").instantiate()
	main.profile=p
	root.size=Vector2i(844,390)
	root.add_child(main)
	main._open_guild("player","gear")
	var desk=main.guild_screen.crew_panel
	desk.switch_detail("skills")
	var paid:=false
	for btn in desk.details.body.find_children("*","Button",true,false):
		if btn.text.begins_with("Nâng chiêu") and not btn.disabled:
			var gold:int=p.data.gold
			btn.pressed.emit()
			check(desk.dialog.dialog_text.contains("LC") and desk.dialog.dialog_text.contains("nguyên liệu"),"UI cost and preview")
			desk.dialog.confirmed.emit()
			check(p.data.gold==gold-30,"UI purchase")
			paid=true
			break
	check(paid,"skill upgrade reachable")
	for i in 4: await process_frame
	desk.switch_detail("gear")
	desk.details.inspect_item(p.data.gear[1].id)
	var visible_quote:=false
	for btn in desk.details.body.find_children("*","Button",true,false):
		if btn.text.begins_with("Cường hóa"):
			btn.pressed.emit()
			visible_quote=desk.dialog.dialog_text.contains("Nếu")
			desk.dialog.canceled.emit()
			break
	check(visible_quote,"unequipped UI disclosure")
	main.queue_free()
	for i in 4: await process_frame

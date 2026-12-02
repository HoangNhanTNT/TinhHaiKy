extends SceneTree

const Profile=preload("res://game/progress.gd")
const Services=preload("res://game/citadel/services.gd")
const Gateway=preload("res://game/guild/gateway.gd")
var failures:=0
var checks:=0

func _initialize() -> void: call_deferred("run")

func verify(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func settle() -> void:
	for i in 5: await process_frame

func run() -> void:
	var path:=OS.get_temp_dir().path_join("citadel-%d.save" % Time.get_ticks_usec())
	var p:=Profile.new(path)
	verify(p.create_profile("Lam Chi","Mage","Nữ")==OK,"sample profile")
	p.data.last_seen=Profile.now()-9*3600
	p.data.best_stage=6
	p.store_offline()
	var reward:Dictionary=p.data.afk_chest.duplicate(true)
	verify(reward.seconds==28800 and reward.gold==floori(480*(3+.65*6)),"capped scaled reward")
	p.data.hero.level=18
	p.data.hero.branch=1
	p.data.hero.tier=2
	p.data.gold=5000
	p.data.guild.tickets+=10
	var drawn:=p.guild.reserve(10)
	verify(drawn.ok,"sample formation reserve")
	if drawn.ok: verify(p.guild.resolve({"id":drawn.order.id,"heroes":["nera","torren","sable","orin","lam-vu","ha-san","hai-tran","nera","torren","orin"],"pity":0}).ok,"sample formation")
	verify(p.formations.save("1",p.formations.suggested(),true).ok,"six real slots")
	p.save_profile()
	var main=preload("res://game/main.tscn").instantiate()
	main.profile=p
	root.add_child(main)
	main.battle.set_process(false)
	var hall=main.harbor
	verify(hall.crew.size()==6,"six saved characters")
	for dims in [Vector2i(1920,1080),Vector2i(844,390),Vector2i(640,360)]:
		root.size=dims
		await settle()
		hall.hud.transition.advance(1)
		for k in hall.handles:
			var hit:Control=hall.handles[k]
			verify(root.get_visible_rect().grow(1).encloses(hit.get_global_rect()),"safe bounds "+k)
		for i in hall.world.actors.size():
			var unit:Dictionary=hall.world.actors[i]
			for j in range(i):
				verify(not unit.btn.get_global_rect().intersects(hall.world.actors[j].btn.get_global_rect()),"separate party hitboxes")
		if "--frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("citadel-%dx%d.png" % [dims.x,dims.y]))
	for key in ["shop","bag","settings","chest"]:
		hall.handles[key].pressed.emit()
		await settle()
		var panel=main.get_child(-1)
		verify(panel is Services and panel.visible and panel.kind==key,"open "+key)
		if key=="shop":
			var tickets:int=p.guild.balance("standard")
			var gold:int=p.data.gold
			panel.exchange("standard")
			verify(p.guild.balance("standard")==tickets+1 and p.data.gold==gold-90,"real exchange")
		if key=="settings":
			var speed:int=p.data.speed
			panel.content.get_child(0).pressed.emit()
			verify(p.data.speed!=speed and p.data.speed==main.battle.speed,"combat setting")
		if key=="chest":
			var gold:int=p.data.gold
			panel.claim()
			verify(p.data.gold==gold+reward.gold and p.claim_offline().is_empty(),"one claim")
		panel.hide()
		await settle()
	var loaded:=Profile.new(path)
	verify(loaded.load_profile() and loaded.formations.active()==p.formations.active() and loaded.claim_offline().is_empty(),"reload after claim")
	for k in ["mail","daily","event","archive_ruin"]: verify(hall.handles[k].disabled,"locked "+k)
	hall.handles.gate.pressed.emit()
	verify(main.current_tab=="battle","portal enters campaign")
	main._show_tab("harbor")
	hall.handles.forge.pressed.emit()
	verify(main.guild_screen.crew_panel.tab=="gear","forge to equipment")
	main.guild_screen._leave()
	await settle()
	hall.handles.quests.pressed.emit()
	verify(main.current_tab=="activities" and main.section_tab=="voyages","promotion quests")
	main._show_tab("harbor")
	hall.world.actors[1].btn.pressed.emit()
	verify(main.guild_screen.crew_panel.selected==p.party()[1].character_id,"tap specific owned hero")
	main.guild_screen._leave()
	await settle()
	if "--api" in OS.get_cmdline_user_args():
		var api:=Gateway.new()
		main.add_child(api)
		var rates:=await api.request_data("config",{"job":2,"profileId":p.guild.state().profile_id})
		verify(not rates.get("banners",{}).is_empty(),"live guild config")
		# Use a fresh native order sequence dedicated to the network exercise.
		var other:=Profile.new(path+".api")
		other.create_profile("Test Công hội","Priest","Nam")
		other.data.guild.tickets+=1
		var reserved:Dictionary=other.guild.reserve(1)
		var receipt:=await api.request_data("draw",reserved.order)
		verify(not receipt.is_empty() and other.guild.resolve(receipt).ok,"real recruitment receipt")
		verify(await api.request_data("draw",reserved.order)==receipt and not other.guild.resolve(receipt).ok,"idempotent server replay")
	var start:=Time.get_ticks_usec()
	for tick in 600: hall.world.animate(1./60.)
	print("CITADEL update_us=",float(Time.get_ticks_usec()-start)/600," nodes=",hall.find_children("*","",true,false).size())
	main.queue_free()
	await settle()
	for suffix in ["",".tmp",".bak",".api",".api.tmp",".api.bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("CITADEL checks=",checks," failures=",failures)
	quit(1 if failures else 0)

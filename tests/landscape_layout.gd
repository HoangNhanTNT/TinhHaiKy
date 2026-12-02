extends SceneTree

const Profile=preload("res://game/progress.gd")
var failed:=0
var count:=0
var main
func _initialize():
	call_deferred("run")

func settle():
	for i in 6: await process_frame

func verify(condition:bool,what:String):
	count+=1
	if not condition:
		failed+=1
		push_error(what+" at "+str(root.size))

func bounds(screen:Control,description:String):
	var viewport:=root.get_visible_rect()
	verify(screen.size.x<=viewport.size.x+1,description+" root width")
	for control in screen.find_children("*","Control",true,false):
		if not control.is_visible_in_tree() or not (control is Button or control is Label): continue
		var rect:Rect2=control.get_global_rect()
		verify(rect.position.x>=-1 and rect.end.x<=viewport.end.x+1,description+" horizontal overflow "+control.text)
		if control is Label and control.text.strip_edges().length()>3:
			verify(rect.size.x>=12,description+" collapsed "+control.text)

func run():
	var path:=OS.get_temp_dir().path_join("thk-layout-%d.save"%Time.get_ticks_usec())
	main=preload("res://game/main.tscn").instantiate()
	main.profile=Profile.new(path)
	main.profile.create_profile("Đội trưởng Hải Đăng","Mage","Nữ")
	root.add_child(main)
	for dims in [Vector2i(640,360),Vector2i(667,375),Vector2i(812,375),Vector2i(844,390),Vector2i(932,430),Vector2i(1180,740)]:
		root.size=dims
		await settle()
		main._show_tab("harbor")
		await settle()
		verify(main.harbor.visible and not main.page.visible,"harbor foreground")
		for key in main.harbor.handles:
			verify(root.get_visible_rect().encloses(main.harbor.handles[key].get_global_rect()),key+" marker")
		if dims.x==844 and "--frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-harbor-world.png"))
		if dims.x==844:
			for key in ["routes","tower","crew","formation","gear","guild","profile","lore"]:
				main.harbor.handles[key].pressed.emit()
				await settle()
				if key in ["routes","tower","lore"]:
					verify(main.current_tab==(key if key=="lore" else "activities"),key+" opens journal")
				else:
					verify(is_instance_valid(main.guild_screen) and not main.harbor.visible,key+" opens crew or guild")
					if key=="profile":
						var desk=main.guild_screen.crew_panel
						verify(desk.selected=="player" and desk.tab=="overview","portrait opens player attributes")
					main.guild_screen._leave()
					await settle()
					verify(main.harbor.visible,key+" returns to harbor")
				main._show_tab("harbor")
		main.harbor.handles.battle.pressed.emit()
		await settle()
		bounds(main,"campaign")
		verify(root.get_visible_rect().encloses(main.cast_button.get_global_rect()),"ultimate on screen")
		verify(main.current_tab=="battle" and not main.nav.visible,"immersive combat")
		if dims.x == 667:
			main.battle.begin(main.profile.party(),1,false,-1,"voyage_elite")
			main.battle.auto_skill = true
			while main.battle.active and main.battle.casting_boss.is_empty():
				main.battle._process(.05)
			verify(main.battle.active,"boss channel starts in auto")
			if main.battle.active:
				main.battle.allies[0].energy = 100
				main._process(0)
				verify(main.cast_button.accessibility_name == "Ngắt chiêu" and not main.cast_button.disabled,"auto exposes interrupt button")
				main.cast_button.pressed.emit()
				verify(main.battle.casting_boss.is_empty(),"HUD interrupts boss while auto is on")
		if dims.x==844 and "--frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-landscape-hud.png"))
		for tab in ["jobs","profile","activities"]:
			main._show_tab(tab)
			await settle()
			bounds(main,tab)
		for section in ["tower","dungeons","routes","voyages"]:
			main.section_tab=section
			main._show_tab("activities")
			await settle()
			bounds(main,section)
			if section == "voyages" and dims.x == 844:
				var atlas=main.content.get_child(-1)
				atlas.markers[2].pressed.emit()
				await settle()
				verify(atlas.selection==2 and atlas.launch.disabled,"locked boss can be inspected")
				atlas.markers[0].pressed.emit()
				await settle()
				if "--frames" in OS.get_cmdline_user_args():
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-atlas.png"))
				var launch: Button
				for button in main.content.find_children("*", "Button", true, false):
					if button.name == "Challenge": launch = button
				verify(is_instance_valid(launch) and not launch.disabled, "voyage entry reachable")
				if is_instance_valid(launch):
					launch.pressed.emit()
					await settle()
					verify(main.activity_kind == "voyage" and main.battle.active, "voyage button starts encounter")
					verify(main.battle_title.text.contains("Cổng Hài Cốt"), "voyage battle title")
					if "--frames" in OS.get_cmdline_user_args():
						await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-voyage-reef.png"))
					main.battle._finish(false)
					await settle()
		main._open_guild("","list")
		await settle()
		var guild=main.guild_screen
		for view in ["crew","home","roster","job_tree","history"]:
			guild._show(view)
			await settle()
			bounds(guild,view)
		guild._leave()
		await settle()
	main.queue_free()
	await settle()
	for scene in ["res://scenes/combat/CombatArena.tscn","res://scenes/vfx/VFXPreview.tscn","res://scenes/party/CharacterLab.tscn"]:
		var screen=load(scene).instantiate()
		root.add_child(screen)
		for dims in [Vector2i(640,360),Vector2i(844,390),Vector2i(932,430)]:
			root.size=dims
			await settle()
			bounds(screen,scene)
		screen.queue_free()
		await settle()
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("LANDSCAPE checks=",count," failures=",failed)
	quit(1 if failed else 0)

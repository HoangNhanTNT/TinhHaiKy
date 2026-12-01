extends SceneTree

const C=preload("res://game/guild/catalog.gd")
const B=preload("res://game/battle.gd")
const Techniques=preload("res://game/party/skill_runtime.gd")
const Profile=preload("res://game/progress.gd")
var checks:=0
var failures:=0

func _initialize() -> void:
	call_deferred("run")

func check(value:bool,note:String) -> void:
	checks+=1
	if not value: failures+=1; push_error(note)

func settle() -> void:
	for i in 6: await process_frame

func run() -> void:
	var arena:=B.new()
	root.add_child(arena)
	arena.set_process(false)
	for hero in C.all().values():
		var unit:={"character_id":hero.id,"guild_id":hero.id,"name":hero.name,"job":hero.job,"gender":hero.gender,"tier":hero.job_tier,"branch":hero.job_branch,"quality":hero.rank,"evolution":C.initial(hero.rank),"level":1}
		arena.begin([unit],3,false)
		var a:Dictionary=arena.allies[0]
		check(a.sheet!=null and a.portrait!=null and a.spell_texture!=null and a.kit.size()==4,hero.id+" resources")
		for id in hero.skills:
			var skill:Dictionary=Techniques.BOOK.data[id]
			a.hp=a.max_hp*.4
			a.shield=0
			a.energy=10
			for e in arena.enemies:
				e.hp=e.max_hp
				e.shield=9
				e.energy=40
				e.states={"mark":{"left":3.0,"stacks":1,"force":1.0,"tick":1.0}}
			a.states={"burn":{"left":3.0,"stacks":1,"force":1.0,"tick":1.0}}
			var before:=snapshot(arena)
			arena._perform(a,skill,arena.allies,arena.enemies)
			check(a.last_skill==id and snapshot(arena)!=before and C.skill_icon(id)!=null,id+" must affect a live target")
		for i in 70: arena._process(.05)
	arena.queue_free()
	var main=preload("res://game/main.tscn").instantiate()
	var dir:=OS.get_temp_dir().path_join("tinhhai-creator-"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(dir)
	main.profile=Profile.new(dir.path_join("creator.save"))
	root.add_child(main)
	await settle()
	var scroll:ScrollContainer=main.find_child("CreatorScroll",true,false)
	var start:Button=main.find_child("StartJourney",true,false)
	var paths:Label=main.find_child("BranchPreview",true,false)
	var field:LineEdit=main.find_children("*","LineEdit",true,false)[0]
	for dims in [Vector2i(1140,740),Vector2i(390,844),Vector2i(320,568),Vector2i(844,390)]:
		root.size=dims
		await settle()
		var boundary:=root.get_visible_rect()
		check(boundary.encloses(start.get_global_rect()),"visible submit "+str(dims))
		check(paths.size.x>120 and paths.get_line_count()<=2,"branch label "+str(dims))
		for node in main.find_children("*","Button",true,false):
			if node.text.begins_with("Priest\n"): node.pressed.emit()
		await settle()
		check(paths.text.contains("Cleric") and paths.size.x>120,"priest preview")
		if "--frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-creator-%dx%d.png" % [dims.x,dims.y]))
	start.pressed.emit()
	check(not main.profile.data.has("hero"),"empty name refused")
	field.text="Hải Âu"
	start.pressed.emit()
	await settle()
	check(main.profile.data.hero.name=="Hải Âu" and main.profile.data.hero.job=="Priest" and main.battle.active,"create into campaign")
	var reload:=Profile.new(dir.path_join("creator.save"))
	check(reload.load_profile() and reload.data.hero.name=="Hải Âu","creation persisted")
	main._open_guild()
	var ui=main.guild_screen
	ui._show("roster")
	check(ui.card_grid.get_child_count()==12,"codex pagination")
	if "--frames" in OS.get_cmdline_user_args():
		root.size=Vector2i(1140,740)
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tinhhai-codex-latest.png"))
	ui._show("job_tree")
	check(ui.body.find_children("*","Button",true,false).size()==42,"official tree links")
	ui.codex.pick_job(ui,"paladin")
	check(ui.codex.filters.get("job_id")=="paladin","branch selects profession")
	ui.codex.filters={"job_id":"paladin"}
	ui._show("roster")
	check(ui.card_grid.get_child_count()==3,"all paladins")
	ui.codex.selected="hai-tran"
	ui._show("showcase")
	var skill_button=ui.body.find_children("*","Button",true,false)[0]
	skill_button.pressed.emit()
	await settle()
	var rooms=ui.body.find_children("*","AcceptDialog",true,false)
	check(rooms.size()==1 and rooms[0].arena.allies[0].last_skill=="hai-tran-1","isolated live preview")
	main.queue_free()
	await settle()
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	print("EXPEDITION_CHECKS ",checks," FAILURES ",failures)
	quit(1 if failures else 0)

func snapshot(arena:B) -> Array:
	var result:=[]
	for unit in arena.allies+arena.enemies:
		result.append([unit.hp,unit.shield,unit.energy,unit.states.duplicate(true)])
	return result

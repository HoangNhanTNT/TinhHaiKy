extends SceneTree

const Catalog = preload("res://scripts/combat/catalog.gd")
const Authority = preload("res://scripts/combat/authority.gd")
const Actor = preload("res://scripts/animation/actor.gd")
const Director = preload("res://scripts/vfx/director.gd")
const Session = preload("res://scripts/combat/session.gd")
var failures := 0
var checks := 0
var events: Array = []
var book
var sim
var world := Node2D.new()
var fx
var hero_count := 0

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.add_child(world)
	book=Catalog.new()
	expect(book.errors.is_empty(),"catalog "+str(book.errors))
	if not book.errors.is_empty(): quit(1); return
	expect(book.jobs.size()==42 and book.heroes.size()==6 and book.skills.size()==36,"job and skill counts")
	sim=Authority.new(book)
	sim.event_received.connect(func(e): events.append(e))
	fx=Director.new()
	world.add_child(fx)
	fx.setup(book)
	fx.sound=false
	var atlas: Texture2D=load(fx.SIGNATURES)
	expect(atlas!=null and atlas.get_size()==Vector2(960,640),"six registered 320px signature tiles")
	for id in book.heroes:
		test_loadout(id)
	status_tests()
	teleport_tests()
	pool_tests()
	timing_tests()
	var arena=load("res://scenes/combat/CombatArena.tscn").instantiate()
	world.add_child(arena)
	expect(arena.actors.size()==12,"arena scene builds twelve actors")
	arena.session.command("auto",0)
	for i in 150:
		arena.session._physics_process(1.0/60)
		arena._process(1.0/60)
	expect(arena.session.sim.clock>2 and arena.effects.peak>0,"arena presentation receives live casts")
	arena.free()
	var preview=load("res://scenes/vfx/VFXPreview.tscn").instantiate()
	world.add_child(preview)
	preview.select_hero(5)
	preview.skill_pick=5
	preview.direction=5
	preview.place_target()
	preview.play_preview()
	for i in 120:
		preview.session._physics_process(1.0/60)
		preview._process(1.0/60)
	expect(preview.actors.size()==2 and preview.session.sim.units[1].hp<preview.session.sim.units[1].max_hp,"standalone preview executes selected skill")
	expect(preview.effects.active_count()==0,"preview drains")
	preview.free()
	var invalid=Catalog.new()
	invalid.skills.values()[0].animation="missing"
	invalid.heroes.values()[0].skills[0]="missing"
	invalid.vfx.values()[1].sheet="res://art/missing.png"
	invalid.validate()
	expect(invalid.errors.size()>=3,"invalid ability, animation and VFX references rejected")
	print("COMBAT_SLICE checks=",checks," failures=",failures," loadouts=",hero_count)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)

func test_loadout(id: String) -> void:
	sim.start(true,id)
	var actor=Actor.new()
	world.add_child(actor)
	actor.setup(book,sim.units[0])
	expect(actor.library.get_animation_list().size()>=28,"all states and six clips "+id)
	for slot in 6:
		sim.start(true,id)
		sim.units[0].hp *= .5
		events.clear()
		fx.clear()
		var key: String=book.heroes[id].skills[slot]
		var s: Dictionary=book.skills[key]
		actor.data=sim.units[0]
		actor.start_cast(key)
		expect(actor.animator.current_animation==key,"animation "+key)
		expect(sim.cast(0,slot,true),"cast "+key)
		fx.cast(s,sim.units[0].pos,sim.units[1].pos)
		var expected_emblem: int = book.readability[id][s.slot][2]
		expect(book.effect(s.vfx).emblem==expected_emblem,"identity resolved "+key)
		if slot!=0:
			expect(fx.pool.any(func(item): return item.visible and item.kind=="windup"),"warning before first impact "+key)
		var states := {}
		var moved := false
		for i in ceili((float(s.duration)+.9)/Authority.STEP):
			sim.advance()
			actor.advance(Authority.STEP)
			fx.advance(Authority.STEP)
			states[actor.state]=true
			if actor.pivot.position.length()>1: moved=true
		expect(moved and fx.peak>0 and fx.active_count()==0,"authored movement, FX and cleanup "+key)
		var kind := "status" if s.action=="status" else ("heal" if s.action=="heal" else "damage")
		expect(events.any(func(e): return e.kind==kind),"resolved "+key)
		expect(events.any(func(e): return e.kind=="finish" and e.skill==key),"finished "+key)
		if slot==5: expect(states.has("ultimate_start") and states.has("ultimate_action") and states.has("ultimate_finish"),"ultimate phases "+key)
	actor.free()
	hero_count+=1

func status_tests() -> void:
	for id in book.heroes:
		sim.start(true,id)
		var u: Dictionary=sim.units[0]
		var s: Dictionary=book.skills[book.heroes[id].skills[4]]
		expect(not sim.cast(0,4),"passive gated "+id)
		u.hp=u.max_hp*.4; u.basic_count=4; u.casts=3; u.wounds=3
		expect(sim.cast(0,4),"passive unlocked "+id)
		for i in 20: sim.advance()
		expect(u.statuses.has(s.status),"passive status "+id)
	sim.start(true,"kael")
	for u in sim.units:
		for i in 12: sim.status(u,"shield",0); sim.status(u,"poison",0)
		expect(u.statuses.size()==2 and u.statuses.poison.stacks==3,"shared capped stacks")
		expect(book.statuses.poison.shape!=book.statuses.shield.shape,"distinct debuff symbol")
	var hp: float=sim.units[0].hp
	sim.damage(1,sim.units[0],10,"")
	expect(sim.units[0].hp==hp,"shield absorbs")
	for i in 215: sim.advance()
	expect(sim.units[0].statuses.is_empty() and sim.units[1].statuses.is_empty(),"status expiry")

func teleport_tests() -> void:
	sim.start(false)
	var rogue: Dictionary=sim.units[5]
	var target=sim.primary(rogue,"backline")
	expect(book.heroes[sim.units[target].hero].job=="Priest","flanker selects priest")
	sim.sandbox=true
	var initial: Vector2=rogue.pos
	expect(sim.cast(5,1,true),"flank cast")
	for i in 12: sim.advance()
	expect(rogue.pos!=initial and (rogue.pos.x-sim.units[target].pos.x)*sim.units[target].facing<0,"lands behind")
	for i in 20: sim.advance()
	expect(rogue.pos==initial,"retreat")
	sim.blocked.assign([Authority.BOUNDS])
	expect(sim.behind(rogue,sim.units[target])==rogue.pos,"blocked teleport")
	sim.blocked.clear()
	sim.status(rogue,"stun",0)
	expect(not sim.cast(5,1),"disabled caster")
	sim.start(true,"sable")
	sim.cast(0,1,true)
	sim.units[1].hp=0
	for i in 30: sim.advance()
	expect(sim.units[0].pos==sim.units[0].home and not sim.units[0].hidden,"dead target recovery")

func pool_tests() -> void:
	var fixed_nodes: int=fx.get_child_count()
	for quality in 3:
		fx.clear()
		fx.set_quality(quality)
		for i in 140:
			fx.launch({"kind":"impact","life":.3},book.effect("absent"),Vector2.ZERO,Vector2.ONE)
		expect(fx.active_count()==fx.LIMITS[quality] and fx.dropped>0,"budget "+str(quality))
		for i in 20: fx.advance(Authority.STEP)
		expect(fx.active_count()==0 and fx.get_child_count()==fixed_nodes,"no pool growth or orphan FX")
	var sound=fx.tone(book.effect(book.heroes.kael.skills[0]))
	expect(sound.data.size()>1000,"procedural SFX")
	fx.clear()
	var zone: Dictionary=book.skills[book.heroes.kael.skills[5]]
	for i in 6: fx.impact(zone,Vector2(100,150),Vector2(180+i*40,150),0,.6)
	expect(fx.pool.filter(func(item): return item.visible and item.kind=="impact").size()==1,"one signature per area hit")
	expect(fx.pool.filter(func(item): return item.visible and item.kind=="contact").size()==5,"other recipients show small hit cues")

func timing_tests() -> void:
	var session=Session.new()
	world.add_child(session)
	session.setup(book,true,"kael")
	for rate in [1,2,3]:
		session.reset(true,"kael")
		session.command("speed",rate)
		for i in 120: session._physics_process(1.0/60)
		expect(absf(session.sim.clock-2*rate)<.04,"fixed steps at speed "+str(rate))
	session.free()
	var results := []
	var costs := []
	for iteration in 2:
		sim.start()
		fx.clear()
		events.clear()
		for i in 5400:
			var before := Time.get_ticks_usec()
			sim.advance()
			costs.append(Time.get_ticks_usec()-before)
			if iteration==1:
				for e in events:
					if e.kind=="cast": fx.cast(book.skills[e.skill],e.from,e.to)
				fx.advance(Authority.STEP)
			events.clear()
			if sim.ended: break
		expect(sim.ended,"6v6 completes without animation callbacks")
		results.append(sim.units.map(func(u): return [u.hp,u.rage]))
	expect(results[0]==results[1],"rendering never changes outcomes")
	costs.sort()
	print("BENCH sim_ticks=",costs.size()," p50_us=",costs[costs.size()/2]," p95_us=",costs[int(costs.size()*.95)]," battle_s=",snappedf(sim.clock,.01)," last_peak_fx=",fx.peak)

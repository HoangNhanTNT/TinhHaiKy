extends SceneTree

var arena
var elapsed := 0.0
var hit := false
var sent := false

func _initialize() -> void:
	call_deferred("join_arena")

func join_arena() -> void:
	arena = load("res://scenes/combat/CombatArena.tscn").instantiate()
	root.add_child(arena)
	arena.session.combat_event.connect(func(e): 
		if e.kind=="damage": hit=true)

func _process(delta: float) -> bool:
	elapsed+=delta
	if arena!=null and arena.session.accepted:
		if not sent:
			sent=true
			arena.session.command("speed",3)
			arena.session.command("auto",0)
		if hit and arena.session.speed==3 and not arena.session.sim.auto and arena.actors.size()==12:
			print("ARENA_NETWORK_PASS replicated 12 actors, damage, speed and manual mode")
			quit(0)
	if elapsed>25:
		printerr("ARENA_NETWORK_FAIL timeout")
		quit(1)
	return false

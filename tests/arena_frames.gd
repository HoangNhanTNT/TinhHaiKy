extends SceneTree
# Launch with a real graphics driver. This measures displayed frame intervals.
var arena
var last := 0
var timings := []
var total := 0
var levels := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	arena=load("res://scenes/combat/CombatArena.tscn").instantiate()
	root.add_child(arena)
	print("RENDER_ADAPTER ",RenderingServer.get_video_adapter_name())
	for level in 3:
		arena.effects.set_quality(level)
		arena.session.command("restart",0)
		arena.session.command("speed",2)
		for i in 35: await RenderingServer.frame_post_draw
		timings.clear()
		last=Time.get_ticks_usec()
		for i in 180:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			timings.append(now-last)
			last=now
			if level==1 and i==90:
				var shot := root.get_texture().get_image()
				if shot and not shot.is_empty(): shot.save_png(OS.get_environment("TEMP").path_join("tinhhai-arena-frame.png"))
		timings.sort()
		print("FRAME_STATS quality=",level," median_ms=",timings[90]/1000.0," p95_ms=",timings[171]/1000.0," peak_fx=",arena.effects.peak)
	arena.queue_free()
	await process_frame
	quit()

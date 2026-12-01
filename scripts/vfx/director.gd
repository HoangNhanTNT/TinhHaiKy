extends Node2D

const Effect = preload("res://assets/vfx/effect.tscn")
const LIMITS := [18,36,60]
var pool: Array = []
var cues: Array = []
var voices: Array[AudioStreamPlayer2D] = []
var tones := {}
var textures := {}
var hit_beats := {}
var bursts: Array[GPUParticles2D] = []
var quality := 1
var intensity := 1.0
var stretch := 1.0
var sound := true
var enabled := true
var clock := 0.0
var peak := 0
var dropped := 0
var book
const SIGNATURES := "res://art/vfx/tidal-signatures.webp"

func setup(catalog) -> void:
	book = catalog
	if DisplayServer.get_name() != "headless":
		for i in 2:
			var burst := GPUParticles2D.new()
			burst.emitting = false
			burst.one_shot = true
			burst.amount = 12
			burst.lifetime = 0.38
			burst.explosiveness = 0.95
			burst.z_index = 6
			var motion := ParticleProcessMaterial.new()
			motion.particle_flag_disable_z = true
			motion.direction = Vector3.UP
			motion.spread = 170.0
			motion.initial_velocity_min = 45.0
			motion.initial_velocity_max = 95.0
			motion.gravity = Vector3(0, 110, 0)
			motion.scale_min = 1.2
			motion.scale_max = 3.0
			burst.process_material = motion
			add_child(burst)
			bursts.append(burst)
	for i in LIMITS.back():
		var instance = Effect.instantiate()
		add_child(instance)
		pool.append(instance)
	for i in 8:
		var voice := AudioStreamPlayer2D.new()
		voice.volume_db = -21
		voice.max_distance = 3200
		add_child(voice)
		voices.append(voice)

func clear() -> void:
	cues.clear()
	hit_beats.clear()
	for burst in bursts:
		burst.emitting = false
		burst.visible = false
	for fx in pool: fx.visible = false
	for voice in voices: voice.stop()
	clock = 0
	peak = 0
	dropped = 0

func active_count() -> int:
	var n := 0
	for fx in pool:
		if fx.visible: n += 1
	return n

func cast(s: Dictionary, a: Vector2, b: Vector2, hostile := false) -> void:
	var fx: Dictionary = book.effect(s.vfx)
	if enabled:
		if s.slot != "basic":
			var telegraph := {"kind":"windup","life":float(s.hits[0]),"layer":"ground","enemy":hostile,"anchor":"path"}
			launch(telegraph,fx,a,b)
		for cue in fx.timeline:
			cues.append({"due":clock+float(cue.at)*stretch,"cue":cue,"fx":fx,"a":a,"b":b})
	if sound: play_sound(s.sfx,a)

func impact(s: Dictionary, a: Vector2, b: Vector2, source := -1, hit_time := -1.0) -> void:
	if not enabled: return
	var fx: Dictionary = book.effect(s.vfx)
	if source >= 0 and s.target in ["allies","enemies","splash","chain","line"]:
		var last: Dictionary = hit_beats.get(source,{})
		if last.get("skill","")==s.vfx and is_equal_approx(float(last.get("at",-2.0)),hit_time):
			launch({"kind":"contact","life":.17,"layer":"front"},fx,a,b)
			return
		hit_beats[source]={"skill":s.vfx,"at":hit_time}
	var life := float(fx.impact_duration) * (.62 if s.slot=="basic" else 1.15)
	var kind := "impact"
	if s.status=="freeze": kind="cage"
	elif s.status=="poison": kind="venom"
	elif s.job=="Priest" and s.action=="damage": kind="ray"
	launch({"kind":kind,"life":life,"layer":"front"},fx,a,b)

func warn_secondary(s: Dictionary, p: Vector2, hostile: bool) -> void:
	if not enabled or s.slot=="basic": return
	var fx: Dictionary = book.effect(s.vfx)
	launch({"kind":"secondary_warning","life":s.hits[0],"layer":"ground","enemy":hostile},fx,p,p)

func advance(dt: float) -> void:
	clock += dt
	for i in range(cues.size()-1,-1,-1):
		var e: Dictionary = cues[i]
		if e.due <= clock:
			launch(e.cue,e.fx,e.a,e.b)
			cues.remove_at(i)
	for fx in pool:
		if fx.visible: fx.advance(dt)

func launch(cue: Dictionary, fx: Dictionary, a: Vector2, b: Vector2) -> void:
	if not enabled: return
	var limit: int = LIMITS[quality]
	# Reserve slots for readable cast warnings when ordinary attacks coincide.
	if fx.get("slot","") == "basic":
		limit = maxi(4, int(limit*.45))
	for i in limit:
		var item = pool[i]
		if item.visible: continue
		var path: String = SIGNATURES if fx.has("emblem") else fx.get("sheet","")
		if cue.kind=="impact" and not textures.has(path):
			textures[path] = load(path) if path!="" and ResourceLoader.exists(path) else null
		item.launch(cue,fx,a,b,intensity,quality,stretch,textures.get(path))
		if quality == 2 and cue.kind in ["nova", "crater", "crown", "wings", "eclipse", "gale"]:
			for burst in bursts:
				if burst.emitting: continue
				burst.position = b - Vector2(0, 42)
				burst.modulate = Color(fx.color)
				burst.visible = true
				burst.restart()
				break
		peak = maxi(peak,active_count())
		return
	dropped += 1

func set_quality(level: int) -> void:
	quality = clampi(level,0,2)
	for i in range(LIMITS[quality],pool.size()): pool[i].visible = false
	if quality < 2:
		for burst in bursts:
			burst.emitting = false
			burst.visible = false

func play_sound(id: String, pos: Vector2) -> void:
	for voice in voices:
		if voice.playing: continue
		if not tones.has(id): tones[id] = tone(book.effect(id))
		voice.stream = tones[id]
		voice.position = pos
		voice.play()
		return

static func tone(fx: Dictionary) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var duration: float = fx.get("tail",.18)
	var samples := int(stream.mix_rate*duration)
	var bytes := PackedByteArray()
	bytes.resize(samples*2)
	var phase := 0.0
	var random := RandomNumberGenerator.new()
	random.seed = int(fx.get("frequency",440)*100)
	for i in samples:
		var t := float(i)/samples
		phase += TAU*float(fx.get("frequency",440))*(1-.32*t)/stream.mix_rate
		var wave := sin(phase)
		match fx.get("wave","sine"):
			"noise": wave = .6*wave+.4*random.randf_range(-1,1)
			"hiss": wave = .3*wave+.7*random.randf_range(-1,1)
			"saw": wave = .7*wave+.3*sin(phase*2)
			"chime": wave = .65*wave+.35*sin(phase*2.5)
			"pluck": wave = .6*wave+.25*sin(phase*3)+.15*sin(phase*5)
		bytes.encode_s16(i*2,int(16000*wave*minf(1,t*40)*pow(1-t,2)))
	stream.data = bytes
	return stream

extends Node2D

const Flash = preload("res://assets/vfx/hit_flash.gdshader")
var hero: Dictionary
var book
var pivot := Node2D.new()
var sprite := Sprite2D.new()
var animator := AnimationPlayer.new()
var library := AnimationLibrary.new()
var data: Dictionary
var selection := false
var hitboxes := false
var show_names := true
var reaction := 0.0
var last_cast := ""
var cast_age := 0.0
var clock := 0.0
var state := "combat_idle"
var celebration := false
var labels: Array = []
var facing_override := 0

func setup(catalog, unit: Dictionary) -> void:
	book = catalog
	data = unit
	hero = book.heroes[unit.hero]
	pivot.name = "Pivot"
	add_child(pivot)
	sprite.name = "Body"
	sprite.texture = load(hero.sheet)
	sprite.hframes = 6
	sprite.scale = Vector2.ONE*.46
	sprite.offset.y = -89
	pivot.add_child(sprite)
	sprite.material = ShaderMaterial.new()
	sprite.material.shader = Flash
	add_child(animator)
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.add_animation_library("",library)
	for key in hero.skills:
		var profile: Dictionary = book.animations[book.skills[key].animation]
		add_clip(key,profile.keys,float(profile.duration),false)
	for k in hero.states:
		add_state(k)
	position = data.pos
	play_state("combat_idle")

func track(clip: Animation, path: String, discrete := false) -> int:
	var idx := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(idx,NodePath(path))
	if discrete: clip.value_track_set_update_mode(idx,Animation.UPDATE_DISCRETE)
	return idx

func add_clip(id: String, keys: Array, duration: float, loop: bool) -> void:
	var clip := Animation.new()
	clip.length = duration
	if loop: clip.loop_mode = Animation.LOOP_LINEAR
	var pos := track(clip,"Pivot:position")
	var rot := track(clip,"Pivot:rotation")
	var frame := track(clip,"Pivot/Body:frame",true)
	for key in keys:
		var at := float(key.t)*duration
		clip.track_insert_key(pos,at,Vector2(key.x,key.y))
		clip.track_insert_key(rot,at,deg_to_rad(float(key.angle)))
		clip.track_insert_key(frame,at,int(key.frame))
	library.add_animation(id,clip)

func add_state(id: String) -> void:
	var y := -2.5
	var x := 0.0
	var angle := 0.0
	var frame := 0
	var duration := 1.0
	var loop := id in ["idle","combat_idle","walk","run","stun","victory"]
	match id:
		"walk","run": y = -7; x = 3; angle = 5; frame = 1; duration = .34 if id == "run" else .54
		"hit","knockback": x = -10; angle = -14; frame = 4; duration = .23
		"death": y = 7; angle = -63; frame = 5; duration = .45
		"dodge": x = -15; y = -8; duration = .3
		"stun","debuff": angle = 9; frame = 4; duration = .36
		"heal","buff","victory": y = -9; frame = 2; duration = .59
		"ultimate_start","ultimate_finish": y = -11; frame = 5; angle = -8; duration = .25
		"attack_combo": frame = 4; x = 16; angle = 18; duration = .47
		_: frame = 1 if id.begins_with("skill") or id == "attack" else 0
	var end_y := y if id == "death" else 0.0
	add_clip(id,[{"t":0,"x":0,"y":0,"angle":0,"frame":0},{"t":.5,"x":x,"y":y,"angle":angle,"frame":frame},{"t":1,"x":0,"y":end_y,"angle":angle if id == "death" else 0.0,"frame":frame if id == "death" else 0}],duration,loop)

func play_state(id: String) -> void:
	state = id
	animator.play(id)

func start_cast(id: String) -> void:
	if not library.has_animation(id): return
	last_cast = id
	cast_age = 0
	state = book.animations[book.skills[id].animation].state
	animator.play(id)
	animator.advance(0)

func react(kind: String, value: String, numbers: bool) -> void:
	if kind == "death":
		last_cast = ""
		play_state("death")
		return
	if numbers and not value.is_empty() and value not in ["+0","−0"]:
		var healing := kind=="heal"
		var magnitude := absi(value.replace("−","-").to_int())
		var previous: Dictionary = labels.back() if not labels.is_empty() else {}
		if previous.get("life",0.0) > .47 and previous.get("heal") == healing:
			previous.amount += magnitude
			previous.text = ("+" if healing else "−")+str(previous.amount)
		else:
			if labels.size() == 2: labels.pop_front()
			labels.append({"text":value,"amount":magnitude,"life":.64,"heal":healing})
	if kind in ["damage","heal"]: reaction = .17
	if last_cast == "" and data.hp > 0:
		play_state({"damage":"hit","heal":"heal","status":"buff","debuff":"debuff"}.get(kind,"hit"))

func advance(dt: float) -> void:
	clock += dt
	cast_age += dt
	position = data.pos
	var look: float = facing_override if facing_override != 0 else data.facing
	pivot.scale.x = look
	scale.x = 1
	var shading := Color.WHITE if data.side == 0 else Color(.90,.84,.91)
	shading.a = .16 if data.hidden else 1.0
	sprite.modulate = Color(.70,.82,1,.22) if data.hp <= 0 else shading
	reaction = maxf(0,reaction-dt)
	sprite.material.set_shader_parameter("strength",reaction*1.65)
	if last_cast != "":
		var s: Dictionary = book.skills[last_cast]
		if s.slot == "ultimate":
			state = "ultimate_start" if cast_age < s.duration*.25 else ("ultimate_finish" if cast_age >= s.duration*.8 else "ultimate_action")
		if cast_age >= s.duration:
			last_cast = ""
	if data.hp > 0 and last_cast == "":
		var wanted := "victory" if celebration else ("stun" if data.statuses.has("stun") or data.statuses.has("freeze") else ("run" if data.moving else "combat_idle"))
		if not animator.is_playing() or (state in ["run","combat_idle","stun","victory"] and state != wanted): play_state(wanted)
	animator.advance(dt)
	for label in labels: label.life -= dt
	labels = labels.filter(func(l): return l.life>0)
	queue_redraw()

func _draw() -> void:
	if data.is_empty(): return
	var friend: bool = data.side == 0
	var team := Color("#79f1d1") if friend else Color("#ff9c96")
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.35))
	draw_circle(Vector2.ZERO,30,Color(0.015,.045,.085,.45))
	draw_arc(Vector2.ZERO,31,0,TAU,32,Color(team,.8 if selection else .42),3 if selection else 2,true)
	if hitboxes: draw_arc(Vector2.ZERO,47,0,TAU,32,Color.CORAL,2,true)
	draw_set_transform(Vector2.ZERO)
	if data.hp <= 0: return
	var p := Vector2(-21,-91)
	draw_rect(Rect2(p-Vector2.ONE,Vector2(44,5)),Color("#112130"))
	draw_rect(Rect2(p,Vector2(42*float(data.hp)/data.max_hp,3)),team)
	if selection:
		var top := Vector2(0,-116)
		draw_colored_polygon(PackedVector2Array([top+Vector2(-4,0),top+Vector2(4,0),top+Vector2(0,4)]),team)
	if show_names:
		draw_string_outline(ThemeDB.fallback_font,Vector2(-45,-95),hero.name,HORIZONTAL_ALIGNMENT_CENTER,90,12,3,Color("#0e1e2a"))
		draw_string(ThemeDB.fallback_font,Vector2(-45,-95),hero.name,HORIZONTAL_ALIGNMENT_CENTER,90,12,Color.WHITE)
	var effects: Array = data.statuses.keys()
	effects.sort_custom(func(a,b): return book.statuses[a].priority > book.statuses[b].priority)
	for i in mini(3,effects.size()):
		var st: Dictionary = book.statuses[effects[i]]
		var c := Color(st.color)
		var at := Vector2(-14+i*12,-81)
		match st.shape:
			"dome","guard": draw_polyline(PackedVector2Array([at+Vector2(-5,-4),at+Vector2(5,-4),at+Vector2(4,2),at+Vector2(0,6),at+Vector2(-4,2),at+Vector2(-5,-4)]),c,2,true)
			"cross": draw_line(at-Vector2(4,0),at+Vector2(4,0),c,2); draw_line(at-Vector2(0,4),at+Vector2(0,4),c,2)
			"cage","sigil","rune": draw_polyline(PackedVector2Array([at+Vector2.UP*5,at+Vector2.RIGHT*4,at+Vector2.DOWN*5,at+Vector2.LEFT*4,at+Vector2.UP*5]),c,2,true)
			"net","shatter","echo": draw_line(at-Vector2(4,3),at+Vector2(4,3),c,2); draw_line(at-Vector2(4,-3),at+Vector2(4,-3),c,2)
			_: draw_circle(at,3.6,c)
		if i == 0:
			if st.shape == "dome": draw_arc(Vector2(0,-49),51,PI,TAU,28,Color(c,.55),2,true)
			else: draw_arc(Vector2(0,-4),24,clock*2,clock*2+2.2,16,Color(c,.65),2,true)
	for i in labels.size():
		var l: Dictionary = labels[i]
		var col := Color("#9affa8") if l.heal else Color("#fff0ce")
		col.a = clampf(l.life*3,0,1)
		var side_offset := -32.0 if data.side==0 else 13.0
		var at := Vector2(side_offset+i*13,-99-(.64-float(l.life))*44)
		draw_string_outline(ThemeDB.fallback_font,at,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,3,Color("#162332"))
		draw_string(ThemeDB.fallback_font,at,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,col)

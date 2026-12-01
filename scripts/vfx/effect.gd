extends Node2D

var kind := ""
var origin := Vector2.ZERO
var dest := Vector2.ZERO
var elapsed := 0.0
var life := .4
var radius := 1.0
var tint := Color.WHITE
var density := 6
var sheet: Texture2D
var emblem := -1
var footprint := ""
var intent := ""
var slot := ""
var hostile := false
var ribbon := Line2D.new()
var shard := Polygon2D.new()

func _ready() -> void:
	ribbon.width = 2.5
	ribbon.antialiased = true
	add_child(ribbon)
	add_child(shard)

func launch(cue: Dictionary, fx: Dictionary, a: Vector2, b: Vector2, strength: float, detail: int, time_scale: float, texture: Texture2D) -> void:
	kind = cue.kind
	origin = a
	dest = a if cue.get("anchor","") == "source" else b
	elapsed = 0
	life = maxf(.04,float(cue.life)*time_scale)
	radius = float(fx.scale)*strength
	tint = Color(fx.color)
	density = maxi(3,roundi(float(fx.particles)*[.32,.65,1.0][detail]))
	sheet = texture
	emblem = int(fx.get("emblem",-1))
	footprint = fx.get("footprint","")
	intent = fx.get("intent","")
	slot = fx.get("slot","")
	hostile = cue.get("enemy",false)
	z_index = 0 if cue.get("layer","front") == "ground" else 4
	ribbon.clear_points()
	ribbon.visible = false
	shard.visible = false
	visible = true
	queue_redraw()

func advance(dt: float) -> void:
	elapsed += dt
	if elapsed >= life: visible = false
	else: queue_redraw()

func ring(p: Vector2, r: float, color: Color, flat := .46, start := 0.0, end := TAU) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var v := Vector2.from_angle(lerpf(start,end,i/32.0))*r
		pts.append(p+Vector2(v.x,v.y*flat))
	draw_polyline(pts,color,2.5,true)

func spikes(p: Vector2, r: float, c: Color, spin: float, count: int) -> void:
	for i in count:
		var v := Vector2.from_angle(TAU*i/count+spin)
		draw_line(p+v*r*.53,p+v*r,c,2,true)

func arrow(p: Vector2, dir: Vector2, length: float, c: Color) -> void:
	draw_line(p-dir*length,p,c,2.6,true)
	draw_colored_polygon(PackedVector2Array([p+dir*5,p-dir*6+dir.orthogonal()*3.6,p-dir*6-dir.orthogonal()*3.6]),c)

func windup(t: float) -> void:
	var ground := dest - Vector2(0, 2)
	var support := intent in ["heal","guard"]
	var color := Color("#ffb18a") if hostile and not support else tint
	var core := Color(color, .55 + .40*t)
	var r := 27.0 if slot != "ultimate" else 43.0
	if intent in ["field","area","heal"]: r *= 1.24
	r *= radius
	if footprint in ["lane","bolt","fork","fan","backstab"]:
		var dir := origin.direction_to(dest)
		var side := dir.orthogonal()*5
		var from := origin+dir*20
		var to := dest-dir*12
		var poly := PackedVector2Array([from-side,to-side,to+side,from+side])
		if from.distance_to(to)>15:
			draw_colored_polygon(poly,Color(color,.13))
			draw_line(from-side,to-side,Color(color,.63),1.35,true)
			draw_line(from+side,to+side,Color(color,.63),1.35,true)
			arrow(from.lerp(to,t),dir,10,core)
	elif support:
		for i in 4:
			var a := PI*.5*i
			var offset := Vector2(cos(a)*r,sin(a)*r*.42)
			if intent=="heal":
				draw_line(ground+offset-Vector2(3,0),ground+offset+Vector2(3,0),core,2,true)
				draw_line(ground+offset-Vector2(0,3),ground+offset+Vector2(0,3),core,2,true)
			else:
				ring(ground,r,core,.45,a+.12,a+1.23)
	else:
		var n := 3 if intent=="near" else 6
		for i in n:
			var theta := i*TAU/n
			ring(ground,r,Color(color,.69),.42,theta+.12,theta+TAU/n-.12)
			var tip := Vector2(cos(theta)*r,sin(theta)*r*.42)
			draw_line(ground+tip*1.13,ground+tip*.85,core,2,true)
	ring(ground,r*(1.38-.38*t),Color(color,.24+t*.34),.42,-PI*.5,-PI*.5+TAU*maxf(.02,t))

func _draw() -> void:
	if not visible: return
	var t := clampf(elapsed/life,0,1)
	var c := Color(tint,clampf((1-t)*3,0,1))
	var a := origin-Vector2(0,47)
	var b := dest-Vector2(0,47)
	var d := a.direction_to(b)
	if d == Vector2.ZERO: d = Vector2.RIGHT
	var r := radius*(22+32*t)
	var p := a.lerp(b,ease(t,.65))
	var g := dest-Vector2(0,4)
	match kind:
		"secondary_warning":
			var ink := Color("#ffad85") if hostile and intent not in ["heal","guard"] else tint
			ink.a = .42+.24*t
			var rr := 16.0+5.0*(1.0-t)
			for angle in [0.0, PI]:
				ring(g,rr,ink,.4,angle+.25,angle+1.9)
		"contact":
			var at := dest-Vector2(0,24)
			var tiny := 4.0+t*8.0
			if intent in ["heal","guard"]:
				draw_line(at-Vector2(tiny*.6,0),at+Vector2(tiny*.6,0),c,1.6,true)
				draw_line(at-Vector2(0,tiny*.6),at+Vector2(0,tiny*.6),c,1.6,true)
			else:
				spikes(at,tiny,c,.4,4)
		"windup":
			windup(t)
		"impact":
			if sheet and emblem >= 0:
				var frame := Vector2(sheet.get_size()) / Vector2(3,2)
				var source := Rect2(Vector2(emblem%3, floori(emblem/3.0))*frame,frame)
				var size_px := (32.0 if slot=="basic" else (69.0 if slot=="ultimate" else 53.0))*radius
				size_px *= .72 + .28*sin(minf(1,t*2.4)*PI/2)
				var impact_center := dest-Vector2(0,21 if intent in ["heal","guard"] or emblem==1 else 41)
				var mirror := -1.0 if dest.x<origin.x and emblem in [0,4,5] else 1.0
				draw_set_transform(impact_center,0,Vector2(mirror,1))
				draw_texture_rect_region(sheet,Rect2(-Vector2.ONE*size_px*.5,Vector2.ONE*size_px),source,Color(1,1,1,c.a))
				draw_set_transform(Vector2.ZERO)
			elif sheet:
				var w := sheet.get_width()/4
				var h := sheet.get_height()
				var side := 96*radius
				draw_texture_rect_region(sheet,Rect2(b-Vector2.ONE*side/2,Vector2.ONE*side),Rect2(mini(3,int(t*4))*w,0,w,h),c)
			else: spikes(b,r,c,t,6)
		"arc","reverse","cleave","sweep","spiral":
			var spin := -1.0 if kind=="reverse" else 1.0
			var loops := 3 if kind in ["sweep","spiral"] else 1
			for i in loops:
				var angle := spin*(t*4.2+i*2.1)
				ring(b,r*(1+i*.18),c,.7,angle,angle+(3.15 if kind=="cleave" else 2.25))
		"dash","gust","gale","echo","blink":
			for i in (4 if kind in ["gale","echo"] else 2):
				var side := d.orthogonal()*(i-1)*8
				var bend := side+Vector2(0,-sin(t*PI)*12)
				draw_line(p-d*(26+i*6)+bend,p+bend,c,3,true)
				if kind=="blink" or kind=="echo": ring(p-d*15*i,15,c,.75)
		"crosscut","fang","shatter","thorns":
			var n := 2 if kind in ["crosscut","fang"] else 5
			for i in n:
				var offset := (i-(n-1)*.5)*10.0
				var v := Vector2(1 if i%2==0 else -1,-1).normalized()
				draw_line(b+Vector2(offset,0)-v*r*.8,b+Vector2(offset,0)+v*r,c,4,true)
		"drop","meteor","icicle","lance":
			p = b+Vector2(0,-125*(1-t)) if kind!="lance" else p
			if kind == "meteor":
				draw_circle(p,10*radius,c)
				draw_line(p,p+Vector2(20,-37),c,4,true)
			else:
				var v := d if kind=="lance" else Vector2.DOWN
				shard.visible = true
				shard.color = c
				shard.polygon = PackedVector2Array([p+v*13,p-v*19+v.orthogonal()*7,p-v*30,p-v*19-v.orthogonal()*7])
		"arrow","fork","volley","rain":
			var n := 1 if kind=="arrow" else (3 if kind=="fork" else density)
			for i in n:
				var spread := (i-(n-1)*.5)*9
				var v := Vector2(.29,.96) if kind in ["rain","volley"] else d
				var tip := b+Vector2(spread,sin(i*2.3)*14)-v*105*(1-t) if kind in ["rain","volley"] else p+d.orthogonal()*spread*t
				arrow(tip,v,26*radius,c)
		"ray","lightning","fissure":
			var pts := PackedVector2Array()
			for i in 9:
				var f := i/8.0
				var mid := a.lerp(b,f)
				if kind=="fissure": mid.y += 44
				if i>0 and i<8 and kind!="ray": mid += d.orthogonal()*sin(i*8+floor(t*5))*11
				pts.append(mid)
			ribbon.visible = true
			ribbon.default_color = c
			ribbon.points = pts
		"orb","ember","venom","dust","rubble","smoke","stars":
			var center := p if kind in ["orb","ember"] else b
			for i in density:
				var v := Vector2.from_angle(i*2.4+t)
				var dot: Vector2 = center+v*(r*t if kind!="orb" else 8)
				dot.y -= t*19 if kind in ["dust","smoke","venom","ember"] else 0
				if kind=="stars": spikes(dot,4.0,c,t,4)
				else: draw_circle(dot,(8 if kind=="smoke" else 3.8)*radius,c)
		"fist","nova","quake","crater","domain","halo","eclipse":
			var center := g if kind in ["quake","crater","domain"] else b
			ring(center,r,c,.35 if center==g else .9)
			if kind in ["domain","eclipse","quake"]: ring(center,r*1.5,c,.4 if center==g else .9)
			if kind in ["crater","fist","nova"]: spikes(center,r*1.23,c,0,8)
		"rune","sigil","reticle","orbit","charge":
			ring(g,r,c,.48)
			for i in (3 if kind=="rune" else 4):
				var ang := t*2+i*TAU/(3 if kind=="rune" else 4)
				var tip := Vector2(cos(ang)*r,sin(ang)*r*.48)
				draw_line(g+tip*.67,g+tip*1.12,c,2,true)
			if kind=="orbit" or kind=="charge": ring(b,r*.7,c,.8,t*4,t*4+3.6)
		"guard","dome","cage","net":
			if kind=="guard" or kind=="dome":
				ring(b,r,c,1,PI,TAU)
				ring(g,r,c,.31)
			else:
				for i in 5:
					var offset := Vector2((i-2)*11,0)
					draw_line(g+offset,g+offset+Vector2((2-i)*4,-r*1.6),c,2,true)
					if kind=="net": draw_line(g+offset,g-offset+Vector2(0,-r),c,1.5,true)
		"cross","bloom","blessing","notes","pillar","wings","crown","surge":
			for i in (3 if kind in ["cross","notes","blessing"] else 6):
				var base := b+Vector2((i-2)*9,sin(i*2+t*4)*10-t*15)
				match kind:
					"cross","blessing": draw_line(base-Vector2(4,0),base+Vector2(4,0),c,2,true); draw_line(base-Vector2(0,4),base+Vector2(0,4),c,2,true)
					"notes": draw_circle(base,3,c); draw_line(base+Vector2(2,0),base+Vector2(2,-8),c,2)
					"wings","crown": draw_line(b,base+Vector2((i-2)*6,-absf(i-2)*8),c,3,true)
					_: draw_line(base+Vector2(0,11),base+Vector2(0,-r*.7),c,2,true)
		_: spikes(b,r,c,t,5)

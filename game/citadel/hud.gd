extends Control

const Art=preload("res://game/citadel/art.gd")
const NAV=[["crew","Đồng đội","crew"],["formation","Đội hình","formation"],["town","Thành trì","town"],["gear","Trang bị","gear"],["bag","Túi đồ","bag"]]
const QUICK=[["quests","Nhiệm vụ","quest"],["event","Sự kiện","event"],["mail","Thư","mail"],["daily","Điểm danh","daily"],["settings","Cài đặt","settings"]]
var handles:Dictionary
var profile
var target:Callable
var face:TextureRect
var player_name:Label
var level:Label
var power:Label
var xp:=ProgressBar.new()
var wallet:=Control.new()
var money:=[]
var shade_top:=TextureRect.new()
var shade_bottom:=TextureRect.new()
var chest_status:Label
var stage:Label
var main_action:Label
var lock_icons:=[]
var title:Label
var transition:=AnimationPlayer.new()

func setup(p,keys:Dictionary,action:Callable) -> void:
	profile=p
	handles=keys
	target=action
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	for shade in [shade_top,shade_bottom]:
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("#160f27d0"),Color("#160f2700")])
		var tex:=GradientTexture2D.new()
		tex.gradient=gradient
		tex.fill_to=Vector2(0,1)
		shade.texture=tex
		shade.flip_v=shade==shade_bottom
		shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(shade)
	var bio:=button("profile","Hồ sơ chủ tướng")
	bio.texture_normal=Art.image("decor/nameplate")
	face=Art.picture(bio,null)
	player_name=Art.label(bio,16,HORIZONTAL_ALIGNMENT_LEFT)
	level=Art.label(bio,12,HORIZONTAL_ALIGNMENT_LEFT)
	power=Art.label(bio,12,HORIZONTAL_ALIGNMENT_LEFT)
	xp.show_percentage=false
	xp.custom_minimum_size=Vector2.ZERO
	xp.mouse_filter=MOUSE_FILTER_IGNORE
	var rail:=StyleBoxFlat.new()
	rail.bg_color=Color("#48273d")
	xp.add_theme_stylebox_override("background",rail)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("#f6c263")
	xp.add_theme_stylebox_override("fill",fill)
	bio.add_child(xp)
	title=Art.label(self,24)
	title.text="Thành Trì Mạo Hiểm Giả"
	add_child(wallet)
	wallet.mouse_filter=MOUSE_FILTER_IGNORE
	Art.picture(wallet,Art.image("decor/nameplate"),true).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for item in ["gold","stamina","materials"]:
		money.append([Art.picture(wallet,Art.image("hud/"+item)),Art.label(wallet,14,HORIZONTAL_ALIGNMENT_LEFT)])
	for spec in NAV+QUICK:
		var b:=button(spec[0],spec[1])
		var tex:=Art.image("hud/"+str(spec[2]))
		Art.picture(b,tex)
		Art.label(b,12).text=spec[1]
		if spec[0] in ["mail","daily","event"]:
			b.disabled=true
			b.mouse_default_cursor_shape=CURSOR_ARROW
			b.modulate=Color("#b3a9ae")
			b.tooltip_text=spec[1]+" · Chưa mở"
			b.accessibility_name=b.tooltip_text
			lock_icons.append(Art.picture(b,Art.image("hud/lock")))
	var chest:=button("chest","Rương AFK")
	Art.picture(chest,Art.image("buildings/chest"))
	chest_status=Art.label(chest,12)
	var go:=button("battle","Vào hầm")
	go.texture_normal=Art.image("decor/action")
	Art.picture(go,Art.image("hud/fight"))
	main_action=Art.label(go,20)
	main_action.text="Vào hầm"
	stage=Art.label(go,12)
	add_child(transition)
	var anim:=Animation.new()
	anim.length=.18
	var track:=anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track,NodePath(".:modulate"))
	anim.track_insert_key(track,0,Color(1,1,1,.75))
	anim.track_insert_key(track,.18,Color.WHITE)
	var lib:=AnimationLibrary.new()
	lib.add_animation("arrive",anim)
	transition.add_animation_library("",lib)
	visibility_changed.connect(func():
		if is_visible_in_tree(): transition.play("arrive"))

func button(key:String,caption:String) -> TextureButton:
	var b:=Art.touch(self,caption,target.bind(key))
	handles[key]=b
	return b

func rect(control:Control,pos:Vector2,extent:Vector2) -> void:
	control.position=pos.round()
	control.size=extent.round()

func layout(r:Rect2) -> void:
	var w:=r.size.x
	var h:=r.size.y
	rect(shade_top,r.position-Vector2.ONE*4,Vector2(w+8,clampf(h*.20,64,140)))
	rect(shade_bottom,Vector2(r.position.x-4,r.end.y-h*.17),Vector2(w+8,h*.17+4))
	var small:=w<820 or h<460
	var pad:=3.0 if small else 8.0
	var row:=clampf(h*.099,43,78)
	var bio:TextureButton=handles.profile
	var bw:=clampf(w*.24,164,295)
	rect(bio,r.position,Vector2(bw,row+12))
	var portrait_h:=row*.90
	rect(face,Vector2(9,3),Vector2.ONE*portrait_h)
	var x:=portrait_h+10
	var text_w:=bw-x-12
	player_name.add_theme_font_size_override("font_size",12 if small else 17)
	rect(player_name,Vector2(x,1),Vector2(text_w,row*.35))
	for l in [level,power]: l.add_theme_font_size_override("font_size",10 if small else 13)
	rect(level,Vector2(x,row*.32),Vector2(text_w,row*.3))
	rect(power,Vector2(x,row*.59),Vector2(text_w,row*.3))
	rect(xp,Vector2(x,row*.96),Vector2(text_w,3))
	var ww:=clampf(w*.285,186,375)
	rect(wallet,Vector2(r.end.x-ww,r.position.y),Vector2(ww,row*.63))
	var space:=(ww-23)/3.0
	for i in money.size():
		var icon_size:=row*.39
		var start:=Vector2(12+i*space,0)
		rect(money[i][0],start+Vector2(0,row*.12),Vector2.ONE*icon_size)
		money[i][1].add_theme_font_size_override("font_size",10 if small else 14)
		rect(money[i][1],start+Vector2(icon_size+1,0),Vector2(space-icon_size-1,row*.63))
	var qwidth:=clampf(w*.055,42,62)
	for i in QUICK.size():
		var b:Control=handles[QUICK[i][0]]
		rect(b,Vector2(r.end.x-qwidth*(5-i),r.position.y+row*.64),Vector2(qwidth,maxf(42,row*.85)))
		var ih:=row*.53
		rect(b.get_child(0),Vector2((qwidth-ih)*.5,0),Vector2.ONE*ih)
		var l:Label=b.get_child(1)
		l.add_theme_font_size_override("font_size",10 if small else 12)
		rect(l,Vector2(0,ih-1),Vector2(qwidth,row*.28+2))
		if b.get_child_count()>2: rect(b.get_child(2),Vector2(qwidth*.66,ih*.49),Vector2.ONE*ih*.53)
	title.visible=w>=600
	title.add_theme_font_size_override("font_size",15 if small else 23)
	rect(title,Vector2(r.position.x+bw,r.position.y+4),Vector2(w-bw-ww,row*.55))
	var foot_h:=clampf(h*.115,45,84)
	var nw:=clampf(w*.075,51,100)
	for i in NAV.size():
		var b:Control=handles[NAV[i][0]]
		rect(b,Vector2(r.position.x+pad+i*nw,r.end.y-foot_h),Vector2(nw,foot_h))
		var ih:=foot_h*.70
		rect(b.get_child(0),Vector2((nw-ih)*.5,0),Vector2.ONE*ih)
		b.get_child(1).add_theme_font_size_override("font_size",10 if small else 14)
		rect(b.get_child(1),Vector2(0,ih-2),Vector2(nw,foot_h-ih+2))
	var gw:=clampf(w*.19,137,268)
	var gh:=foot_h*1.08
	var go:TextureButton=handles.battle
	rect(go,r.end-Vector2(gw,gh),Vector2(gw,gh))
	rect(go.get_child(0),Vector2(gw*.075,gh*.13),Vector2.ONE*gh*.64)
	main_action.add_theme_font_size_override("font_size",16 if small else 22)
	rect(main_action,Vector2(gw*.29,gh*.10),Vector2(gw*.57,gh*.47))
	stage.add_theme_font_size_override("font_size",10 if small else 13)
	rect(stage,Vector2(gw*.22,gh*.52),Vector2(gw*.68,gh*.31))
	var chest:Control=handles.chest
	var cw:=clampf(w*.095,63,106)
	rect(chest,Vector2(r.end.x-gw-cw-5,r.end.y-foot_h),Vector2(cw,foot_h))
	rect(chest.get_child(0),Vector2((cw-foot_h*.89)*.5,0),Vector2(foot_h*.89,foot_h*.74))
	rect(chest_status,Vector2(0,foot_h*.69),Vector2(cw,foot_h*.31))
	chest_status.add_theme_font_size_override("font_size",10 if small else 14)

func refresh(portrait:Texture2D,rating:int) -> void:
	var d:Dictionary=profile.data
	var hero:Dictionary=d.hero
	face.texture=portrait
	player_name.text=hero.name
	level.text="Cấp %d · Hạng %s" % [hero.level,hero.adventure_rank]
	power.text="Đội %d LC" % rating
	xp.max_value=profile.xp_goal()
	xp.value=d.xp
	money[0][1].text=str(d.gold)
	money[1][1].text="%d/%d" % [d.stamina,profile.MAPS.stamina_cap]
	money[2][1].text=str(d.materials)
	wallet.accessibility_name="Vàng %d, thể lực %d, nguyên liệu %d" % [d.gold,d.stamina,d.materials]
	var seconds:=int(d.get("afk_chest",{}).get("seconds",0))
	chest_status.text="Đầy · 8 giờ" if seconds>=profile.AFK_CAP else ("%dh %02dp" % [seconds/3600,(seconds%3600)/60] if seconds>=60 else "Rương AFK")
	handles.chest.tooltip_text="Rương AFK · "+chest_status.text
	handles.chest.modulate=Color(1.18,1.14,.94) if seconds else Color.WHITE
	handles.battle.tooltip_text="Hầm Tro Tàn · Đã vượt %d ải" % d.best_stage
	stage.text="Hầm Tro Tàn · %d" % d.stage

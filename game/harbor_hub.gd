extends Control

signal destination(key:String)
const Art=preload("res://game/hero_art.gd")
const Catalog=preload("res://game/guild/catalog.gd")
const HALL_ART=preload("res://art/dungeon/ash-hall.webp")
const INK=Color("#142836")
const GOLD=Color("#e2bd78")
const IVORY=Color("#fff4d7")
const AQUA=Color("#e4bbfa")
const ANCHORS=[Vector2(.48,.77),Vector2(.36,.74),Vector2(.60,.73),Vector2(.28,.73),Vector2(.68,.72),Vector2(.55,.70)]
var profile
var crew:Array=[]
var handles:Dictionary={}
var elapsed:=0.0
var ui_icons:Texture2D
var safe_box:Rect2
var focus_id:=""
var hud_title:String
var team_rating := ""
var title_face:=SystemFont.new()

func setup(p) -> void:
	title_face.font_names=PackedStringArray(["Times New Roman","Noto Serif","serif"])
	title_face.font_weight=700
	profile=p
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_icons=load("res://art/dungeon/emblems.svg")
	for pair in [["profile","Hồ sơ người giữ ấn"],["lore","Sổ khắc ấn"],["routes","Bản đồ"],["tower","Tháp Bóng Tối"],["guild","Công hội"],["crew","Đồng đội"],["formation","Đội hình"],["gear","Trang bị"],["battle","Vào hầm"]]:
		var b:=Button.new()
		b.flat=true
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.tooltip_text=pair[1]
		b.accessibility_name=pair[1]
		for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.pressed.connect(func(): destination.emit(pair[0]))
		b.focus_entered.connect(func(): focus_id=pair[0]; queue_redraw())
		b.focus_exited.connect(func(): focus_id=""; queue_redraw())
		add_child(b)
		handles[pair[0]]=b
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	resized.connect(layout_hud)
	refresh_party()
	layout_hud()

func refresh_party() -> void:
	crew.clear()
	for h in profile.party():
		var definition:Dictionary=Catalog.all().get(h.get("guild_id",""),{})
		var texture:Texture2D=Art.starter_texture(h.job,h.gender) if definition.is_empty() else load(definition.full_art_asset)
		crew.append({"texture":texture,"name":h.name})
	hud_title=profile.data.hero.name
	refresh_power()

func refresh_power() -> void:
	var slots: Array = profile.formations.active()
	team_rating = "Đội %d LC · ×%.2f" % [profile.formations.power(slots),profile.formations.power_factor(slots)]
	queue_redraw()

func layout_hud() -> void:
	var r:=Rect2(Vector2.ZERO,size)
	if OS.get_name() in ["Android","iOS"]:
		var safe:=DisplayServer.get_display_safe_area()
		var ratio:=size/Vector2(get_window().size)
		if safe.has_area(): r=r.intersection(Rect2(Vector2(safe.position)*ratio,Vector2(safe.size)*ratio))
	safe_box=r.grow(-8)
	var o:=safe_box.position
	var w:=safe_box.size.x
	var h:=safe_box.size.y
	var narrow:=w<500
	var primary_w:=132.0 if narrow else 180.0
	place("profile",o+Vector2(2,0),Vector2(minf(w*.49,245),54))
	place("lore",o+Vector2(2,55),Vector2(159,43))
	var pin_y:=clampf(h*.33,102,h*.48)
	place("routes",o+Vector2(w*.09,pin_y),Vector2(92,71))
	place("tower",o+Vector2(w*.48-50,maxf(49,pin_y-48) if not narrow else 84),Vector2(106,71))
	place("guild",o+Vector2(w*.77-24,pin_y+12),Vector2(98,71))
	var side:=47.0 if narrow else 65.0
	for i in 3:
		place(["crew","formation","gear"][i],o+Vector2(3+i*side,h-66),Vector2(side,64))
	place("battle",o+Vector2(w-primary_w-3,h-60),Vector2(primary_w,57))
	queue_redraw()

func place(id:String,pos:Vector2,dim:Vector2) -> void:
	var b:Button=handles[id]
	b.position=pos.round()
	b.size=dim

func _process(dt:float) -> void:
	elapsed=fmod(elapsed+dt,1000)
	queue_redraw()

func txt(value:String,at:Vector2,width:float,pt:int,tint:Color=IVORY,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = title_face if pt>=20 else ThemeDB.fallback_font
	draw_string_outline(font,at,value,align,width,pt,4,Color("#132135dd"))
	draw_string(font,at,value,align,width,pt,tint)

func emblem(index:int,r:Rect2) -> void:
	if not ui_icons:return
	var cell:=ui_icons.get_size()/Vector2(3,2)
	draw_texture_rect_region(ui_icons,r,Rect2(Vector2(index%3,floori(index/3.0))*cell,cell))

func plate(r:Rect2,fill:Color,rim:Color,cut:=9.0) -> void:
	var p:=r.position
	var q:=r.end
	var pts:=PackedVector2Array([p+Vector2(cut,0),Vector2(q.x,p.y),q-Vector2(0,cut),q-Vector2(cut,0),Vector2(p.x,q.y),p+Vector2(0,cut)])
	draw_colored_polygon(pts,fill)
	pts.append(pts[0])
	draw_polyline(pts,rim,1.4,true)

func _draw() -> void:
	if not profile or handles.is_empty() or size.x<1 or size.y<1:return
	var crop:=size/maxf(size.x/HALL_ART.get_width(),size.y/HALL_ART.get_height())
	draw_texture_rect_region(HALL_ART,Rect2(Vector2.ZERO,size),Rect2((HALL_ART.get_size()-crop)*Vector2(.5,.58),crop))
	var top:=Color("#170e20ce")
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),Vector2(size.x,95),Vector2(0,95)]),PackedColorArray([top,top,Color.TRANSPARENT,Color.TRANSPARENT]))
	draw_polygon(PackedVector2Array([Vector2(0,size.y-100),size-Vector2(0,100),size,Vector2(0,size.y)]),PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT,top,top]))
	# Draw back to front so the party stands on the sanctuary floor.
	for i in range(crew.size()-1,-1,-1):
		var h:Dictionary=crew[i]
		var tex:Texture2D=h.texture
		if not tex:continue
		var foot:Vector2=safe_box.position+safe_box.size*ANCHORS[i]
		var extent:=minf(safe_box.size.y*.41,safe_box.size.x*.23)*(1.0 if i==0 else .76)
		var dim:=tex.get_size()*extent/maxf(tex.get_width(),tex.get_height())
		draw_set_transform(foot,0,Vector2(1,.25))
		draw_circle(Vector2.ZERO,extent*.20,Color("#211c2c65"))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		var breathe:=sin(elapsed*2.2+i)*.012
		dim.y*=1+breathe
		draw_texture_rect(tex,Rect2(foot-dim*Vector2(.5,1),dim),false)
	for i in 12:
		var x:=fmod(i*.143+elapsed*.004,1.0)*size.x
		var y:float=size.y*(.36+.29*fmod(i*.237,1.0))+sin(elapsed+i)*4
		draw_circle(Vector2(x,y),1.4,Color(1,.9,.64,.4+.22*sin(elapsed*1.4+i)))
	var pr:Rect2=handles.profile.get_rect()
	plate(pr,Color("#271d2de9"),GOLD)
	var leader:Dictionary=profile.data.hero
	draw_texture_rect(Art.starter_texture(leader.job,leader.gender),Rect2(pr.position,Vector2(51,51)),false)
	var x0:=pr.position+Vector2(51,20)
	txt(hud_title,x0,pr.size.x-56,16)
	txt("Cấp %d · Hạng %s"%[leader.level,leader.get("adventure_rank","F")],x0+Vector2(0,18),pr.size.x-56,12,AQUA)
	var exp_width:=pr.size.x-65
	draw_rect(Rect2(x0+Vector2(0,24),Vector2(exp_width,3)),Color("#304c57"))
	draw_rect(Rect2(x0+Vector2(0,24),Vector2(exp_width*clampf(float(profile.data.xp)/profile.xp_goal(),0,1),3)),GOLD)
	var right:=safe_box.end.x
	var wallet:=Rect2(right-minf(safe_box.size.x*.46,228),safe_box.position.y+2,minf(safe_box.size.x*.46,228),32)
	plate(wallet,Color("#211a29e8"),Color("#a78c61"))
	txt("%d vàng   ·   %d/%d TL"%[profile.data.gold,profile.data.stamina,profile.MAPS.stamina_cap],wallet.position+Vector2(4,21),wallet.size.x-8,14,IVORY,HORIZONTAL_ALIGNMENT_CENTER)
	var rating_box := Rect2(wallet.position+Vector2(0,34), Vector2(wallet.size.x,24))
	plate(rating_box,Color("#211a29e8"),Color("#a78c61"))
	txt(team_rating,rating_box.position+Vector2(3,17),rating_box.size.x-6,13,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	var codex: Rect2 = handles.lore.get_rect()
	plate(codex,Color("#2e2030e5"),GOLD,6)
	txt("Đại Sảnh Tro",codex.position+Vector2(8,21),143,19,IVORY)
	txt("Sổ khắc ấn  ›",codex.position+Vector2(8,36),143,12,GOLD)
	for pair in [["routes",1,"Bản đồ"],["tower",0,"Tháp Bóng Tối"],["guild",2,"Công hội"]]:
		var rect:Rect2=handles[pair[0]].get_rect()
		var center:=Vector2(rect.get_center().x,rect.position.y+22+sin(elapsed*1.7+pair[1])*2)
		draw_circle(center,23,Color("#302132ec"))
		draw_arc(center,23,0,TAU,40,GOLD,1.5,true)
		emblem(pair[1],Rect2(center-Vector2(22,22),Vector2(44,44)))
		plate(Rect2(rect.position+Vector2(5,43),rect.size-Vector2(10,47)),Color("#2c1e30ed"),GOLD,5)
		txt(pair[2],rect.position+Vector2(2,60),rect.size.x-4,14,IVORY,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var key:String=["crew","formation","gear"][i]
		var r:Rect2=handles[key].get_rect()
		var center:=r.get_center()-Vector2(0,8)
		draw_circle(center,22,Color("#2e2136ee"))
		draw_arc(center,22,0,TAU,40,GOLD,1.4,true)
		emblem(i+3,Rect2(center-Vector2.ONE*21,Vector2.ONE*42))
		txt(["Đồng đội","Đội hình","Trang bị"][i],r.position+Vector2(0,60),r.size.x,13,IVORY,HORIZONTAL_ALIGNMENT_CENTER)
	var go:Rect2=handles.battle.get_rect()
	plate(go,Color("#72452a"),Color("#ffe6a2"),14)
	plate(go.grow(-4),Color("#855533"),Color("#dbad6c"),10)
	draw_line(go.position+Vector2(16,3),go.position+Vector2(go.size.x-3,3),Color("#ffe1a1"),2)
	emblem(0,Rect2(go.position+Vector2(4,5),Vector2(45,45)))
	txt("Vào hầm",go.position+Vector2(51,25),go.size.x-54,21,GOLD)
	txt("Hầm Tro Tàn · %d"%profile.data.stage,go.position+Vector2(51,44),go.size.x-54,12)
	for key in handles:
		var b:Button=handles[key]
		if b.has_focus(): draw_rect(b.get_rect().grow(-1),Color("#ffe4a9b5"),false,1.5)

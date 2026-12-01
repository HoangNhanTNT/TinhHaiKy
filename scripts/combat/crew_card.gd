extends Button

var book
var id := ""
var portrait: AtlasTexture
var accent := Color.WHITE
var health := 1.0
var rage := .0
var selected := false
var ready_pulse := 0.0
var role_names := {"Swordsman":"Kiếm sĩ","Fighter":"Đấu sĩ","Mage":"Pháp sư","Priest":"Tư tế","Archer":"Cung thủ","Rogue":"Thích khách"}

func setup(catalog, hero_id: String) -> void:
	book=catalog
	id=hero_id
	var h: Dictionary=book.heroes[id]
	accent=Color(h.color)
	portrait=AtlasTexture.new()
	portrait.atlas=load(h.sheet)
	portrait.region=Rect2(50,4,156,158)
	flat=true
	tooltip_text=h.name+" · "+role_names[h.job]+"\n"+book.skills[h.skills[5]].name.vi
	custom_minimum_size=Vector2(105,62)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	accessibility_name=h.name+" · "+role_names[h.job]
	queue_redraw()

func update_unit(unit: Dictionary, active: bool, time: float) -> void:
	health=clampf(unit.hp/unit.max_hp,0,1)
	rage=clampf(unit.rage/100.,0,1)
	selected=active
	ready_pulse=(sin(time*6.)+1.)*.5
	queue_redraw()

func _draw() -> void:
	if not portrait: return
	var bounds:=Rect2(Vector2.ZERO,size)
	var base:=Color("#16323e") if selected or is_hovered() else Color("#10252e")
	if health<=0: base=Color("#162129")
	draw_rect(bounds,base)
	draw_rect(bounds,accent if selected else Color("#38505a"),false,2 if selected else 1)
	draw_rect(Rect2(1,1,3,size.y-2),accent)
	var edge:=minf(47.,size.x*.33)
	var plate:=Rect2(7,5,edge,edge)
	draw_rect(plate,Color("#0c202a"))
	draw_texture_rect(portrait,plate,false,Color.WHITE if health>0 else Color(.56,.57,.63,.65))
	var x:=plate.end.x+5
	var width:=maxf(18,size.x-x-6)
	var title_color:=Color("#ffdf9e") if selected else Color("#ecf2e8")
	draw_string(ThemeDB.fallback_font,Vector2(x,22),book.heroes[id].name,HORIZONTAL_ALIGNMENT_LEFT,width,14,title_color)
	if width>49:
		var subtitle: String=role_names[book.heroes[id].job]
		if rage>=1: subtitle="NỘ SẴN SÀNG"
		draw_string(ThemeDB.fallback_font,Vector2(x,40),subtitle,HORIZONTAL_ALIGNMENT_LEFT,width,10,Color("#ffdc92") if rage>=1 else Color("#9ab6bc"))
	var w:=size.x-14
	draw_rect(Rect2(7,size.y-12,w,3),Color("#09151e"))
	draw_rect(Rect2(7,size.y-12,w*health,3),Color("#78cfb6"))
	draw_rect(Rect2(7,size.y-6,w,2),Color("#182028"))
	draw_rect(Rect2(7,size.y-6,w*rage,2),Color("#ffe39b").lerp(Color("#f4aa57"),ready_pulse if rage>=1 else .4))
	if has_focus(): draw_rect(bounds.grow(-3),Color("#dfc388"),false,1)

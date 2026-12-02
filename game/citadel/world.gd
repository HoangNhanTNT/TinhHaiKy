extends Node2D

const Art=preload("res://game/citadel/art.gd")
const Looks=preload("res://game/party/profession_art.gd")
const BaseArt=preload("res://game/hero_art.gd")
const Catalog=preload("res://game/guild/catalog.gd")
# Anchors mark each building's threshold in the 1920 × 1080 composition.
const SITES=[
	["routes","Bản đồ","map",.12,.45,.155],["tower","Tháp Bóng Tối","tower",.355,.44,.13],
	["guild","Công hội","guild",.60,.46,.16],["arena","Đấu trường","arena",.86,.46,.16],
	["forge","Xưởng rèn","forge",.205,.685,.16],["gate","Cổng Mê Cung","gate",.515,.67,.15],
	["shop","Cửa hàng","shop",.805,.69,.155],["archive_ruin","Cổ thư viện","archive",.948,.63,.080]]
const FEET=[Vector2(.37,.775),Vector2(.085,.73),Vector2(.66,.75),Vector2(.24,.837),Vector2(.53,.835),Vector2(.885,.80)]
var depth:=Node2D.new()
var signs:=Node2D.new()
var facade:={}
var actors:Array=[]
var crew:Array=[]
var props:=[]
var background:=Sprite2D.new()
var cloud:=Sprite2D.new()
var ivy:=Sprite2D.new()
var particles:=GPUParticles2D.new()
var viewport_size:=Vector2.ONE
var target:Callable
var time:=0.0
var shadow_texture:GradientTexture2D
var locked_note:TextureRect
var guild_light:TextureRect

func sprite(parent:Node, tex:Texture2D) -> Sprite2D:
	var s:=Sprite2D.new()
	s.texture=tex
	parent.add_child(s)
	return s

func setup(handles:Dictionary, action:Callable) -> void:
	target=action
	add_child(background)
	background.texture=Art.image("sunset")
	add_child(cloud)
	cloud.texture=Art.image("decor/cloud")
	cloud.modulate.a=.49
	add_child(depth)
	depth.y_sort_enabled=true
	add_child(signs)
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color("#30213399"),Color("#30213300")])
	shadow_texture=GradientTexture2D.new()
	shadow_texture.gradient=gradient
	shadow_texture.fill=GradientTexture2D.FILL_RADIAL
	shadow_texture.fill_from=Vector2(.5,.5)
	shadow_texture.fill_to=Vector2(.99,.5)
	for site in SITES:
		var pivot:=Node2D.new()
		depth.add_child(pivot)
		var shadow:=sprite(pivot,shadow_texture)
		var button:=Art.touch(pivot,site[1],target.bind(site[0]))
		button.texture_normal=Art.image("buildings/"+str(site[2]))
		var mask:=BitMap.new()
		mask.create_from_image_alpha(button.texture_normal.get_image(),.18)
		button.texture_click_mask=mask
		var plaque:=Art.touch(signs,site[1],target.bind(site[0]))
		plaque.texture_normal=Art.image("decor/nameplate")
		plaque.focus_mode=Control.FOCUS_NONE
		var caption:=Art.label(plaque,13)
		caption.text=site[1]
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		facade[site[0]]=[pivot,button,plaque,caption,shadow]
		handles[site[0]]=button
		if site[0]=="archive_ruin":
			button.disabled=true
			plaque.disabled=true
			button.modulate=Color("#958d99")
			button.tooltip_text="Cổ thư viện · Chưa mở"
			locked_note=Art.picture(button,Art.image("hud/lock"))
		if site[0]=="guild": guild_light=Art.picture(button,Art.image("decor/wisp"))
	for prop in [["flag",.278,.51,.115],["flag",.708,.51,.105],["torch",.414,.67,.08],["torch",.606,.665,.078],["edda",.714,.65,.112]]:
		var pivot:=Node2D.new()
		depth.add_child(pivot)
		var s:=sprite(pivot,Art.image("decor/"+str(prop[0])))
		s.centered=false
		s.offset=Vector2(-s.texture.get_width()*.5,-s.texture.get_height())
		props.append([pivot,s,prop])
		if prop[0]=="edda":
			var speak:=Art.touch(pivot,"Edda · Người chép khế ước",action.bind("lore"))
			handles.lore=speak
			pivot.set_meta("speaker",speak)
	add_child(ivy)
	ivy.texture=Art.image("decor/ivy")
	ivy.centered=false
	add_child(particles)
	var process:=ParticleProcessMaterial.new()
	process.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents=Vector3(400,80,1)
	process.direction=Vector3(.4,-1,0)
	process.spread=22
	process.initial_velocity_min=5
	process.initial_velocity_max=11
	process.gravity=Vector3.ZERO
	process.scale_min=.025
	process.scale_max=.055
	particles.process_material=process
	particles.texture=Art.image("decor/wisp")
	particles.amount=16
	particles.lifetime=5
	particles.preprocess=2
	particles.modulate=Color(1,.79,.68,.60)

func party(records:Array) -> void:
	for unit in actors:
		depth.remove_child(unit.pivot)
		unit.pivot.queue_free()
	actors.clear()
	crew.clear()
	for h in records:
		var tex:=Looks.full(h)
		var pivot:=Node2D.new()
		depth.add_child(pivot)
		var shadow:=sprite(pivot,shadow_texture)
		var actor:=sprite(pivot,tex)
		actor.centered=false
		var walk:Texture2D
		var def:Dictionary=Catalog.all().get(h.get("guild_id",""),{})
		if not def.is_empty() and def.animation_config!="illustrated": walk=load(def.sheet)
		elif def.is_empty() and h.tier==1 and (h.job=="Swordsman" or not BaseArt.uses_starter_master(h.job,h.gender)):
			walk=BaseArt.sheet_texture(h.job,h.gender)
		var btn:=Art.touch(pivot,h.name+" · Hồ sơ",target.bind("actor/"+str(h.character_id)))
		actors.append({"pivot":pivot,"actor":actor,"shadow":shadow,"tex":tex,"walk":walk,"btn":btn})
		crew.append({"texture":tex,"name":h.name})
	layout(viewport_size)

func layout(dim:Vector2) -> void:
	viewport_size=dim
	if dim.x<5 or facade.is_empty(): return
	background.scale=Vector2.ONE*maxf(dim.x/background.texture.get_width(),dim.y/background.texture.get_height())*1.022
	background.position=dim*.5
	cloud.scale=Vector2.ONE*dim.x*.24/cloud.texture.get_width()
	ivy.scale=Vector2.ONE*dim.x*.15/ivy.texture.get_width()
	ivy.position=Vector2(0,dim.y-ivy.texture.get_height()*ivy.scale.y)
	particles.position=dim*Vector2(.5,.48)
	particles.visibility_rect=Rect2(-dim,dim*2)
	for site in SITES:
		var parts:Array=facade[site[0]]
		var btn:TextureButton=parts[1]
		var tex:=btn.texture_normal
		var width:=minf(dim.x*float(site[5]),dim.y*.282*tex.get_width()/tex.get_height())
		var extent:=Vector2(width,width*tex.get_height()/tex.get_width())
		parts[0].position=dim*Vector2(site[3],site[4])
		parts[4].scale=extent*Vector2(1.12,.29)/shadow_texture.get_size()
		btn.position=-extent*Vector2(.5,1)
		btn.size=extent
		var pw:=clampf(dim.x*.101,71,150)
		var ph:=clampf(dim.y*.045,18,32)
		parts[2].size=Vector2(pw,ph)
		parts[2].position=parts[0].position+Vector2(-pw*.5,-ph*.65)
		parts[3].add_theme_font_size_override("font_size",clampi(roundi(ph*.62),11,17))
		if site[0]=="archive_ruin":
			locked_note.size=Vector2.ONE*ph
			locked_note.position=extent*Vector2(.42,.48)
			parts[2].visible=dim.x>=880
		if site[0]=="guild":
			guild_light.size=Vector2.ONE*ph
			guild_light.position=Vector2(extent.x*.75,extent.y*.33)
	for p in props:
		var spec:Array=p[2]
		p[0].position=dim*Vector2(spec[1],spec[2])
		p[1].scale=Vector2.ONE*dim.y*float(spec[3])/p[1].texture.get_height()
		if p[0].has_meta("speaker"):
			var btn:TextureButton=p[0].get_meta("speaker")
			btn.size=Vector2.ONE*maxf(32,dim.y*float(spec[3]))
			btn.position=-btn.size*Vector2(.5,1)
	for i in actors.size():
		var a:Dictionary=actors[i]
		var height:=minf(dim.y*(.154 if i==0 else .121),dim.x*.10)
		a.extent=height
		a.pivot.position=dim*FEET[i]
		a.btn.size=Vector2.ONE*maxf(32,height)
		a.btn.position=-a.btn.size*Vector2(.5,1)
		a.shadow.scale=Vector2(height*.78,height*.17)/shadow_texture.get_size()
	animate(0)

func animate(dt:float) -> void:
	time=fmod(time+dt,6000.0)
	var dim:=viewport_size
	var phase:=sin(time*.16)
	background.position=dim*.5+Vector2(phase*dim.x*.003,0)
	cloud.position=dim*Vector2(.33+.12*sin(time*.055),.12)
	ivy.rotation=sin(time*.45)*.008
	for p in props:
		var s:Sprite2D=p[1]
		if p[2][0]=="flag": s.skew=sin(time*2.6+p[2][1]*8)*.045
		elif p[2][0]=="torch": s.self_modulate=Color.WHITE*(1.03+.10*sin(time*7.7+p[2][1]*6))
	for key in ["tower","gate"]:
		facade[key][1].modulate=Color(1.03+.045*sin(time*2),1,1.04+.08*sin(time*2))
	for i in actors.size():
		var a:Dictionary=actors[i]
		var s:Sprite2D=a.actor
		var cycle:=fmod(time+i*3.6,21.0)
		var walking:bool=a.walk!=null and cycle<4
		var offset:=sin(cycle*PI*.5)*dim.x*.012 if walking else 0.
		a.pivot.position=dim*FEET[i]+Vector2(offset,0)
		s.frame=0
		s.texture=a.walk if walking else a.tex
		s.hframes=6 if walking else 1
		s.frame=(floori(cycle*5)%2) if walking else 0
		var frame_size:=Vector2(s.texture.get_width()/float(s.hframes),s.texture.get_height())
		s.offset=-frame_size*Vector2(.5,1)
		s.scale=Vector2.ONE*a.extent/maxf(frame_size.x,frame_size.y)
		s.scale.y*=1+.014*sin(time*2.4+i)

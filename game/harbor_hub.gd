extends Control

signal destination(key:String)
const Profession=preload("res://game/party/profession_art.gd")
const World=preload("res://game/citadel/world.gd")
const Hud=preload("res://game/citadel/hud.gd")
var world:=World.new()
var hud:=Hud.new()
var handles:Dictionary={}
var crew:Array=[]
var profile
var leader_face:Texture2D

func setup(p) -> void:
	profile=p
	clip_contents=true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(world)
	world.setup(handles,activate)
	add_child(hud)
	hud.setup(p,handles,activate)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	resized.connect(layout_hud)
	refresh_party()
	layout_hud()

func activate(key:String) -> void:
	if key=="town":
		hud.transition.play("arrive")
		return
	destination.emit(key)

func refresh_party() -> void:
	world.party(profile.party())
	crew=world.crew
	leader_face=Profession.portrait(profile.data.hero)
	refresh_power()

func refresh_power() -> void:
	hud.refresh(leader_face,profile.formations.power(profile.formations.active()))
	world.guild_light.visible=profile.guild.balance("standard")>0

func layout_hud() -> void:
	var safe:=Rect2(Vector2.ZERO,size)
	if OS.get_name() in ["Android","iOS"]:
		var bounds:=DisplayServer.get_display_safe_area()
		var ratio:=size/Vector2(get_window().size)
		if bounds.has_area(): safe=safe.intersection(Rect2(Vector2(bounds.position)*ratio,Vector2(bounds.size)*ratio))
	world.layout(size)
	hud.layout(safe.grow(-4))

func _process(dt:float) -> void:
	world.animate(dt)

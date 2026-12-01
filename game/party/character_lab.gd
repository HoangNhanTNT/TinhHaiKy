extends Control

const C=preload("res://game/guild/catalog.gd")
const W=preload("res://game/guild/widgets.gd")
const Room=preload("res://game/party/skill_room.gd")
var filters:={}
var choice:OptionButton
var rows:Array=[]
var index:=0

func _ready() -> void:
	var inset:=MarginContainer.new()
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fit:=func():
		preload("res://game/mobile_frame.gd").fit(get_window())
		preload("res://game/mobile_frame.gd").pad(inset,12)
	get_window().size_changed.connect(fit)
	fit.call()
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(scroll)
	var layout:=W.column(scroll,10)
	if not OS.is_debug_build():
		W.label(layout,"Phòng thử dành cho bản phát triển.")
		return
	W.label(layout,"Phòng thử nhân vật",28,W.GOLD)
	var bar:=HFlowContainer.new()
	layout.add_child(bar)
	for key in ["class_id","job_id","rank"]:
		var menu:=OptionButton.new()
		menu.add_item({"class_id":"Mọi lớp","job_id":"Mọi nghề","rank":"Mọi phẩm chất"}[key])
		var choices:Array=[]
		for h in C.all().values():
			if h[key] in choices: continue
			choices.append(h[key])
			menu.add_item(C.rules.recruitment.jobs[h.job_id].name if key=="job_id" else str(h[key]))
		bar.add_child(menu)
		menu.item_selected.connect(func(i):
			filters[key]="" if i==0 else choices[i-1]
			populate())
	choice=OptionButton.new()
	layout.add_child(choice)
	choice.item_selected.connect(func(i): index=i)
	populate()
	W.action(layout,"Vào sân tập",launch)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero=") and arg.trim_prefix("--hero=") in rows:
			index=rows.find(arg.trim_prefix("--hero="))
			choice.select(index)
			launch.call_deferred()

func populate() -> void:
	rows.clear()
	choice.clear()
	for h in C.all().values():
		if filters.keys().any(func(k): return filters[k]!="" and h[k]!=filters[k]): continue
		rows.append(h.id)
		choice.add_item("%s · %s · %s" % [h.name,C.rules.recruitment.jobs[h.job_id].name,h.rank])
	index=0

func launch() -> void:
	if rows.is_empty(): return
	var h:Dictionary=C.all()[rows[index]]
	var room:=Room.new()
	add_child(room)
	room.open(h,h.skills[0],true)
	room.popup_centered_clamped(Vector2i(760,700))

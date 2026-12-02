extends PopupPanel

const Art=preload("res://game/citadel/art.gd")
const W=preload("res://game/guild/widgets.gd")
const Catalog=preload("res://game/guild/catalog.gd")
const Frame=preload("res://game/party/sanctum_art.gd")
var host
var profile
var kind:String
var content:=VBoxContainer.new()
var notice:=Label.new()
var scope:=ScrollContainer.new()

func open(game,key:String) -> void:
	host=game
	profile=host.profile
	kind=key
	add_theme_stylebox_override("panel",Frame.panel(Color.WHITE,12))
	var shell:=VBoxContainer.new()
	add_child(shell)
	var head:=HBoxContainer.new()
	shell.add_child(head)
	var heading:=W.label(head,{"shop":"Quầy đổi lệnh","bag":"Túi đồ","chest":"Rương AFK","settings":"Cài đặt chiến đấu"}[key],22,W.GOLD)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	W.action(head,"Đóng",hide)
	shell.add_child(scope)
	scope.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scope.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scope.add_child(content)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	shell.add_child(notice)
	notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_color_override("font_color",W.MINT)
	popup_hide.connect(queue_free,CONNECT_ONE_SHOT)
	rebuild()
	popup_centered_clamped(Vector2i(426,420),.9)

func rebuild() -> void:
	for node in content.get_children():
		content.remove_child(node)
		node.queue_free()
	var data:Dictionary=profile.data
	match kind:
		"chest":
			var chest:Dictionary=data.get("afk_chest",{})
			var seconds:=int(chest.get("seconds",0))
			var pic:=Art.picture(content,Art.image("buildings/chest"))
			pic.custom_minimum_size.y=74
			W.label(content,"%d giờ %02d phút / 8 giờ" % [seconds/3600,(seconds%3600)/60],18,W.GOLD,true)
			if chest.is_empty():
				W.label(content,"Rương tích lũy khi rời game từ một phút. Vượt ải cao hơn để tăng lượng chiến lợi phẩm.",15)
			else:
				W.label(content,"%d vàng · %d EXP · %d nguyên liệu" % [chest.gold,chest.xp,chest.materials],16,W.INK,true)
				if not chest.gear.is_empty(): W.label(content,"Trang bị · "+", ".join(chest.gear),15)
				W.action(content,"Nhận toàn bộ",claim,true)
		"shop":
			W.label(content,"Vàng đang có · %d" % data.gold,17,W.GOLD)
			for id in Catalog.rules.recruitment.items:
				var spec:Dictionary=Catalog.rules.recruitment.items[id]
				W.label(content,"%s · Đang có %d" % [spec.name,profile.guild.balance(id)],16)
				var btn:=W.action(content,"Đổi 1 lệnh · %d vàng" % spec.gold,exchange.bind(id))
				btn.disabled=data.gold<spec.gold or not profile.guild.state().pending.is_empty()
		"bag":
			W.label(content,"Tài nguyên",18,W.GOLD)
			for entry in [["Vàng","gold"],["Nguyên liệu","materials"],["Sách EXP","exp_books"],["Sách bậc","rank_books"],["Đá bậc","grade_stones"]]:
				W.label(content,"%s    ×%d" % [entry[0],data.get(entry[1],0)],15)
			for id in Catalog.rules.recruitment.items:
				W.label(content,"%s    ×%d" % [Catalog.rules.recruitment.items[id].name,profile.guild.balance(id)],15)
			W.label(content,"Nguyên liệu đột phá",18,W.GOLD)
			var visible_items:=0
			for item in data.grade_bag:
				if data.grade_bag[item]>0:
					W.label(content,"%s    ×%d" % [item,data.grade_bag[item]],15)
					visible_items+=1
			if visible_items==0: W.label(content,"Chưa có nguyên liệu đột phá.",15)
			W.label(content,"Trang bị · %d món" % data.gear.size(),18,W.GOLD)
			for item in data.gear: W.label(content,"%s +%d" % [item.name,item.get("temper",0)],15)
			W.action(content,"Quản lý trang bị",func(): hide(); host._open_guild("player","gear"))
		"settings":
			W.action(content,"Tốc độ chiến đấu · ×%d" % data.speed,func(): host._change_speed(); rebuild())
			W.action(content,"Tự dùng tuyệt kỹ · "+("Bật" if data.auto_skill else "Tắt"),func(): host._toggle_skill(); rebuild())

func claim() -> void:
	var result:Dictionary=profile.claim_offline()
	notice.text="Đã nhận %d vàng và %d EXP." % [result.gold,result.xp] if not result.is_empty() else "Chưa thể nhận thưởng."
	host.harbor.refresh_power()
	rebuild()

func exchange(id:String) -> void:
	var result:Dictionary=profile.guild.exchange(id)
	notice.text="Đã nhận "+str(Catalog.rules.recruitment.items[id].name) if result.ok else str(result.message)
	host.harbor.refresh_power()
	rebuild()

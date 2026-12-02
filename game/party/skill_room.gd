extends AcceptDialog

const Battle=preload("res://game/battle.gd")
const Tech=preload("res://game/party/skill_runtime.gd")
const W=preload("res://game/guild/widgets.gd")
var arena:Battle
var hero:Dictionary
var log_label:RichTextLabel
var options:Dictionary={}
var timers:Dictionary={}
var dev:=false
var level:=1
var evolution:=1
var hp_percent:=70
var attack:=0.0
var simulated:=0.0
var initial_skill:=""
var dummy_stage:=5

func open(definition:Dictionary,skill_id:String,developer:bool) -> void:
	hero=definition
	dev=developer
	initial_skill=skill_id
	title="Phòng thử · "+hero.name
	get_ok_button().text="Đóng"
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroller)
	var col:=W.column(scroller,5)
	if dev:
		var sliders:=HFlowContainer.new()
		col.add_child(sliders)
		number(sliders,"Cấp",1,200,level,func(v): level=int(v); reset())
		number(sliders,"Tiến hóa",1,15,evolution,func(v): evolution=int(v); reset())
		number(sliders,"HP %",1,100,hp_percent,func(v): hp_percent=int(v); reset())
		number(sliders,"ATK",1,2000,hero.base_stats.atk,func(v): attack=v; reset())
		number(sliders,"Ải bia",1,100,dummy_stage,func(v): dummy_stage=int(v); reset())
		var flags:=HFlowContainer.new()
		col.add_child(flags)
		for pair in [["cooldown","Hồi chiêu"],["mana","Năng lượng"],["ai","Tự đánh"],["crit","Chí mạng"],["limit","Giới hạn 75s"]]:
			var box:=CheckButton.new()
			box.text=pair[1]
			flags.add_child(box)
			options[pair[0]]=box
	arena=Battle.new()
	arena.custom_minimum_size.y=185
	col.add_child(arena)
	arena.set_process(false)
	var bar:=HFlowContainer.new()
	col.add_child(bar)
	for id in hero.skills:
		if dev or id==skill_id: W.action(bar,"Thi triển %d" % Tech.BOOK.data[id].skill_slot,cast.bind(id))
	W.action(bar,"Đặt lại",reset)
	log_label=RichTextLabel.new()
	log_label.custom_minimum_size.y=115
	log_label.scroll_following=true
	col.add_child(log_label)
	reset()
	cast(skill_id)

func number(parent:Control,label:String,lo:int,hi:int,value:float,apply:Callable) -> void:
	W.label(parent,label,14)
	var spin:=SpinBox.new()
	spin.min_value=lo
	spin.max_value=hi
	spin.value=value
	parent.add_child(spin)
	spin.value_changed.connect(apply)

func enabled(id:String) -> bool:
	return dev and options.has(id) and options[id].button_pressed

func reset() -> void:
	if not arena: return
	simulated=0
	timers.clear()
	var unit:={"guild_id":hero.id,"character_id":hero.id,"name":hero.name,"job":hero.job,"gender":hero.gender,"tier":hero.job_tier,"branch":hero.job_branch,"quality":hero.rank,"evolution":evolution,"level":level}
	var front:={"character_id":"dummy-front","name":"Bia hộ vệ","job":"Swordsman","gender":"Nam","tier":1,"branch":-1,"level":level}
	var rear:={"character_id":"dummy-rear","name":"Bia hậu tuyến","job":"Archer","gender":"Nữ","tier":1,"branch":-1,"level":level}
	arena.begin([unit,front,rear],dummy_stage,false)
	for companion in arena.allies:
		companion.hp*=.65
	var actor:Dictionary=arena.allies[0]
	if attack>0: actor.atk=attack
	actor.hp=actor.max_hp*hp_percent/100.0
	actor.energy=100
	for enemy in arena.enemies:
		enemy.max_hp*=8
		enemy.hp=enemy.max_hp*.8
		enemy.energy=50
		enemy.shield=15
	log_label.text="Bia tập đã sẵn sàng."

func cast(id:String) -> void:
	var skill:Dictionary=Tech.BOOK.data[id]
	var actor:Dictionary=arena.allies[0]
	if enabled("limit") and simulated>=75: return
	if enabled("cooldown") and timers.get(id,0.0)>simulated: return
	if enabled("mana") and actor.energy<skill.mana_cost: return
	if enabled("mana"): actor.energy-=skill.mana_cost
	timers[id]=simulated+skill.cooldown
	if skill.trigger_event=="low_hp": actor.hp=minf(actor.hp,actor.max_hp*.45)
	var before:=0.0
	for enemy in arena.enemies: before+=enemy.hp
	var hp:=0.0
	for ally in arena.allies: hp+=ally.hp
	arena._perform(actor,skill,arena.allies,arena.enemies)
	var tags:Array=[]
	for unit in arena.allies+arena.enemies:
		for tag in unit.states: if tag not in tags: tags.append(tag)
	for enemy in arena.enemies: before-=enemy.hp
	for ally in arena.allies: hp-=ally.hp
	if log_label.get_line_count()>22: log_label.clear()
	log_label.add_text("\n%s · sát thương %.1f · hồi %.1f · khiên %.1f · %s" % [skill.name,before,-hp,actor.shield,", ".join(tags)])
	arena.queue_redraw()

func _process(dt:float) -> void:
	if not visible or not arena: return
	simulated+=dt
	if enabled("limit") and simulated>=75: return
	arena.preview_crit=enabled("crit")
	arena.active=enabled("ai") and (not enabled("limit") or simulated < 75)
	if not arena.active:
		arena.clock+=dt
		arena.pacing.elapsed=arena.clock
		arena.played_seconds+=dt
		for unit in arena.allies+arena.enemies: Tech.tick(arena,unit,dt)
	elif not enabled("limit") and arena.clock>=74.9: arena.clock=0
	arena._process(dt)

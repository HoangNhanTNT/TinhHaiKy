extends Node

signal combat_event(e: Dictionary)
signal lineup_changed
signal connection_note(message: String)

const Authority = preload("res://scripts/combat/authority.gd")
const PORT := 24726
var sim
var book
var role := "local"
var controller := 0
var speed := 1.0
var duration := 1.0
var accumulator := 0.0
var epoch := 0
var accepted := false

func setup(catalog, preview: bool, hero: String) -> void:
	book = catalog
	sim = Authority.new(book)
	sim.event_received.connect(_relay)
	var args := OS.get_cmdline_user_args()
	if not preview and "--arena-server" in args: role = "server"
	elif not preview:
		for arg in args:
			if arg.begins_with("--arena-connect="): role = "client"
	if role=="server":
		var peer := ENetMultiplayerPeer.new()
		var err := peer.create_server(PORT,8)
		if err != OK:
			set_process(false)
			push_error("Arena ENet listen failed: "+str(err))
			get_tree().quit(1)
			return
		multiplayer.multiplayer_peer = peer
		multiplayer.peer_connected.connect(_joined)
		multiplayer.peer_disconnected.connect(_left)
		print("ARENA_LISTEN ",PORT)
	elif role=="client":
		var address := ""
		for arg in args:
			if arg.begins_with("--arena-connect="): address = arg.trim_prefix("--arena-connect=")
		var peer := ENetMultiplayerPeer.new()
		var err := peer.create_client(address,PORT)
		if err != OK:
			connection_note.emit("Kết nối thất bại")
			return
		multiplayer.multiplayer_peer = peer
		multiplayer.connection_failed.connect(func(): connection_note.emit("Không kết nối được đấu trường"))
		multiplayer.server_disconnected.connect(func(): accepted=false; connection_note.emit("Đã mất kết nối đấu trường"))
		return
	reset(preview,hero)

func reset(preview := false, hero := "") -> void:
	epoch += 1
	accumulator = 0.0
	sim.start(preview,hero)
	lineup_changed.emit()
	if role=="server" and multiplayer.get_peers().size()>0:
		for peer in multiplayer.get_peers(): send_lineup(peer)

func _joined(id: int) -> void:
	if controller==0:
		controller=id
		reset()
	else: send_lineup(id)

func _left(id: int) -> void:
	if controller==id:
		controller=0
		for peer in multiplayer.get_peers():
			if peer!=id:
				controller=peer
				send_lineup(peer)
				break

func send_lineup(id: int) -> void:
	receive_lineup.rpc_id(id,epoch,sim.units,sim.clock,speed,sim.auto,sim.ended,id==controller)

@rpc("authority","call_remote","reliable")
func receive_lineup(revision: int, units: Array, at: float, rate: float, auto_ult: bool, finished: bool, owner: bool) -> void:
	if role!="client": return
	epoch=revision
	sim.units=units
	sim.clock=at
	speed=rate
	sim.auto=auto_ult
	sim.ended=finished
	accepted=owner
	lineup_changed.emit()
	connection_note.emit("Điều khiển đội Hải Lam" if owner else "Đang xem trận")
	print("ARENA_CONNECTED units=",units.size()," controller=",owner)

@rpc("authority","call_remote","unreliable_ordered",1)
func receive_snapshot(revision: int, units: Array, at: float, rate: float, auto_ult: bool, finished: bool) -> void:
	if role!="client" or revision!=epoch or at<sim.clock: return
	sim.units=units
	sim.clock=at
	speed=rate
	sim.auto=auto_ult
	sim.ended=finished

func _relay(e: Dictionary) -> void:
	combat_event.emit(e)
	if role=="server" and multiplayer.get_peers().size()>0:
		receive_event.rpc(epoch,e)

@rpc("authority","call_remote","reliable")
func receive_event(revision: int, e: Dictionary) -> void:
	if role=="client" and revision==epoch: combat_event.emit(e)

func command(kind: String, value: int) -> void:
	if role=="client":
		if accepted: request.rpc_id(1,kind,value)
	else: apply_command(kind,value)

@rpc("any_peer","call_remote","reliable")
func request(kind: String, value: int) -> void:
	if role=="server" and multiplayer.get_remote_sender_id()==controller: apply_command(kind,value)

func apply_command(kind: String, value: int) -> void:
	match kind:
		"ult":
			if sim.living(value) and sim.units[value].side==0: sim.cast(value,5)
		"focus":
			if sim.living(value) and sim.units[value].side==1: sim.focus=value
		"auto": sim.auto=value==1
		"speed":
			if value in [1,2,3]: speed=value
		"restart": reset()

func _physics_process(delta: float) -> void:
	if sim==null or role=="client" or sim.ended or (role=="server" and controller==0): return
	var rate: float = speed/duration if sim.sandbox else sim.pacing.step_speed(speed/duration)
	accumulator += delta*rate
	while accumulator >= Authority.STEP and not sim.ended:
		accumulator -= Authority.STEP
		sim.advance()
		if role=="server" and (sim.tick%3==0 or sim.ended) and multiplayer.get_peers().size()>0:
			receive_snapshot.rpc(epoch,sim.units,sim.clock,speed,sim.auto,sim.ended)

func _exit_tree() -> void:
	if role!="local" and multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()

extends SceneTree

const Race := preload("res://scripts/race.gd")
const Protocol := preload("res://scripts/protocol.gd")

class Client:
	var peer := WebSocketPeer.new()
	var race := Race.new()
	var code := ""
	var slot := -1
	var waiting := false


var url := "ws://127.0.0.1:9080/race"
var clients: Array[Client] = []
var next_send := 0
var deadline := 0
var step := "connecting"


func _initialize() -> void:
	deadline = Time.get_ticks_msec() + 65000
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		url = args[0]
	var host := await _connect("create", 0)
	step = "waiting for host code"
	while not host.waiting:
		await process_frame
	if not Protocol.valid_code(host.code):
		return _fail("Server did not issue a six-digit code")

	var other: Client
	var quick: Client
	if args.is_empty():
		other = await _connect("create", 1)
		quick = await _connect("quick", 1)
		step = "checking separate queues"
		while not (other.waiting and quick.waiting):
			await process_frame
		if not Protocol.valid_code(other.code) or other.code == host.code or not quick.code.is_empty():
			return _fail("Quick and private lobbies were not isolated")
		var abandoned := await _connect("create", 0)
		while not abandoned.waiting:
			await process_frame
		abandoned.peer.close()
		await _expect_close(abandoned, "")
		var stale := await _connect("join", 1, abandoned.code)
		await _expect_close(stale, "missing")

	var guest := await _connect("join", 1, host.code)
	if args.is_empty():
		step = "checking a full invite"
		while guest.slot == -1:
			await process_frame
		var third := await _connect("join", 0, host.code)
		await _expect_close(third, "full")
		var quick_guest := await _connect("quick", 0)
		await _expect_race(quick, quick_guest, 1)
		quick.peer.close()
		await _expect_close(quick_guest, "left")
		if other.slot != -1 or other.peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return _fail("An unrelated room was started or dropped")
	await _expect_race(host, guest, 0)
	for client in clients:
		client.peer.close()
	print("Verified invite, slots and moving pilots at ", url)
	quit()


func _connect(action: String, pilot: int, code := "") -> Client:
	var client := Client.new()
	step = "connecting: " + action
	if client.peer.connect_to_url(url) != OK:
		_fail("Cannot connect")
		return client
	while client.peer.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		client.peer.poll()
		await process_frame
	if client.peer.send_text(JSON.stringify([action, pilot, code])) != OK:
		_fail("Cannot send lobby request")
	clients.append(client)
	return client


func _expect_close(client: Client, reason: String) -> void:
	step = "waiting for close: " + reason
	while client.peer.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		await process_frame
	if not reason.is_empty() and client.peer.get_close_reason() != reason:
		_fail("Unexpected close reason: " + client.peer.get_close_reason())


func _expect_race(first: Client, second: Client, first_pilot: int) -> void:
	step = "waiting for two moving pilots"
	for client in [first, second]:
		while client.slot == -1 or client.race.cars[0].distance <= 0 or client.race.cars[1].distance <= 0:
			await process_frame
		if client.race.cars[0].pilot != first_pilot or client.race.cars[1].pilot == first_pilot:
			return _fail("Cross-room or wrong pilots")
	if first.slot != 0 or second.slot != 1:
		_fail("Wrong slot assignment")


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if now >= deadline:
		_fail("Timeout: " + step)
		return false
	for client in clients:
		var peer := client.peer
		peer.poll()
		if peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		while peer.get_available_packet_count() > 0:
			var packet := peer.get_packet()
			if peer.was_string_packet():
				var message: Array = JSON.parse_string(packet.get_string_from_utf8())
				client.waiting = message[0] == "waiting"
				client.code = message[1]
			else:
				client.slot = Protocol.read_snapshot(packet, client.race)
				if client.slot < 0:
					_fail("Invalid race snapshot")
		if now >= next_send and (client.waiting or client.slot != -1):
			if peer.send(Protocol.controls([0, 1, false])) != OK:
				_fail("Cannot send input")
	if now >= next_send:
		next_send = now + 250
	return false


func _fail(message: String) -> void:
	printerr(message)
	quit(1)

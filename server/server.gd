extends SceneTree

const Race := preload("res://scripts/race.gd")
const Protocol := preload("res://scripts/protocol.gd")
const PORT := 9080
const MAX_ROOMS := 32
const LOBBY_MS := 300000
const IDLE_MS := 12000

class Player:
	var socket := WebSocketPeer.new()
	var last_seen := Time.get_ticks_msec()
	var room_id := ""
	var axes := Race.NEUTRAL.duplicate()


class Room:
	var players: Array[Player] = []
	var race := Race.new()
	var inputs := []
	var created_at := Time.get_ticks_msec()
	var finished_at := 0
	var frames := 0


var listener := TCPServer.new()
var health := TCPServer.new()
var clients: Array[Player] = []
var rooms: Dictionary[String, Room] = {}
var quick_queue := ""
var random := Crypto.new()


func _initialize() -> void:
	if not Race.valid_course(Race.COURSE):
		printerr("Cannot start the room: check the closed course in sunset_quay.tres.")
		quit(1)
		return
	var address := "0.0.0.0" if "--lan" in OS.get_cmdline_user_args() else "127.0.0.1"
	var error := listener.listen(PORT, address)
	if error != OK:
		printerr(error_string(error))
		quit(1)
		return
	if "--health" in OS.get_cmdline_user_args():
		error = health.listen(9081, address)
		if error != OK:
			printerr("Health listener: ", error_string(error))
			quit(1)
			return
	print("Overflux listening on %s:%d" % [address, PORT])


func _physics_process(dt: float) -> bool:
	if health.is_listening() and health.is_connection_available():
		health.take_connection().disconnect_from_host()
	# Drain a burst of pending handshakes without starving the physics tick.
	for i in 8:
		if not listener.is_connection_available():
			break
		_accept(listener.take_connection())
	var now := Time.get_ticks_msec()
	for i in range(clients.size() - 1, -1, -1):
		var player := clients[i]
		_poll(player, now)
		if player.socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or (player.room_id.is_empty() and now - player.last_seen > IDLE_MS):
			clients.remove_at(i)
	for key in rooms.keys():
		var room := rooms[key]
		if room.players.size() == 1:
			if now - room.created_at >= LOBBY_MS:
				_close(room.players[0], "expired")
		elif room.finished_at > 0:
			if now - room.finished_at >= 5000:
				_close(room.players[0], "complete")
		else:
			_step(room, dt, now)
	return false


func _accept(stream: StreamPeerTCP) -> void:
	if clients.size() >= MAX_ROOMS * 2 + 8:
		stream.disconnect_from_host()
		return
	stream.set_no_delay(true)
	var player := Player.new()
	player.socket.inbound_buffer_size = 8192
	player.socket.outbound_buffer_size = 16384
	player.socket.max_queued_packets = 64
	var error := player.socket.accept_stream(stream)
	if error == OK:
		clients.append(player)
	else:
		push_warning(error_string(error))


func _poll(player: Player, now: int) -> void:
	var peer := player.socket
	peer.poll()
	# A phone may suspend the browser while the host shares the invitation.
	var sharing := not player.room_id.is_empty() and player.room_id != quick_queue and rooms[player.room_id].players.size() == 1
	if peer.get_ready_state() >= WebSocketPeer.STATE_CLOSING or (not sharing and now - player.last_seen > IDLE_MS):
		_close(player, "left")
		return
	while peer.get_available_packet_count() > 0:
		var data := peer.get_packet()
		if player.room_id.is_empty():
			var reason := "protocol"
			if peer.was_string_packet() and data.size() <= 64:
				reason = _join(player, JSON.parse_string(data.get_string_from_utf8()))
			if not reason.is_empty():
				_close(player, reason)
				return
		elif peer.was_string_packet() or not Protocol.apply_controls(data, player.axes):
			_close(player, "protocol")
			return
		player.last_seen = now


func _new_code() -> String:
	var code := ""
	while code.is_empty() or rooms.has(code):
		code = str(100000 + random.generate_random_bytes(4).decode_u32(0) % 900000)
	return code


func _join(player: Player, request: Variant) -> String:
	if not request is Array or request.size() != 3 or not request[0] is String:
		return "protocol"
	if not request[1] is float or request[1] not in [0.0, 1.0] or not request[2] is String:
		return "protocol"
	var key := ""
	match request[0]:
		"join":
			key = request[2]
			if not Protocol.valid_code(key) or not rooms.has(key):
				return "missing"
			if rooms[key].players.size() == 2:
				return "full"
		"create":
			key = _new_code()
		"quick":
			key = quick_queue if not quick_queue.is_empty() else "quick-%d" % player.get_instance_id()
		_:
			return "protocol"
	if not rooms.has(key):
		if rooms.size() >= MAX_ROOMS:
			return "busy"
		rooms[key] = Room.new()
		if request[0] == "quick":
			quick_queue = key
	var room := rooms[key]
	player.room_id = key
	room.players.append(player)
	room.inputs.append(player.axes)
	room.race.add_car(int(request[1]))
	if room.players.size() == 1:
		var code := "" if key == quick_queue else key
		if player.socket.send_text(JSON.stringify(["waiting", code])) != OK:
			return "network"
	else:
		room.players[0].last_seen = Time.get_ticks_msec()
		if key == quick_queue:
			quick_queue = ""
	return ""


func _step(room: Room, dt: float, now: int) -> void:
	room.race.tick(dt, room.inputs)
	for axes in room.inputs:
		axes[2] = false
	room.frames += 1
	if room.race.winner >= 0:
		room.finished_at = now
	elif room.frames % 3 != 1:
		return
	var data := Protocol.snapshot(room.race)
	for i in 2:
		data[0] = i
		if room.players[i].socket.send(data) != OK:
			_close(room.players[i], "network")
			return


func _close(player: Player, reason: String) -> void:
	var key := player.room_id
	if key.is_empty():
		if player.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			player.socket.close(4000, reason)
		return
	var room := rooms[key]
	rooms.erase(key)
	if key == quick_queue:
		quick_queue = ""
	for member in room.players:
		member.room_id = ""
		if member.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			member.socket.close(1000 if reason == "complete" else 4000, reason)

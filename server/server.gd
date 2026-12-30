extends SceneTree

const Race := preload("res://scripts/race.gd")
const PORT := 9080
var listener := TCPServer.new()
var health := TCPServer.new()
var peers: Array[WebSocketPeer] = []
var race := Race.new()
var inputs := [Race.NEUTRAL, Race.NEUTRAL]
var pilots := [-1, -1]
var last_seen := [0, 0]
var frames := 0
var finished_at := 0


func _initialize() -> void:
	if not Race.valid_course(race.track):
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
	var now := Time.get_ticks_msec()
	if listener.is_connection_available():
		var stream := listener.take_connection()
		if peers.size() == 2:
			stream.disconnect_from_host()
		else:
			var peer := WebSocketPeer.new()
			var error := peer.accept_stream(stream)
			if error == OK:
				last_seen[peers.size()] = now
				peers.append(peer)
			else:
				push_warning(error_string(error))
	for i in peers.size():
		var peer := peers[i]
		peer.poll()
		if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or now - last_seen[i] > 10000:
			_reset("Player disconnected")
			return false
		while peer.get_available_packet_count() > 0:
			var packet := peer.get_packet()
			if packet.size() > 128 or not _receive(i, JSON.parse_string(packet.get_string_from_utf8())):
				_reset("Invalid input")
				return false
			last_seen[i] = now
	if pilots.has(-1):
		return false
	if race.cars.is_empty():
		for pilot in pilots:
			race.add_car(pilot)
	race.tick(dt, inputs)
	frames += 1
	if frames % 3 == 0:
		for i in peers.size():
			var state := [i, race.countdown, race.winner, race.cars]
			if peers[i].send_text(JSON.stringify(state)) != OK:
				_reset("Connection interrupted")
				return false
	if race.winner >= 0:
		if finished_at == 0:
			finished_at = now
		elif now - finished_at > 5000:
			_reset("Race complete")
	return false


func _receive(i: int, message: Variant) -> bool:
	if not message is Array or message.size() != 4 or not message[3] is bool:
		return false
	for j in 3:
		if not message[j] is float or not is_finite(message[j]) or absf(message[j]) > 1:
			return false
	if message[0] not in [0.0, 1.0]:
		return false
	if pilots[i] == -1:
		pilots[i] = int(message[0])
	inputs[i] = message.slice(1)
	return true


func _reset(reason: String) -> void:
	for peer in peers:
		peer.close(1000, reason)
		peer.poll()
	peers.clear()
	pilots = [-1, -1]
	inputs = [Race.NEUTRAL, Race.NEUTRAL]
	race = Race.new()
	finished_at = 0
	print(reason)

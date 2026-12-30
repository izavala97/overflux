extends SceneTree

var clients: Array[WebSocketPeer] = []
var received := [false, false]
var deadline := 0
var next_send := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var url := args[0] if args.size() else "ws://127.0.0.1:9080/race"
	deadline = Time.get_ticks_msec() + 60000
	for i in 2:
		var peer := WebSocketPeer.new()
		var error := peer.connect_to_url(url)
		if error != OK:
			printerr(error_string(error))
			quit(1)
			return
		clients.append(peer)


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if now > deadline:
		printerr("Timed out waiting for two moving pilots")
		quit(1)
		return false
	for i in clients.size():
		var peer := clients[i]
		peer.poll()
		if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			printerr("Room closed before both pilots moved")
			quit(1)
			return false
		if peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		if now >= next_send:
			if peer.send_text(JSON.stringify([i, 0, 1, false])) != OK:
				quit(1)
				return false
		while peer.get_available_packet_count():
			var state: Array = JSON.parse_string(peer.get_packet().get_string_from_utf8())
			var cars: Array = state[3]
			if cars.size() == 2 and cars[int(state[0])].pilot == i and cars[0].distance > 0 and cars[1].distance > 0:
				received[i] = true
	if now >= next_send:
		next_send = now + 33
	if not received.has(false):
		print("Both clients received the moving race state.")
		for peer in clients:
			peer.close()
		quit()
	return false

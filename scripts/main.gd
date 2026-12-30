extends Node3D

const Race := preload("res://scripts/race.gd")
const Circuit := preload("res://scripts/circuit.gd")
const Protocol := preload("res://scripts/protocol.gd")
const Hud := preload("res://scripts/hud.gd")
const Screen := Hud.Screen
const BUTTONS := Hud.BUTTONS

@onready var circuit: Circuit = $SunsetQuay
var hud := Hud.new()
var race := Race.new()
var socket: WebSocketPeer
var request := ""
var hello_sent := false
var retries := 0
var retry_at := 0
var previous_input := PackedByteArray()
var send_timer := 0.0
var heartbeat := 0.0
var last_packet := 0
var touches := {}
var boost_pressed := false
var redraw_timer := 0.0
var normal_fps := Engine.max_fps


func _ready() -> void:
	add_child(hud)
	hud.pilot_changed.connect(circuit.preview)
	hud.requested.connect(_start)
	hud.leave.connect(_menu)
	get_window().focus_exited.connect(_release)
	Engine.max_fps = 30
	circuit.preview(hud.pilot)
	hud.setup_map(race)
	if OS.has_feature("web"):
		get_viewport().size_changed.connect(_limit_resolution)
		_limit_resolution()


func _exit_tree() -> void:
	Engine.max_fps = normal_fps


func _limit_resolution() -> void:
	# Bound 3D fill cost on high-DPI displays without downsampling the HUD.
	var viewport := get_viewport()
	var pixels := viewport.get_visible_rect().size * viewport.get_screen_transform().get_scale()
	viewport.scaling_3d_scale = clampf(900.0 / maxf(pixels.y, 1), 0.5, 1.0)


func _release() -> void:
	touches.clear()
	hud.pressed.clear()
	boost_pressed = false
	hud.queue_redraw()


func _menu(message := "") -> void:
	if socket:
		socket.close()
		socket = null
	var retry := request == "join" and hud.screen == Screen.WAITING and not message.is_empty()
	_release()
	hud.reset(message, retry)
	Engine.max_fps = 30
	circuit.preview(hud.pilot)


func _drive() -> void:
	circuit.clear_karts()
	Engine.max_fps = normal_fps
	hud.screen = Screen.RACING
	hud.queue_redraw()


func _start(action: String, code := "") -> void:
	if not Race.valid_course(circuit.curve) or circuit.curve != Race.COURSE:
		_menu(hud.text("Check the course in the editor.", "Revisa la pista en el editor."))
		return
	_release()
	request = action
	race = Race.new()
	hud.race = race
	hud.local = 0
	hud.notice = ""
	if action == "practice":
		race.add_car(hud.pilot)
		_drive()
		return
	hud.screen = Screen.WAITING
	hud.code = code
	hud.waiting = false
	last_packet = Time.get_ticks_msec()
	hello_sent = false
	previous_input.clear()
	send_timer = 0
	heartbeat = 0
	retries = 0
	retry_at = 0
	_connect_room()


func _connect_room() -> void:
	var url := "ws://127.0.0.1:9080"
	if OS.has_feature("web"):
		url = JavaScriptBridge.eval("location.protocol === 'https:' ? (globalThis.OVERFLUX_ROOM || 'wss://' + location.host + '/race') : 'ws://' + location.hostname + ':9080'")
	socket = WebSocketPeer.new()
	var error := socket.connect_to_url(url)
	if error != OK:
		_menu(error_string(error))


func _network(dt: float) -> void:
	var now := Time.get_ticks_msec()
	if retry_at > 0:
		if now >= retry_at:
			retry_at = 0
			_connect_room()
		return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		# Spread out simultaneous connection attempts, but never replay a lobby request.
		if not hello_sent and retries < 3 and now - last_packet < 55000 and socket.get_close_reason().is_empty():
			retries += 1
			retry_at = now + retries * randi_range(110, 460)
			return
		_menu(hud.connection_error(socket.get_close_reason()))
		return
	if state != WebSocketPeer.STATE_OPEN:
		if now - last_packet > 60000:
			_menu(hud.text("Connection timed out", "Tiempo de espera agotado"))
		return
	if not hello_sent:
		var hello := JSON.stringify([request, hud.pilot, hud.code])
		if socket.send_text(hello) != OK:
			_menu(hud.connection_error("network"))
			return
		hello_sent = true
		last_packet = now
	while socket.get_available_packet_count() > 0:
		var packet := socket.get_packet()
		if socket.was_string_packet():
			var ack: Variant = JSON.parse_string(packet.get_string_from_utf8())
			if (not ack is Array or ack.size() != 2 or ack[0] != "waiting" or not ack[1] is String
					or hud.screen != Screen.WAITING or request == "join"
					or (request == "create" and not Protocol.valid_code(ack[1]))
					or (request == "quick" and not ack[1].is_empty())):
				_menu(hud.connection_error("protocol"))
				return
			hud.code = ack[1]
			hud.waiting = true
			hud.queue_redraw()
		else:
			var slot := Protocol.read_snapshot(packet, race)
			if slot == -1:
				_menu(hud.connection_error("protocol"))
				return
			if hud.screen == Screen.WAITING:
				hud.local = slot
				_drive()
		last_packet = now
	var in_lobby := hud.screen == Screen.WAITING and hud.waiting
	if not in_lobby and now - last_packet > 5000:
		_menu(hud.text("Server stopped responding", "Servidor sin respuesta"))
		return

	heartbeat -= dt
	send_timer -= dt
	if send_timer > 0 or (hud.screen == Screen.WAITING and heartbeat > 0):
		return
	send_timer = 1.0 / 30
	var data := Protocol.controls(_controls() if hud.screen == Screen.RACING else Race.NEUTRAL)
	if data != previous_input or heartbeat <= 0 or boost_pressed:
		if socket.send(data) != OK:
			_menu(hud.connection_error("network"))
			return
		previous_input = data
		heartbeat = 2.0
		boost_pressed = false


func _physics_process(dt: float) -> void:
	if hud.screen == Screen.RESULT:
		if socket:
			socket.poll()
			if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				socket = null
		return
	if socket:
		_network(dt)
	elif hud.screen == Screen.RACING:
		race.tick(dt, [_controls()])
		boost_pressed = false
	if hud.screen == Screen.RACING and race.winner >= 0:
		hud.screen = Screen.RESULT
		hud.queue_redraw()
		Engine.max_fps = 30


func _process(dt: float) -> void:
	if hud.screen == Screen.RACING or hud.screen == Screen.RESULT:
		var age := clampf((Time.get_ticks_msec() - last_packet) * 0.001, 0, 0.075) if socket and race.winner == -1 else 0.0
		circuit.follow(race, hud.local, dt, age)
		redraw_timer -= dt
		if hud.screen == Screen.RACING and redraw_timer <= 0:
			hud.queue_redraw()
			redraw_timer = 0.05


func _controls() -> Array:
	var pads := Input.get_connected_joypads()
	var steer := 0.0
	var gas := 0.0
	var brake := 0.0
	if not pads.is_empty():
		var pad := pads[0]
		steer = Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		if absf(steer) < 0.15:
			steer = 0
		gas = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT)
		brake = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A):
			gas = 1
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_B):
			brake = 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or 0 in hud.pressed:
		steer = -1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or 1 in hud.pressed:
		steer = 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or 3 in hud.pressed:
		gas = 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or 2 in hud.pressed:
		brake = 1
	return [steer, -brake if brake > 0.1 else gas, boost_pressed]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		hud.touch_ui = true
		touches.erase(event.index)
		var down: bool = event is InputEventScreenTouch and event.pressed
		var driving := hud.screen == Screen.RACING
		if down:
			hud.click(event.position)
		if driving and hud.screen == Screen.RACING and (down or event is InputEventScreenDrag):
			for i in BUTTONS.size():
				if BUTTONS[i].has_point(event.position):
					touches[event.index] = i
					if i == 4 and down:
						boost_pressed = true
		hud.pressed = touches.values()
		hud.queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			hud.click(event.position)
		return
	if event is InputEventMouseMotion and not hud.touch_ui:
		hud.hover(event.position)
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if hud.screen == Screen.CODE and event is InputEventKey and event.is_command_or_control_pressed() and key == KEY_V:
		hud.paste_code()
	elif hud.screen == Screen.RACING and (key == KEY_SPACE or button == JOY_BUTTON_X):
		boost_pressed = true
	else:
		hud.navigate(key, button)

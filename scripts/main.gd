extends Node3D

const Race := preload("res://scripts/race.gd")
const Circuit := preload("res://scripts/circuit.gd")
const PILOTS := ["Kiro", "Luma"]
const CHOICES := [Rect2(60, 278, 215, 76), Rect2(290, 278, 215, 76)]
const ONLINE := Rect2(60, 380, 445, 80)
const PRACTICE := Rect2(60, 475, 445, 76)
const BACK := Rect2(1060, 22, 190, 62)
const BUTTONS := [
	Rect2(24, 550, 140, 140), Rect2(178, 550, 140, 140),
	Rect2(944, 550, 140, 140), Rect2(1098, 550, 158, 140), Rect2(1098, 404, 158, 132)
]
enum Mode { MENU, WAITING, RACING, RESULT }

@onready var circuit: Circuit = $SunsetQuay
var race := Race.new()
var hud := Control.new()
var mode := Mode.MENU
var pilot := 0
var local := 0
var socket: WebSocketPeer
var notice := ""
var touches := {}
var touch_ui := false
var send_timer := 0.0
var last_packet := 0
var boost_pressed := false
var spanish := TranslationServer.get_locale().begins_with("es")


func _ready() -> void:
	circuit.preview(pilot)
	touch_ui = DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	get_window().focus_exited.connect(_release)


func _release() -> void:
	touches.clear()
	boost_pressed = false


func _text(en: String, es: String) -> String:
	return es if spanish else en


func _menu(message := "") -> void:
	if socket:
		socket.close()
		socket = null
	mode = Mode.MENU
	notice = message
	_release()
	circuit.preview(pilot)


func _start(online: bool) -> void:
	if not Race.valid_course(circuit.curve) or circuit.curve != Race.COURSE:
		notice = _text("Check the course in the editor.", "Revisa la pista en el editor.")
		return
	_release()
	race = Race.new()
	local = 0
	circuit.clear_karts()
	if not online:
		race.add_car(pilot)
		mode = Mode.RACING
		return
	mode = Mode.WAITING
	var url := "ws://127.0.0.1:9080"
	if OS.has_feature("web"):
		url = JavaScriptBridge.eval("location.protocol === 'https:' ? (globalThis.OVERFLUX_ROOM || 'wss://' + location.host + '/race') : 'ws://' + location.hostname + ':9080'")
	socket = WebSocketPeer.new()
	var error := socket.connect_to_url(url)
	if error != OK:
		_menu(error_string(error))
		return
	last_packet = Time.get_ticks_msec()
	send_timer = 0


func _network(dt: float, controls: Array) -> void:
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED or state == WebSocketPeer.STATE_CLOSING:
		_menu(_text("Disconnected. Check server or room.", "Sin conexión. Revisa el servidor o la sala."))
		return
	if state == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() - last_packet > 60000:
			_menu(_text("Connection timed out", "Tiempo de espera agotado"))
		return
	send_timer -= dt
	if send_timer <= 0:
		send_timer = 1.0 / 30
		if socket.send_text(JSON.stringify([pilot] + controls)) != OK:
			_menu(_text("Cannot send controls", "Error al enviar controles"))
			return
		boost_pressed = false
	while socket.get_available_packet_count() > 0:
		var packet: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if not packet is Array or packet.size() != 4:
			_menu(_text("Invalid server response", "Respuesta no válida"))
			return
		local = int(packet[0])
		race.countdown = packet[1]
		race.winner = int(packet[2])
		race.cars = packet[3]
		mode = Mode.RACING
		last_packet = Time.get_ticks_msec()
	if mode == Mode.RACING and Time.get_ticks_msec() - last_packet > 5000:
		_menu(_text("Server stopped responding", "Servidor sin respuesta"))


func _physics_process(dt: float) -> void:
	if mode == Mode.MENU or mode == Mode.RESULT:
		return
	var controls := _controls()
	if socket:
		_network(dt, controls)
	else:
		race.tick(dt, [controls])
		boost_pressed = false
	if race.winner >= 0:
		mode = Mode.RESULT


func _process(dt: float) -> void:
	if mode == Mode.RACING or mode == Mode.RESULT:
		circuit.follow(race, local, dt)
	if mode == Mode.RESULT and socket:
		socket.poll()
	hud.queue_redraw()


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
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or touches.values().has(0):
		steer = -1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or touches.values().has(1):
		steer = 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or touches.values().has(3):
		gas = 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or touches.values().has(2):
		brake = 1
	return [steer, -brake if brake > 0.1 else gas, boost_pressed]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_ui = true
		touches.erase(event.index)
		if event is InputEventScreenTouch:
			if not event.pressed:
				return
			_click(event.position)
		if mode == Mode.RACING:
			for i in BUTTONS.size():
				if BUTTONS[i].has_point(event.position):
					touches[event.index] = i
					if i == 4 and event is InputEventScreenTouch:
						boost_pressed = true
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_click(event.position)
		return
	if not event.is_pressed() or event.is_echo():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if mode == Mode.MENU:
		if key in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D] or button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			pilot = 1 - pilot
			circuit.preview(pilot)
		elif key == KEY_ENTER or button == JOY_BUTTON_A:
			_start(true)
		elif key == KEY_P or button == JOY_BUTTON_X:
			_start(false)
	elif key == KEY_ESCAPE or button == JOY_BUTTON_BACK or (mode != Mode.RACING and button == JOY_BUTTON_B):
		_menu()
	elif key == KEY_SPACE or button == JOY_BUTTON_X:
		boost_pressed = true


func _click(pos: Vector2) -> void:
	if mode == Mode.MENU:
		for i in CHOICES.size():
			if CHOICES[i].has_point(pos):
				pilot = i
				circuit.preview(pilot)
		if ONLINE.has_point(pos) or PRACTICE.has_point(pos):
			_start(ONLINE.has_point(pos))
	elif BACK.has_point(pos):
		_menu()


func _label(text: String, rect: Rect2, size := 26, color := Circuit.WHITE) -> void:
	var base := rect.position + Vector2(0, rect.size.y / 2 + size * 0.34)
	hud.draw_string(ThemeDB.fallback_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)


func _panel(rect: Rect2, text: String, highlight := false, size := 26) -> void:
	hud.draw_rect(rect, Circuit.PAINT[pilot] if highlight else Color("182039ef"))
	_label(text, rect, size, Circuit.INK if highlight else Circuit.WHITE)


func _draw_hud() -> void:
	if mode == Mode.MENU:
		hud.draw_rect(Rect2(32, 48, 502, 624), Color("11172de8"))
		_label("O V E R F L U X", Rect2(60, 72, 445, 96), 52, Circuit.PAINT[pilot])
		_label("01    /    SUNSET QUAY", Rect2(60, 155, 445, 50), 22)
		_label(_text("SELECT PILOT   <  >", "ELIGE PILOTO   <  >"), Rect2(60, 218, 445, 44), 21)
		for i in CHOICES.size():
			_panel(CHOICES[i], PILOTS[i], pilot == i)
		_panel(ONLINE, _text("Online", "En línea") + "   /   Enter · A", true)
		_panel(PRACTICE, _text("Practice", "Práctica") + "   /   P · X")
		_label(notice if notice else _text("2 players   /   3 laps", "2 jugadores   /   3 vueltas"), Rect2(50, 574, 464, 56), 20)
		return
	_panel(BACK, _text("Exit", "Salir") + "  /  Esc", false, 22)
	if mode == Mode.WAITING:
		var waiting := socket.get_ready_state() == WebSocketPeer.STATE_OPEN
		var message := _text("Waiting for rival...", "Esperando rival...") if waiting else _text("Connecting...", "Conectando...")
		_panel(Rect2(300, 286, 680, 120), message, false, 35)
		return
	var car: Dictionary = race.cars[local]
	var lap := mini(Race.LAPS, 1 + floori(car.distance / race.length))
	var rank := 1
	for rival in race.cars:
		if rival.distance > car.distance:
			rank += 1
	if race.winner >= 0:
		rank = 1 if race.winner == local else 2
	_panel(Rect2(30, 22, 290, 62), "%s   %d/%d    |    #%d" % [_text("Lap", "Vuelta"), lap, Race.LAPS, rank])
	_panel(Rect2(335, 22, 175, 62), "%d km/h" % roundi(car.speed * 3.6))
	var turbo := "TURBO" if touch_ui else _text("Space / X", "Espacio / X")
	if car.boost > 0:
		turbo = "TURBO >>>"
	elif not car.charge:
		turbo = _text("Empty", "Sin turbo")
	_panel(Rect2(525, 22, 230, 62), turbo, car.charge or car.boost > 0)
	if mode == Mode.RESULT:
		var won := _text("You win!", "¡Ganaste!") if race.winner == local else _text("Rival wins", "Ganó tu rival")
		_panel(Rect2(320, 280, 640, 130), won if race.cars.size() > 1 else _text("Finish!", "¡Meta!"), true, 48)
	elif race.countdown > 0:
		_panel(Rect2(575, 233, 130, 130), str(ceili(race.countdown)), false, 72)
	if touch_ui and mode == Mode.RACING:
		var names := ["<", ">", _text("Brake", "Freno"), "Gas", "Turbo"]
		for i in BUTTONS.size():
			_panel(BUTTONS[i], names[i], touches.values().has(i), 30)
	elif race.countdown > 0:
		_panel(Rect2(180, 595, 920, 64), _text("WASD / Arrows   ·   Space: turbo     |     Xbox: LS   RT   LT   X",
			"WASD / Flechas   ·   Espacio: turbo     |     Xbox: LS   RT   LT   X"))

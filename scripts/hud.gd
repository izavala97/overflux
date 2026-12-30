extends Control

signal pilot_changed(index: int)
signal requested(action: String, code: String)
signal leave

enum Screen { MENU, CODE, WAITING, RACING, RESULT }

const Race := preload("res://scripts/race.gd")
const Protocol := preload("res://scripts/protocol.gd")
const DISPLAY := preload("res://fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const BODY := preload("res://fonts/Barlow-SemiBold.ttf")
const DARK := Color("101830")
const PANEL := Color("1e2c49")
const WHITE := Color("fff9ef")
const MUTED := Color("adc0d6")
const ACCENTS := [Color("ff8350"), Color("54edcc")]
const PILOTS := ["KIRO", "LUMA"]
const ACTIONS := ["quick", "create", "join", "practice"]
const KEYS := ["ENTER   /   A", "C   /   Y", "J   /   RB", "P   /   X"]
const PILOT_RECTS := [Rect2(58, 206, 198, 62), Rect2(270, 206, 198, 62)]
const BACK := Rect2(1106, 24, 144, 56)
const COPY := Rect2(60, 428, 408, 70)
const BUTTONS := [
	Rect2(24, 550, 140, 140), Rect2(178, 550, 140, 140),
	Rect2(944, 550, 140, 140), Rect2(1098, 550, 158, 140), Rect2(1098, 404, 158, 132)
]

var pilot := 0
var screen := Screen.MENU
var focus := 0
var digit_focus := 0
var code := ""
var notice := ""
var waiting := false
var pressed := []
var touch_ui := DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")
var spanish := TranslationServer.get_locale().begins_with("es")
var race: Race
var local := 0
var map_line := PackedVector2Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func text(en: String, es: String) -> String:
	return es if spanish else en


func connection_error(reason: String) -> String:
	match reason:
		"missing": return text("Code not found or expired", "Código incorrecto o caducado")
		"full": return text("This room is full", "Esta sala está llena")
		"busy": return text("Server full. Try again later", "Servidor lleno. Inténtalo más tarde")
		"expired": return text("Lobby expired. Create a new one", "La sala caducó. Crea otra")
		"left": return text("Rival disconnected", "Tu rival se desconectó")
		"protocol": return text("Version mismatch. Reload the game", "Versión incompatible. Recarga el juego")
		_: return text("Disconnected. Check the server", "Sin conexión. Revisa el servidor")


func reset(message: String, retry: bool) -> void:
	screen = Screen.CODE if retry else Screen.MENU
	waiting = false
	notice = message
	code = ""
	queue_redraw()


func _pick(index: int) -> void:
	if pilot != index:
		pilot = index
		pilot_changed.emit(pilot)
		queue_redraw()


func _select(index: int) -> void:
	focus = index
	if ACTIONS[index] == "join":
		digit_focus = 0
		reset("", true)
	else:
		requested.emit(ACTIONS[index], "")


func _keypad(index: int) -> void:
	notice = ""
	if index == 11:
		if Protocol.valid_code(code):
			requested.emit("join", code)
		else:
			notice = text("Enter a valid six-digit code", "Introduce un código válido de seis dígitos")
	elif index == 9:
		code = code.left(-1)
	elif code.length() < Protocol.CODE_SIZE:
		code += "0" if index == 10 else str(index + 1)
		if code.length() == Protocol.CODE_SIZE:
			digit_focus = 11
	queue_redraw()


func _copy_code() -> void:
	DisplayServer.clipboard_set(code)
	notice = text("Code copied", "Código copiado") if DisplayServer.clipboard_get() == code else text("Share the number above", "Comparte el número de arriba")
	queue_redraw()


func paste_code() -> void:
	var pasted := DisplayServer.clipboard_get().strip_edges().replace(" ", "")
	if Protocol.valid_code(pasted):
		code = pasted
		digit_focus = 11
		notice = ""
	else:
		notice = text("Type the six digits to join", "Escribe los seis dígitos para entrar")
	queue_redraw()


func navigate(key: int, button: int) -> void:
	var accept := key in [KEY_ENTER, KEY_KP_ENTER] or button == JOY_BUTTON_A
	if key == KEY_ESCAPE or button == JOY_BUTTON_BACK or (screen != Screen.RACING and button == JOY_BUTTON_B):
		if screen != Screen.MENU:
			leave.emit()
		return
	var horizontal := int(key == KEY_RIGHT or button == JOY_BUTTON_DPAD_RIGHT) - int(key == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT)
	var vertical := int(key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN) - int(key == KEY_UP or button == JOY_BUTTON_DPAD_UP)
	match screen:
		Screen.MENU:
			if horizontal or key in [KEY_A, KEY_D]:
				_pick(1 - pilot)
			elif vertical:
				focus = posmod(focus + vertical, ACTIONS.size())
			elif accept:
				_select(focus)
			elif key == KEY_C or button == JOY_BUTTON_Y:
				_select(1)
			elif key == KEY_J or button == JOY_BUTTON_RIGHT_SHOULDER:
				_select(2)
			elif key == KEY_P or button == JOY_BUTTON_X:
				_select(3)
		Screen.CODE:
			if horizontal or vertical:
				digit_focus = posmod(digit_focus + horizontal + 3 * vertical, 12)
			elif button == JOY_BUTTON_A:
				_keypad(digit_focus)
			elif accept:
				_keypad(11)
			elif key == KEY_BACKSPACE or button == JOY_BUTTON_X:
				_keypad(9)
			elif key >= KEY_0 and key <= KEY_9:
				_keypad(10 if key == KEY_0 else key - KEY_1)
			elif key >= KEY_KP_0 and key <= KEY_KP_9:
				_keypad(10 if key == KEY_KP_0 else key - KEY_KP_1)
		Screen.WAITING:
			if waiting and not code.is_empty() and (accept or key == KEY_C):
				_copy_code()
		Screen.RESULT:
			if accept:
				leave.emit()
	queue_redraw()


func _row(i: int) -> Rect2:
	return Rect2(58, 304 + i * 76, 410, 64)


func _key(i: int) -> Rect2:
	return Rect2(58 + i % 3 * 141, 304 + floori(i / 3.0) * 76, 128, 64)


func hover(pos: Vector2) -> void:
	if screen == Screen.MENU:
		for i in ACTIONS.size():
			if focus != i and _row(i).has_point(pos):
				focus = i
				queue_redraw()
	elif screen == Screen.CODE:
		for i in 12:
			if digit_focus != i and _key(i).has_point(pos):
				digit_focus = i
				queue_redraw()


func click(pos: Vector2) -> void:
	if screen != Screen.MENU and BACK.has_point(pos):
		leave.emit()
	elif screen == Screen.MENU:
		for i in 2:
			if PILOT_RECTS[i].has_point(pos):
				_pick(i)
		for i in ACTIONS.size():
			if _row(i).has_point(pos):
				_select(i)
	elif screen == Screen.CODE:
		for i in 12:
			if _key(i).has_point(pos):
				_keypad(i)
	elif screen == Screen.WAITING and waiting and not code.is_empty() and COPY.has_point(pos):
		_copy_code()
	elif screen == Screen.RESULT:
		leave.emit()


func _type(value: String, x: float, y: float, size: int, color := WHITE, font := DISPLAY) -> void:
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _center(value: String, rect: Rect2, size: int, color := WHITE, font := DISPLAY) -> void:
	var baseline := rect.get_center().y + (font.get_ascent(size) - font.get_descent(size)) * 0.5
	draw_string(font, Vector2(rect.position.x, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)


func _plate(rect: Rect2, color: Color, skew := 10.0) -> void:
	var a := rect.position
	var b := rect.end
	draw_colored_polygon(PackedVector2Array([a + Vector2(skew, 0), Vector2(b.x, a.y), b - Vector2(skew, 0), Vector2(a.x, b.y)]), color)


func _draw() -> void:
	if screen in [Screen.MENU, Screen.CODE, Screen.WAITING]:
		_draw_menu()
	else:
		_draw_race()
	if screen != Screen.MENU:
		_plate(BACK, DARK)
		var title := text("EXIT", "SALIR") if screen == Screen.RACING else text("BACK", "VOLVER")
		_center(title if touch_ui else title + "  /  ESC", BACK, 22)


func _draw_menu() -> void:
	var accent: Color = ACCENTS[pilot]
	_plate(Rect2(-170, 0, 769, 720), Color("0b142df5"), 110)
	_plate(Rect2(496, 0, 115, 720), accent, 110)
	_plate(Rect2(508, 0, 113, 720), WHITE, 110)
	_type("OVER", 53, 119, 104)
	var start := 53 + DISPLAY.get_string_size("OVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
	_type("FLUX", start, 119, 104, accent)
	for i in 3:
		_plate(Rect2(start + 188 + i * 16, 46, 25, 73), accent, 15)
	_type("01     /     SUNSET QUAY     /     " + text("3 LAPS", "3 VUELTAS"), 64, 157, 20, MUTED, BODY)
	if screen == Screen.MENU:
		for i in 2:
			var rect: Rect2 = PILOT_RECTS[i]
			_plate(rect, ACCENTS[i] if i == pilot else PANEL)
			_center(PILOTS[i], rect, 34, DARK if i == pilot else MUTED)
			if i != pilot:
				_plate(Rect2(rect.position.x + 10, rect.position.y + 8, 10, 46), ACCENTS[i], 6)
		var labels := [text("QUICK RACE", "CARRERA RÁPIDA"), text("CREATE ROOM", "CREAR SALA"),
			text("JOIN BY CODE", "UNIRSE CON CÓDIGO"), text("PRACTICE", "PRÁCTICA")]
		for i in labels.size():
			var rect := _row(i)
			var ink := DARK if i == focus else WHITE
			_plate(rect, WHITE if i == focus else PANEL)
			if i == focus:
				_plate(Rect2(58, rect.position.y, 18, 64), accent)
			_type(labels[i], 88, rect.position.y + 43, 31, ink)
			if not touch_ui:
				draw_string(BODY, rect.position + Vector2(0, 39), KEYS[i], HORIZONTAL_ALIGNMENT_RIGHT, 380, 17, ink if i == focus else MUTED)
	elif screen == Screen.CODE:
		_type(text("ROOM CODE", "CÓDIGO DE SALA"), 62, 207, 23, accent, BODY)
		for i in Protocol.CODE_SIZE:
			var rect := Rect2(59 + 69 * i, 218, 61, 67)
			_plate(rect, PANEL, 5)
			_center(code[i] if i < code.length() else "-", rect, 44, WHITE if i < code.length() else MUTED)
		for i in 12:
			var digit := str(i + 1)
			if i == 9:
				digit = text("DEL", "BORRAR")
			elif i == 10:
				digit = "0"
			elif i == 11:
				digit = text("JOIN", "ENTRAR")
			var selected := i == digit_focus or (i == 11 and Protocol.valid_code(code))
			_plate(_key(i), accent if selected else PANEL)
			_center(digit, _key(i), 29 if i in [9, 11] else 38, DARK if selected else WHITE)
	elif not waiting:
		_type(text("CONNECTING...", "CONECTANDO..."), 58, 345, 54, accent)
		_type(text("Starting the server can take a minute.", "El servidor puede tardar un minuto."), 61, 391, 21, MUTED, BODY)
	elif code.is_empty():
		_type(text("QUICK RACE", "CARRERA RÁPIDA"), 58, 331, 53, accent)
		_type(text("Waiting for a second driver...", "Esperando a otro piloto..."), 62, 386, 26, WHITE, BODY)
	else:
		_type(text("PRIVATE ROOM", "SALA PRIVADA"), 61, 249, 45)
		_type("1 / 2", 390, 247, 31, accent)
		_type(text("Send this code to your friend", "Comparte el código con tu amigo"), 63, 291, 22, MUTED, BODY)
		_center(code.substr(0, 3) + "  " + code.substr(3), Rect2(58, 300, 408, 110), 100, accent)
		_plate(COPY, WHITE)
		_center(text("COPY CODE", "COPIAR CÓDIGO"), COPY, 32, DARK)
		_type(text("Starts when your friend joins.", "Inicia cuando entre tu amigo."), 63, 557, 22, WHITE, BODY)
		_type(text("Invite expires in 5 minutes.", "La invitación caduca en 5 minutos."), 63, 592, 20, MUTED, BODY)
	if not notice.is_empty():
		_type(notice, 58, 655, 21, Color("ffcb79"), BODY)
	elif screen == Screen.MENU:
		_type(text("Tap a driver to switch", "Toca un piloto para cambiar") if touch_ui else text("A / D    Driver       Arrow keys    Mode", "A / D    Piloto       Flechas    Modo"), 62, 658, 19, MUTED, BODY)
	_plate(Rect2(970, 620, 267, 66), DARK)
	_type("0%d" % (pilot + 1), 998, 669, 49, accent)
	_type(PILOTS[pilot], 1077, 669, 49)


func setup_map(course: Race) -> void:
	if not Race.valid_course(course.track):
		return
	var bounds := Rect2(Vector2.ZERO, Vector2.ZERO)
	for i in 97:
		var p := course.point(course.length * i / 96)
		map_line.append(Vector2(p.x, p.z))
		bounds = bounds.expand(map_line[i])
	for i in map_line.size():
		map_line[i] = (map_line[i] - bounds.get_center()) * (134.0 / maxf(bounds.size.x, bounds.size.y))


func _draw_race() -> void:
	var car: Dictionary = race.cars[local]
	var lap := mini(Race.LAPS, 1 + floori(car.distance / race.length))
	var rank := 1
	if race.cars.size() > 1:
		var rival: Dictionary = race.cars[1 - local]
		rank = 2 if rival.distance > car.distance or (rival.distance == car.distance and local == 1) else 1
	if race.winner >= 0:
		rank = 1 if race.winner == local else 2
	var accent: Color = ACCENTS[pilot]
	_plate(Rect2(24, 24, 235, 73), DARK)
	_plate(Rect2(24, 24, 86, 73), accent)
	_type("#%d" % rank, 42, 78, 52, DARK)
	_type(text("LAP", "VUELTA"), 118, 52, 17, MUTED, BODY)
	_type("%d / %d" % [lap, Race.LAPS], 116, 85, 35)
	var base := Vector2(1170, 177)
	draw_set_transform(base)
	draw_polyline(map_line, DARK, 10, true)
	draw_polyline(map_line, WHITE, 4, true)
	for i in race.cars.size():
		var index := roundi(96 * fposmod(race.cars[i].distance, race.length) / race.length)
		draw_circle(map_line[index], 9, DARK)
		draw_circle(map_line[index], 6, accent if i == local else WHITE)
	draw_set_transform(Vector2.ZERO)
	var pos := Vector2(475, 24) if touch_ui else Vector2(912, 616)
	_plate(Rect2(pos, Vector2(338, 72)), DARK)
	_type("%03d" % roundi(car.speed * 3.6), pos.x + 19, pos.y + 55, 54)
	_type("KM/H", pos.x + 108, pos.y + 51, 17, MUTED, BODY)
	var ready: bool = car.charge or car.boost > 0
	var turbo := "TURBO" if touch_ui else text("SPACE / X", "ESPACIO / X")
	if car.boost > 0:
		turbo = "TURBO >>"
	elif not car.charge:
		turbo = text("EMPTY", "SIN TURBO")
	var meter := Rect2(pos + Vector2(169, 8), Vector2(157, 56))
	_plate(meter, ACCENTS[1] if ready else PANEL)
	_center(turbo, meter, 26, DARK if ready else MUTED)
	if screen == Screen.RESULT:
		var won := text("YOU WIN!", "¡GANASTE!") if race.winner == local else text("RIVAL WINS", "GANÓ TU RIVAL")
		_plate(Rect2(395, 250, 490, 156), DARK, 30)
		_center(won if race.cars.size() > 1 else text("FINISH!", "¡META!"), Rect2(395, 263, 490, 80), 64, accent)
		_center(text("Back to menu", "Volver al menú"), Rect2(395, 340, 490, 42), 24, WHITE, BODY)
	elif race.countdown > 0:
		_plate(Rect2(579, 161, 122, 108), DARK, 16)
		_center(str(ceili(race.countdown)), Rect2(579, 154, 122, 118), 88, accent)
	if touch_ui and screen == Screen.RACING:
		var names := ["<", ">", text("BRAKE", "FRENO"), "GAS", "TURBO"]
		for i in BUTTONS.size():
			_plate(BUTTONS[i], accent if i in pressed else Color("101830c9"))
			_center(names[i], BUTTONS[i], 47 if i < 2 else 33, DARK if i in pressed else WHITE)
	elif race.countdown > 0:
		_plate(Rect2(34, 620, 652, 64), DARK)
		_center(text("WASD / Arrows   ·   Space: turbo     |     Xbox: LS   RT   LT   X", "WASD / Flechas   ·   Espacio: turbo     |     Xbox: LS   RT   LT   X"),
			Rect2(34, 620, 652, 64), 21, WHITE, BODY)

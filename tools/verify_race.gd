extends SceneTree

const Race := preload("res://scripts/race.gd")
const Main := preload("res://scripts/main.gd")
const Protocol := preload("res://scripts/protocol.gd")
const Hud := preload("res://scripts/hud.gd")
const GAS := [0.0, 1.0, false]
const DT := 1.0 / 60
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _run() -> void:
	_check_network()
	var race := Race.new()
	race.add_car(0)
	race.add_car(1)
	race.tick(DT, [GAS, GAS])
	_check(race.cars[0].distance == 0, "The countdown must lock the grid")
	race.countdown = 0
	race.tick(DT, [[0, 1, true], GAS])
	_check(not race.cars[0].charge and race.cars[0].speed > race.cars[1].speed, "Turbo did not fire")
	for car in race.cars:
		car.distance = race.length * Race.PADS[0] - 0.1
		car.speed = 30
		car.charge = false
	race.cars[0].lane = Race.LANES[0]
	race.tick(DT, [GAS, GAS])
	_check(race.cars[0].charge and not race.cars[1].charge, "Only crossing the pad should refill turbo")
	race.cars[0].lane = Race.LANE_LIMIT
	race.cars[0].angle = 0.4
	race.tick(DT, [[1, 1, false], Race.NEUTRAL])
	_check(race.cars[0].lane <= Race.LANE_LIMIT and race.cars[0].angle < 0 and race.cars[0].speed <= 16,
		"Rail contact must turn the wider kart inward and clear the rear wheels")
	for i in 12000:
		race.tick(DT, [GAS, Race.NEUTRAL])
		if race.winner >= 0:
			break
	_check(race.winner == 0 and race.cars[0].distance == race.length * Race.LAPS, "Three-lap finish failed")
	var close := Race.new()
	close.countdown = 0
	for i in 2:
		close.add_car(i)
		close.cars[i].distance = close.length * Race.LAPS - (0.4 if i == 0 else 0.1)
		close.cars[i].speed = 32
	close.tick(DT, [GAS, GAS])
	_check(close.winner == 1, "Arrival order within one physics tick must matter")
	var game: Main = preload("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var circuit := game.circuit
	_check(circuit.coast.mesh != null and circuit.coast.palms.instance_count > 0, "Expected visible terrain and palm instances")
	var original := circuit.curve.get_point_position(0)
	var moved := original + Vector3(5, 0, 0)
	var mesh := circuit.ribbon.mesh
	var islands := circuit.coast.mesh
	circuit.curve.set_point_position(0, moved)
	_check(circuit.ribbon.mesh != mesh and circuit.arch.position.is_equal_approx(moved),
		"Editing the first point must rebuild the road and move the starting arch")
	_check(circuit.coast.mesh != islands, "Terrain must follow edited bends")
	_check(Race.new().position_at(0, 0).is_equal_approx(moved), "The simulation must use the edited centerline")
	circuit.curve.set_point_position(0, original)
	game.hud.navigate(KEY_NONE, JOY_BUTTON_DPAD_RIGHT)
	_check(circuit.karts[0].name == "Luma", "The menu must load the selected vehicle scene")
	game.hud.navigate(KEY_NONE, JOY_BUTTON_RIGHT_SHOULDER)
	game.hud.navigate(KEY_NONE, JOY_BUTTON_A)
	game.hud.navigate(KEY_2, -1)
	game.hud.navigate(KEY_KP_3, -1)
	game.hud.navigate(KEY_BACKSPACE, -1)
	game.hud.navigate(KEY_ENTER, -1)
	_check(game.hud.code == "12" and game.hud.screen == Hud.Screen.CODE and not game.hud.notice.is_empty(),
		"The keypad must support combined inputs and block incomplete codes")
	game.hud.navigate(KEY_NONE, JOY_BUTTON_B)
	_check(game.hud.screen == Hud.Screen.MENU and game.hud.code.is_empty(), "Cancel must clear a partial invite")
	game._start("practice")
	game._process(DT)
	var kart := circuit.karts[0]
	var wheel: Node3D = kart.get_node("FrontLeft")
	var initial := wheel.basis
	kart.drive(30, 0.4, 0.5, DT)
	_check(not wheel.basis.is_equal_approx(initial) and kart.get_node("Turbo").visible,
		"Wheel animation and exhaust must respond to the actual car state")
	_touch(game, 0, 3, true)
	_touch(game, 1, 0, true)
	_check(game._controls() == [-1.0, 1.0, false], "Multi-touch steering and throttle failed")
	_touch(game, 1, 0, false)
	_check(game._controls() == GAS, "Lifting the steering finger must not cancel throttle")
	_touch(game, 0, 3, false)
	_check(game._controls() == Race.NEUTRAL, "Touch controls stayed active")
	game.queue_free()
	print("Overflux checks: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _check_network() -> void:
	var axes := Race.NEUTRAL.duplicate()
	_check(Protocol.apply_controls(Protocol.controls([-0.5, 1, true]), axes), "Expected valid gamepad controls")
	Protocol.apply_controls(Protocol.controls([0.5, -1, false]), axes)
	_check(absf(axes[0] - 0.5) < 0.005 and axes[1] == -1 and axes[2], "Do not lose a tap between ticks")
	_check(not Protocol.apply_controls(PackedByteArray([255, 0, 0]), axes), "Reject out-of-range steering")
	var server := Race.new()
	server.add_car(1)
	server.add_car(0)
	server.countdown = 0
	server.tick(DT, [[0.3, 1, true], GAS])
	var packet := Protocol.snapshot(server)
	packet[0] = 1
	var client := Race.new()
	_check(Protocol.read_snapshot(packet, client) == 1 and client.winner == -1, "Check the receiving slot and ongoing race")
	for i in 2:
		for field in ["pilot", "distance", "lane", "speed", "angle", "boost", "charge"]:
			_check(is_equal_approx(float(client.cars[i][field]), float(server.cars[i][field])), "Snapshot lost " + field)
	server.winner = 0
	_check(Protocol.read_snapshot(Protocol.snapshot(server), client) == 0 and client.winner == 0,
		"A new snapshot must update the winner, including slot zero")
	_check(Protocol.read_snapshot(packet.slice(0, -1), client) == -1, "Reject truncated snapshots")


func _touch(game: Main, finger: int, button: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = Main.BUTTONS[button].get_center()
	event.pressed = down
	game._input(event)

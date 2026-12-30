extends SceneTree

const Race := preload("res://scripts/race.gd")
const Main := preload("res://scripts/main.gd")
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
	var original := circuit.curve.get_point_position(0)
	var moved := original + Vector3(5, 0, 0)
	var mesh := circuit.ribbon.mesh
	circuit.curve.set_point_position(0, moved)
	_check(circuit.ribbon.mesh != mesh and circuit.arch.position.is_equal_approx(moved),
		"Editing the first point must rebuild the road and move the starting arch")
	_check(Race.new().position_at(0, 0).is_equal_approx(moved), "The simulation must use the edited centerline")
	circuit.curve.set_point_position(0, original)
	circuit.preview(1)
	_check(circuit.karts[0].name == "Luma", "The menu must load the selected vehicle scene")
	game._start(false)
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


func _touch(game: Main, finger: int, button: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = Main.BUTTONS[button].get_center()
	event.pressed = down
	game._input(event)

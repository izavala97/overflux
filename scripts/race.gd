@tool
extends RefCounted

const LAPS := 3
const WIDTH := 8.0
# Half-width of the tires plus clearance for the rear wheel when bouncing off a rail.
const LANE_LIMIT := WIDTH - 1.4
const PADS := [0.08, 0.24, 0.43, 0.60, 0.76, 0.91]
const LANES := [-4, 3, -3, 4, 0, -4]
const NEUTRAL := [0.0, 0.0, false]

const COURSE := preload("res://scenes/sunset_quay.tres")
var track: Curve3D
var length: float
var cars: Array = []
var countdown := 3.0
var winner := -1


func _init(course: Curve3D = COURSE) -> void:
	track = course
	length = track.get_baked_length()


static func valid_course(course: Curve3D) -> bool:
	return course != null and course.point_count >= 3 and course.closed and course.get_baked_length() >= 1


func add_car(pilot: int) -> void:
	cars.append({
		"pilot": pilot, "distance": 0.0, "lane": -2.0 if cars.is_empty() else 2.0,
		"speed": 0.0, "angle": 0.0, "charge": true, "boost": 0.0
	})


func point(distance: float) -> Vector3:
	return track.sample_baked(fposmod(distance, length), true)


func heading(distance: float) -> float:
	var tangent := point(distance + 1) - point(distance - 1)
	return atan2(tangent.z, tangent.x)


func frame_at(distance: float) -> Transform3D:
	var right := (point(distance + 1) - point(distance - 1)).cross(Vector3.UP).normalized()
	return Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), point(distance))


func position_at(distance: float, lane: float) -> Vector3:
	var frame := frame_at(distance)
	return frame.origin + frame.basis.x * lane


func tick(dt: float, inputs: Array) -> void:
	if winner >= 0:
		return
	if countdown > 0:
		countdown = maxf(0, countdown - dt)
		return
	var first := INF
	for i in cars.size():
		var car: Dictionary = cars[i]
		var before: float = car.distance
		_drive(car, inputs[i], dt)
		if car.distance >= length * LAPS:
			var fraction: float = (length * LAPS - before) / (car.distance - before)
			if fraction < first:
				first = fraction
				winner = i
			car.distance = length * LAPS


func _drive(car: Dictionary, controls: Array, dt: float) -> void:
	var steer: float = controls[0]
	var throttle: float = controls[1]
	if controls[2] and car.charge and car.boost <= 0:
		car.boost = 1.15
		car.charge = false
	car.boost = maxf(0, car.boost - dt)
	var target := 55.0 if car.boost > 0 else 37.0 * maxf(throttle, 0)
	var rate := 35.0 if throttle < 0 or car.boost > 0 else (14.0 if throttle > 0 else 8.0)
	car.speed = move_toward(car.speed, target, rate * dt)
	var start: float = car.distance
	var travel: float = car.speed * dt
	# Assisted steering: keep a heading relative to the moving road tangent.
	car.angle = move_toward(car.angle, steer * 0.59, 1.75 * dt)
	car.distance += travel * cos(car.angle)
	car.angle = clampf(car.angle - angle_difference(heading(start), heading(car.distance)), -0.8, 0.8)
	car.lane += travel * sin(car.angle)
	if absf(car.lane) > LANE_LIMIT:
		car.lane = signf(car.lane) * LANE_LIMIT
		car.speed = minf(car.speed, 16)
		car.angle = -signf(car.lane) * 0.13
	for i in PADS.size():
		var gap := fposmod(length * PADS[i] - start, length)
		if gap <= car.distance - start and absf(car.lane - LANES[i]) <= 2:
			car.charge = true

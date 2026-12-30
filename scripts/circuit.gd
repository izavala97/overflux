@tool
extends Path3D

const Race := preload("res://scripts/race.gd")
const Coast := preload("res://scripts/coast.gd")
const TrackMesh := preload("res://scripts/track_mesh.gd")
const Kart := preload("res://scripts/kart.gd")
const PILOTS := [preload("res://scenes/kiro.tscn"), preload("res://scenes/luma.tscn")]
@onready var camera: Camera3D = $Camera3D
var karts: Array[Node3D] = []
@onready var ribbon := MeshInstance3D.new()
@onready var arch := Node3D.new()
@onready var coast := Coast.new()


func _ready() -> void:
	add_child(ribbon)
	add_child(arch)
	add_child(coast)
	var banner := Label3D.new()
	banner.position = Vector3(0, 6.25, 0.13)
	banner.text = "OVERFLUX"
	banner.font = preload("res://fonts/BarlowCondensed-ExtraBoldItalic.ttf")
	banner.font_size = 128
	banner.outline_size = 0
	banner.pixel_size = 0.011
	arch.add_child(banner)
	if Engine.is_editor_hint():
		for pilot in PILOTS.size():
			karts.append(_kart(pilot))
	curve_changed.connect(_rebuild)
	_rebuild()


func _get_configuration_warnings() -> PackedStringArray:
	if not Race.valid_course(curve):
		return ["Use a closed course with at least three distinct points."]
	if curve != Race.COURSE:
		return ["Edit sunset_quay.tres in place. The race server uses this shared curve."]
	return []


func _rebuild() -> void:
	update_configuration_warnings()
	var valid := _get_configuration_warnings().is_empty()
	arch.visible = valid
	ribbon.visible = valid
	coast.visible = valid
	if not valid:
		if not Engine.is_editor_hint():
			push_error(_get_configuration_warnings()[0])
		return
	var race := Race.new(curve)
	arch.transform = race.frame_at(0)
	if Engine.is_editor_hint():
		for i in karts.size():
			karts[i].position = race.position_at(0, -2 if i == 0 else 2)
			karts[i].rotation.y = arch.rotation.y
	ribbon.mesh = TrackMesh.new().build(race)
	coast.build(race)


func _kart(pilot: int) -> Node3D:
	var kart: Node3D = PILOTS[pilot].instantiate()
	add_child(kart)
	return kart


func clear_karts() -> void:
	for kart in karts:
		kart.queue_free()
	karts.clear()


func preview(pilot: int) -> void:
	clear_karts()
	karts.append(_kart(pilot))
	var start := arch.position
	karts[0].position = start
	camera.fov = 51
	camera.position = start + Vector3(3.56, 2.22, -4.98)
	camera.look_at(to_global(start + Vector3(1.65, 0.75, 1.19)))


func follow(race: Race, local: int, dt: float, age: float) -> void:
	var fresh := karts.is_empty()
	var direction := 0.0
	var weight := 1.0 if fresh else 1.0 - exp(-24 * dt)
	for i in race.cars.size():
		var car: Dictionary = race.cars[i]
		if i >= karts.size():
			karts.append(_kart(int(car.pilot)))
		var kart: Kart = karts[i]
		var distance: float = car.distance + age * car.speed * cos(car.angle)
		var lane := clampf(car.lane + age * car.speed * sin(car.angle), -Race.LANE_LIMIT, Race.LANE_LIMIT)
		var pose := race.frame_at(distance)
		var angle := atan2(pose.basis.z.x, pose.basis.z.z)
		kart.position = kart.position.lerp(pose.origin + pose.basis.x * lane, weight)
		kart.rotation.y = lerp_angle(kart.rotation.y, angle - car.angle, weight)
		kart.drive(car.speed if race.winner == -1 else 0, car.angle, car.boost if race.winner == -1 else 0, dt)
		if i == local:
			direction = angle
	var driver: Dictionary = race.cars[local]
	var center := karts[local].position
	var forward := Vector3.FORWARD.rotated(Vector3.UP, direction)
	camera.position = center - forward * 7.55 + Vector3.UP * 4.6
	camera.look_at(to_global(center + forward * 4 + Vector3.UP * 1.63))
	camera.fov = lerpf(camera.fov, 83 if driver.boost > 0 else 67, minf(1, dt * 6))

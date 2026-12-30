@tool
extends Path3D

const Race := preload("res://scripts/race.gd")
const PAINT := [Color("ff7549"), Color("55edcf")]
const INK := Color("182039")
const WHITE := Color("fff4d8")
const PILOTS := [preload("res://scenes/kiro.tscn"), preload("res://scenes/luma.tscn")]
@onready var camera: Camera3D = $Camera3D
var karts: Array[Node3D] = []
var road := SurfaceTool.new()
@onready var ribbon := MeshInstance3D.new()
@onready var arch := Node3D.new()


func _ready() -> void:
	add_child(ribbon)
	add_child(arch)
	for side in [-1, 1]:
		_box(arch, Vector3(side * 8, 3, 0), Vector3(0.55, 6, 0.55), PAINT[0])
	_box(arch, Vector3(0, 6, 0), Vector3(16.6, 0.65, 0.6), WHITE)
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
	if not valid:
		if not Engine.is_editor_hint():
			push_error(_get_configuration_warnings()[0])
		return
	var race := Race.new(curve)
	arch.position = race.point(0)
	arch.rotation.y = -race.heading(0) - PI / 2
	if Engine.is_editor_hint():
		for i in karts.size():
			karts[i].position = race.position_at(0, -2 if i == 0 else 2)
			karts[i].rotation.y = arch.rotation.y
	road.clear()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := ceili(race.length / 2)
	for i in segments:
		var a := race.length * i / segments
		var b := race.length * (i + 1) / segments
		_strip(race, a, b, -8, 8, 0, Color("343952") if i % 2 else Color("373c55"))
		if i % 4 < 2:
			_strip(race, a, b, -0.08, 0.08, 0.015, Color("8e92a7"))
		for side in [-1, 1]:
			_strip(race, a, b, side * 7.3, side * 8, 0.02, WHITE if i % 4 < 2 else PAINT[0])
			var u := race.position_at(a, side * 8)
			var v := race.position_at(b, side * 8)
			_quad(u, v, v + Vector3.UP, u + Vector3.UP, INK)
			_quad(u + Vector3.UP, v + Vector3.UP, v + Vector3.UP * 1.16, u + Vector3.UP * 1.16, PAINT[1])
	for i in Race.PADS.size():
		var d: float = Race.PADS[i] * race.length
		var x: float = Race.LANES[i]
		_strip(race, d - 2, d + 2, x - 2, x + 2, 0.04, PAINT[1])
		for j in [-1, 0, 1]:
			_strip(race, d + j, d + j + 0.3, x - 1.6, x + 1.6, 0.06, INK)
	for x in range(-8, 8):
		for row in 2:
			_strip(race, row, row + 1, x, x + 1, 0.04, WHITE if (x + row) % 2 else INK)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	road.set_material(material)
	ribbon.mesh = road.commit()


func _strip(race: Race, a: float, b: float, left: float, right: float, height: float, color: Color) -> void:
	var up := Vector3.UP * height
	_quad(race.position_at(a, left) + up, race.position_at(a, right) + up,
		race.position_at(b, right) + up, race.position_at(b, left) + up, color)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	road.set_color(color)
	for vertex in [a, b, c, a, c, d]:
		road.add_vertex(vertex)


func _box(parent: Node3D, center: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.8
	box.material = paint
	node.mesh = box
	node.position = center
	parent.add_child(node)
	return node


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
	camera.position = start + Vector3(3.3, 2.3, -4.5)
	camera.look_at(to_global(start + Vector3(1.9, 1.1, 1.4)))


func follow(race: Race, local: int, dt: float) -> void:
	var fresh := karts.is_empty()
	for i in race.cars.size():
		var car: Dictionary = race.cars[i]
		if i >= karts.size():
			karts.append(_kart(int(car.pilot)))
		var weight := 1.0 if fresh else 1.0 - exp(-24 * dt)
		var kart := karts[i]
		kart.position = kart.position.lerp(race.position_at(car.distance, car.lane), weight)
		kart.rotation.y = lerp_angle(kart.rotation.y, -race.heading(car.distance) - PI / 2 - car.angle, weight)
	var driver: Dictionary = race.cars[local]
	var center := karts[local].position
	var forward := Vector3.FORWARD.rotated(Vector3.UP, -race.heading(driver.distance) - PI / 2)
	camera.position = center - forward * 7 + Vector3.UP * 4
	camera.look_at(to_global(center + forward * 5 + Vector3.UP * 0.6))
	camera.fov = lerpf(camera.fov, 83 if driver.boost > 0 else 67, minf(1, dt * 6))

@tool
extends RefCounted

const Race := preload("res://scripts/race.gd")
const NAVY := Color("151e37")
const WHITE := Color("fff5de")
const RED := Color("ff563c")
const TEAL := Color("3af4d2")
const GOLD := Color("ffbf32")
const WIDTH := Race.WIDTH
var mesh := SurfaceTool.new()


func build(race: Race) -> ArrayMesh:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/asphalt.gdshader")
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(material)
	# Reuse one sample per cross section for both edges, lane paint and signs.
	var count := ceili(race.length / 2.6)
	var stride := race.length / count
	var a := race.frame_at(0)
	_gate(a)
	for i in count:
		var b := race.frame_at((i + 1) * stride)
		_asphalt(a, b, i * stride, (i + 1) * stride)
		for side in [-1, 1]:
			var left: Vector3 = a.origin + a.basis.x * (side * WIDTH)
			var right: Vector3 = b.origin + b.basis.x * (side * WIDTH)
			_wall(left, right, -3.6, 0.68, NAVY if i % 6 else Color("334668"))
			_wall(left, right, 0.68, 0.86, TEAL if i % 6 else WHITE)
			var lip := Vector3.UP * 0.86
			_quad(left + lip, right + lip, right + lip + b.basis.x * (0.36 * side),
				left + lip + a.basis.x * (0.36 * side), Color("62889c"))
		if i % 4 == 0:
			var bend := a.basis.z.cross(b.basis.z).y
			if absf(bend) > 0.057:
				_sign(a, signf(bend))
			elif i % 12 == 0 and i > 0:
				_flag(a, 1 if i % 24 else -1)
		a = b
	for i in Race.PADS.size():
		_pad(race, Race.PADS[i] * race.length, Race.LANES[i])
	mesh.index()
	return mesh.commit()


func _asphalt(a: Transform3D, b: Transform3D, start: float, end: float) -> void:
	var x := a.basis.x * WIDTH
	var y := b.basis.x * WIDTH
	mesh.set_color(WHITE)
	mesh.set_uv(Vector2(-WIDTH, start))
	mesh.add_vertex(a.origin - x)
	mesh.set_uv(Vector2(WIDTH, start))
	mesh.add_vertex(a.origin + x)
	mesh.set_uv(Vector2(WIDTH, end))
	mesh.add_vertex(b.origin + y)
	mesh.set_uv(Vector2(-WIDTH, start))
	mesh.add_vertex(a.origin - x)
	mesh.set_uv(Vector2(WIDTH, end))
	mesh.add_vertex(b.origin + y)
	mesh.set_uv(Vector2(-WIDTH, end))
	mesh.add_vertex(b.origin - y)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	mesh.set_uv(Vector2(10, 0))
	mesh.set_color(color)
	for vertex in [a, b, c, a, c, d]:
		mesh.add_vertex(vertex)


func _wall(a: Vector3, b: Vector3, low: float, high: float, color: Color) -> void:
	_quad(a + Vector3.UP * low, b + Vector3.UP * low, b + Vector3.UP * high, a + Vector3.UP * high, color)


func _panel(frame: Transform3D, x: float, y: float, w: float, h: float, z: float, color: Color) -> void:
	_wall(frame * Vector3(x - w / 2, 0, z), frame * Vector3(x + w / 2, 0, z), y - h / 2, y + h / 2, color)


func _gate(frame: Transform3D) -> void:
	_panel(frame, 0, 6.2, 18, 1.58, 0, NAVY)
	_panel(frame, 0, 7.03, 18, 0.12, 0, RED)
	_panel(frame, 0, 5.43, 18, 0.08, 0.05, WHITE)
	for side in [-1, 1]:
		var x: float = side * 8.6
		_panel(frame, x, 2.7, 1.45, 5.4, 0, NAVY)
		_panel(frame, x, 3.05, 1.1, 3.68, 0.06, RED)
		_panel(frame, x - side * 0.62, 2.7, 0.13, 5.4, 0.09, TEAL)
		_wall(frame * Vector3(x - side * 0.72, 0, -0.58), frame * Vector3(x - side * 0.72, 0, 0), 0, 7, Color("29304a"))
		for i in 10:
			for j in 3:
				if (i + j) % 2 == 0:
					_panel(frame, side * (3.15 + i * 0.4), 5.82 + j * 0.4, 0.4, 0.4, 0.05, WHITE)
		for i in 3:
			_panel(frame, side * 7.78, 5.83 + i * 0.39, 0.57, 0.25, 0.07, TEAL)


func _sign(frame: Transform3D, side: float) -> void:
	var x := side * (WIDTH + 1.6)
	_panel(frame, x, 1.05, 0.25, 2.6, 0, NAVY)
	_panel(frame, x, 2.38, 3.26, 1.84, 0.02, NAVY)
	_panel(frame, x, 3.28, 3.26, 0.09, 0.05, GOLD)
	for offset in [-0.62, 0.62]:
		var middle := frame * Vector3(x + offset - side * 0.65, 2.38, 0.09)
		var end := frame.basis.x * side * 0.71
		for direction in [-1, 1]:
			var arm: Vector3 = end + Vector3.UP * direction * 0.68
			_quad(middle, middle + end * 0.75, middle + arm + end * 0.75, middle + arm, GOLD)


func _flag(frame: Transform3D, side: float) -> void:
	var x := side * (WIDTH + 0.45)
	_panel(frame, x, 2.48, 0.12, 5.34, 0, NAVY)
	var top := frame * Vector3(x, 5.13, 0.01)
	var out := frame.basis.x * side * 1.04
	_quad(top, top + out, top + out + Vector3.DOWN * 2.7, top + Vector3.DOWN * 3.25, RED if side > 0 else TEAL)
	for i in 3:
		var a := top - Vector3.UP * (0.64 + i * 0.4) + frame.basis.z * 0.03
		var b := a + out + Vector3.UP * 0.5
		_quad(a, b, b + Vector3.UP * 0.22, a + Vector3.UP * 0.22, WHITE)


func _pad(race: Race, distance: float, lane: float) -> void:
	var frame := race.frame_at(distance)
	var origin := frame.origin + frame.basis.x * lane
	var x := frame.basis.x
	var z := frame.basis.z
	for layer in 2:
		var edge := 2.0 - layer * 0.16
		var center := origin + Vector3.UP * (0.025 + layer * 0.012)
		_quad(center - (x + z) * edge, center + (x - z) * edge, center + (x + z) * edge,
			center + (z - x) * edge, WHITE if layer == 0 else TEAL)
	for i in [-1, 0, 1]:
		var tip: Vector3 = origin + Vector3.UP * 0.052 + z * (i - 0.54)
		for side in [-1, 1]:
			var end: Vector3 = tip + x * side * 1.45 + z * 0.56
			_quad(tip, end, end + z * 0.47, tip + z * 0.47, NAVY)

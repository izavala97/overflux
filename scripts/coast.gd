@tool
extends MeshInstance3D

const Race := preload("res://scripts/race.gd")
const PALM := preload("res://models/palm.glb")
const LIGHTHOUSE := preload("res://models/lighthouse.glb")
const BALLOON := preload("res://models/balloon.glb")
const BEACH := [Color("b3fff2"), Color("ffdda1"), Color("ffc67a"), Color("80c96c"), Color("4baf70")]
const CLIFF := [Color("74e5dc"), Color("784b56"), Color("ac5f4d"), Color("ef9260"), Color("81cc68")]
const SIDES := 12

@onready var palms := _batch(PALM)
@onready var towers := _batch(LIGHTHOUSE)
@onready var balloons := _batch(BALLOON)
var ground := SurfaceTool.new()


func _batch(scene: PackedScene) -> MultiMesh:
	var source := scene.instantiate()
	var part: MeshInstance3D = source if source is MeshInstance3D else source.get_child(0)
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = part.mesh
	source.free()
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = instances
	add_child(renderer)
	return instances


func _place(batch: MultiMesh, poses: Array[Transform3D]) -> void:
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])


func build(race: Race) -> void:
	var trees: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var baskets: Array[Transform3D] = []
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.clear()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	ground.set_material(material)
	for i in 24:
		var frame := race.frame_at(race.length * i / 24)
		var side := -1.0 if i % 2 == 0 else 1.0
		var radius := 17.0 + 6.0 * sin(i * 7.7)
		var center := frame.origin + frame.basis.x * side * (radius + 10.0)
		# Do not let islands spill over another section after an editor change.
		var nearest := race.track.get_closest_point(center)
		radius = minf(radius, center.distance_to(nearest) - Race.WIDTH - 1.0)
		if radius < 6:
			continue
		var rocky := i % 3 == 1
		var height := (4.0 + 3.5 * cos(i * 3.8)) if rocky else -0.86
		center.y = height
		_island(i, center, radius, rocky)
		if i % 3 == 0:
			_outcrop(center + frame.basis.x * side * radius * 0.26, radius * 0.24)
		if i in [2, 13]:
			lights.append(Transform3D(Basis.IDENTITY, center))
		else:
			var wind := Basis(Vector3.UP, i * 1.7)
			trees.append(Transform3D(wind.scaled(Vector3.ONE * (1.12 + 0.43 * sin(i * 8.3))), center))
			if i % 3 == 0:
				trees.append(Transform3D(wind.scaled(Vector3.ONE * 0.79), center + wind.x * 3.75))
		if i in [4, 11, 15, 22]:
			baskets.append(Transform3D(Basis.IDENTITY, center + Vector3.UP * (19 + i % 5 * 4)))
	_place(palms, trees)
	_place(towers, lights)
	_place(balloons, baskets)
	if trees.is_empty() and lights.is_empty():
		mesh = null
	else:
		ground.index()
		mesh = ground.commit()
		ground.clear()


func _island(seed_index: int, center: Vector3, radius: float, rocky: bool) -> void:
	var colors := CLIFF if rocky else BEACH
	var heights := [-3.42, -3.32, -2.55, center.y - 0.59, center.y]
	var widths := [1.0, 0.95, 0.87, 0.75 if rocky else 0.65, 0.54]
	var last := PackedVector3Array()
	for layer in heights.size():
		var ring := PackedVector3Array()
		for j in SIDES:
			var angle := TAU * j / SIDES
			var r: float = radius * widths[layer] * (0.91 + 0.088 * cos(j * 17.1 + seed_index))
			ring.append(Vector3(center.x + cos(angle) * r, heights[layer], center.z + sin(angle) * r))
		for j in SIDES:
			if layer > 0:
				var color: Color = colors[layer - 1]
				ground.set_color(color.darkened(0.065 * ((j + seed_index) % 4)))
				for point in [last[j - 1], last[j], ring[j], last[j - 1], ring[j], ring[j - 1]]:
					ground.add_vertex(point)
			if layer == heights.size() - 1:
				ground.set_color(colors[4])
				ground.add_vertex(center)
				ground.add_vertex(ring[j - 1])
				ground.add_vertex(ring[j])
		last = ring


func _outcrop(origin: Vector3, size: float) -> void:
	for rock in 3:
		var scale_factor := size / (1 + 0.58 * rock)
		var center := origin + Vector3(0.82 * rock, 0, sin(rock * 2.0)) * size * 0.56
		var top := center + Vector3(0.25, 1.23, 0.15) * scale_factor
		for i in 6:
			var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6) * scale_factor
			var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 6) * scale_factor
			var low := center + a - Vector3.UP * 0.3
			var high := top + a * 0.47
			var next := top + b * 0.47
			ground.set_color(Color("b66353").lightened(0.055 * i))
			for point in [low, center + b - Vector3.UP * 0.3, next, low, next, high]:
				ground.add_vertex(point)
			ground.set_color(Color("f0ad73"))
			for point in [high, next, top + Vector3.UP * 0.3]:
				ground.add_vertex(point)

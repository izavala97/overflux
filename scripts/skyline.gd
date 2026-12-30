extends Node3D


func _ready() -> void:
	# Preserve the editable tower hierarchy in Godot, but render it as one batch in play.
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/towers.gdshader")
	var box := BoxMesh.new()
	box.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = box
	var parts := find_children("*", "MeshInstance3D", true, false)
	var inverse := global_transform.affine_inverse()
	batch.instance_count = parts.size()
	for i in parts.size():
		var part: MeshInstance3D = parts[i]
		var shape := part.mesh as BoxMesh
		var pose := inverse * part.global_transform
		pose.basis = pose.basis.scaled_local(shape.size)
		batch.set_instance_transform(i, pose)
		batch.set_instance_color(i, shape.material.albedo_color)
	for tower in get_children():
		tower.queue_free()
	var skyline := MultiMeshInstance3D.new()
	skyline.multimesh = batch
	add_child(skyline)

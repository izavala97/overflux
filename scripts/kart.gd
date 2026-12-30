extends Node3D

const RADIUS := 0.42
const LEFT := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)

@onready var rig: Node3D = $Rig
@onready var wheels := [$FrontLeft, $FrontRight, $RearLeft, $RearRight]
@onready var turbo: Node3D = $Turbo
var spin := 0.0


func drive(speed: float, turn: float, boost: float, dt: float) -> void:
	spin = fmod(spin - speed * dt / RADIUS, TAU)
	var roll := Basis(Vector3.RIGHT, spin)
	var steering := Basis(Vector3.UP, -turn * 0.65)
	for i in wheels.size():
		var axle := steering * roll if i < 2 else roll
		wheels[i].basis = axle * LEFT if i % 2 == 0 else axle
	rig.rotation.z = turn * minf(speed * 0.003, 0.09)
	turbo.visible = boost > 0
	if turbo.visible:
		turbo.scale.z = minf(1.0, boost * 6.0) * (1.0 + 0.15 * sin(8 * spin))

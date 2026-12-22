class_name DetectiveModel
extends Node3D
## Moves the detective's limbs to match how fast they are walking.

const RUN_SPEED := 6.5

var _phase := 0.0
var _pace := 0.0
var _idle_time := 0.0

@onready var _body: Node3D = $Body
@onready var _head: Node3D = $Body/Head
@onready var _legs: Array[Node3D] = [$Body/LeftLeg, $Body/RightLeg]
@onready var _shins: Array[Node3D] = [$Body/LeftLeg/Shin, $Body/RightLeg/Shin]
@onready var _arms: Array[Node3D] = [$Body/LeftArm, $Body/RightArm]
@onready var _forearms: Array[Node3D] = [$Body/LeftArm/Forearm, $Body/RightArm/Forearm]
@onready var _coat: ShaderMaterial = ($Body/Coat as MeshInstance3D).mesh.surface_get_material(0)
@onready var _hip_height := _body.position.y


func animate(speed: float, delta: float) -> void:
	_pace = move_toward(_pace, clampf(speed / RUN_SPEED, 0.0, 1.0), delta * 4.0)
	_idle_time += delta
	# Longer steps when running, so the feet keep up with the ground.
	var step_length := lerpf(1.15, 2.6, _pace)
	_phase = wrapf(_phase + speed / step_length * TAU * delta, 0.0, TAU)

	var moving := smoothstep(0.0, 0.25, _pace)
	var swing := moving * lerpf(0.38, 0.85, _pace)
	for side in 2:
		var angle := _phase + PI * side
		_legs[side].rotation.x = sin(angle) * swing
		# The knee folds while its leg travels forward.
		_shins[side].rotation.x = -moving * (0.08 + maxf(0.0, cos(angle)) * lerpf(0.4, 1.5, _pace))
		_arms[side].rotation.x = -sin(angle) * swing * 0.75
		_arms[side].rotation.z = (0.1 if side == 1 else -0.1)
		_forearms[side].rotation.x = lerpf(0.12, 1.25, _pace * _pace)
	var bounce := absf(cos(_phase)) * moving * lerpf(0.02, 0.06, _pace)
	_body.position.y = _hip_height - moving * lerpf(0.03, 0.07, _pace) + bounce
	_body.rotation.x = -0.16 * _pace
	_body.rotation.y = sin(_phase) * 0.06 * moving
	_head.rotation.x = 0.1 * _pace + sin(_idle_time * 1.6) * 0.012
	_head.rotation.y = sin(_idle_time * 0.5) * 0.12 * (1.0 - moving)
	_coat.set_shader_parameter("stride", sin(_phase) * -swing * 0.75)
	_coat.set_shader_parameter("flap", _pace * 0.28)

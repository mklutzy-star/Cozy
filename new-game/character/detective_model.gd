class_name DetectiveModel
extends Node3D
## Moves the detective's limbs to match how fast they are walking.

const RUN_SPEED := 6.5

## How the arms are held: [right arm forward, right arm out, right elbow,
## left arm forward, left arm out, left elbow], in radians.
const STANCES := {
	"carry": [0.25, 0.12, 1.1],
	"hang": [0.1, 0.42, 0.12],
	"pour": [0.95, 0.1, 0.45],
	"write": [0.75, -0.3, 1.15, 0.7, 0.25, 1.05],
	"spell": [0.35, 0.2, 1.25],
	"cast": [1.35, 0.14, 0.12],
}

## "" walks freely. Anything else holds the arms as listed above.
var stance := ""
## Where carried things go. They hang from the palms.
var right_hand := Node3D.new()
var left_hand := Node3D.new()
## Tips what the right hand holds forward, to pour.
var tilt := 0.0
## Moves the writing hand over the sheet, from -1 to 1 each way.
var pen := Vector2.ZERO

var _held_arms: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _hold := [0.0, 0.0]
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


func _ready() -> void:
	for side in 2:
		var hand: Node3D = [left_hand, right_hand][side]
		hand.position = Vector3(0, -0.27, -0.012)
		_forearms[side].add_child(hand)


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
	_hold_arms(delta)


func _hold_arms(delta: float) -> void:
	var pose: Array = STANCES.get(stance, [])
	for side in 2:
		var first := 3 if side == 0 else 0
		var used := pose.size() > first
		_hold[side] = move_toward(_hold[side], 1.0 if used else 0.0, delta * 5.0)
		for n in 3:
			if used:
				_held_arms[first + n] = lerpf(_held_arms[first + n], pose[first + n], minf(delta * 9.0, 1.0) if _hold[side] > 0.3 else 1.0)
		var weight := smoothstep(0.0, 1.0, _hold[side])
		var writing := pen if stance == "write" and side == 1 else Vector2.ZERO
		_arms[side].rotation.x = lerpf(_arms[side].rotation.x, _held_arms[first] - writing.y * 0.12, weight)
		_arms[side].rotation.z = lerpf(_arms[side].rotation.z, _held_arms[first + 1] * (1.0 if side == 1 else -1.0) + writing.x * 0.14, weight)
		_forearms[side].rotation.x = lerpf(_forearms[side].rotation.x, _held_arms[first + 2], weight)
	# Whatever the arm does, a carried thing hangs upright.
	right_hand.global_basis = global_basis.orthonormalized() * Basis(Vector3.RIGHT, -tilt)

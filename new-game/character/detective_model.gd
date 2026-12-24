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
	# The open book is in the left hand, and the right one is free.
	"read": [null, null, null, 0.56, 0.12, 0.95],
}
const THIGH := 0.38
const SHIN := 0.42

## "" walks freely. Anything else holds the arms as listed above.
var stance := ""
## True while nothing is under their feet.
var flies := false
## Where carried things go. They hang from the palms.
var right_hand := Node3D.new()
var left_hand := Node3D.new()
## How fast the arms move to a new stance.
var haste := 9.0
## Tips what the right hand holds forward, to pour.
var tilt := 0.0

var _held_arms: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _hold := [0.0, 0.0]
var _phase := 0.0
var _pace := 0.0
var _idle_time := 0.0
var _air := 0.0
## How far the coat's hem follows the legs.
var _stride := 0.0

@onready var _body: Node3D = $Body
@onready var _head: Node3D = $Body/Head
@onready var _legs: Array[Node3D] = [$Body/LeftLeg, $Body/RightLeg]
@onready var _shins: Array[Node3D] = [$Body/LeftLeg/Shin, $Body/RightLeg/Shin]
@onready var _arms: Array[Node3D] = [$Body/LeftArm, $Body/RightArm]
@onready var _forearms: Array[Node3D] = [$Body/LeftArm/Forearm, $Body/RightArm/Forearm]
@onready var _feet: Array[Node3D] = [$Body/LeftLeg/Shin/Foot, $Body/RightLeg/Shin/Foot]
@onready var _hands: Array[Node3D] = [$Body/LeftArm/Forearm/Hand, $Body/RightArm/Forearm/Hand]
@onready var _coat: ShaderMaterial = ($Body/Coat as MeshInstance3D).mesh.surface_get_material(0)
@onready var _hip_height := _body.position.y


func _ready() -> void:
	for side in 2:
		var palm: Node3D = [left_hand, right_hand][side]
		palm.position = Vector3(0, -0.27, -0.012)
		_forearms[side].add_child(palm)


## Rests on a seat, a bed or their knees. `high` is the top of the seat.
func settle_down(pose: String, high: float, delta: float) -> void:
	_idle_time += delta
	_pace = 0.0
	var hips := _hip_height
	var thigh := 0.0
	var knee := 0.0
	if pose == "sit":
		hips = high + 0.1
		# The knees bend as far as they must for the feet to reach the floor.
		thigh = acos(clampf((hips - 0.02 - SHIN) / THIGH, 0.0, 1.0))
		knee = -thigh
	elif pose == "kneel":
		hips = high + THIGH + 0.08
		knee = -PI / 2.0
	_body.position.y = hips
	_body.rotation = Vector3(-0.12 if pose == "kneel" else 0.0, 0, 0)
	_head.rotation = Vector3(-0.3 if pose == "kneel" else sin(_idle_time * 1.6) * 0.012, 0.0 if pose == "lie" else sin(_idle_time * 0.5) * 0.15, 0)
	for side in 2:
		_legs[side].rotation = Vector3(thigh, 0, 0)
		_shins[side].rotation.x = knee
		var out := 0.1 if side == 1 else -0.1
		_arms[side].rotation = Vector3({"sit": 0.55, "kneel": 0.95, "lie": 0.1}[pose], 0, -out * 1.6 if pose == "kneel" else out)
		_forearms[side].rotation.x = {"sit": 0.7, "kneel": 1.2, "lie": 0.15}[pose]
	_coat.set_shader_parameter("stride", 0.0)
	_coat.set_shader_parameter("flap", 0.0)
	# Sitting down leaves the hands free to carry something.
	_hold_arms(delta)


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
	_stride = sin(_phase) * -swing * 0.75
	_coat.set_shader_parameter("stride", _stride)
	_coat.set_shader_parameter("flap", _pace * 0.28)
	_leave_the_ground(delta)
	_hold_arms(delta)


## In the air one knee comes up, the other leg trails, and the arms go out for balance.
func _leave_the_ground(delta: float) -> void:
	_air = move_toward(_air, 1.0 if flies else 0.0, delta * 9.0)
	if _air == 0.0:
		return
	var share := smoothstep(0.0, 1.0, _air)
	for side in 2:
		var first := side == 1
		_legs[side].rotation.x = lerpf(_legs[side].rotation.x, 0.95 if first else -0.22, share)
		_shins[side].rotation.x = lerpf(_shins[side].rotation.x, -1.25 if first else -0.6, share)
		var out := 0.85 + 0.12 * sin(_idle_time * 8.0 + side * 2.0)
		_arms[side].rotation.z = lerpf(_arms[side].rotation.z, out if first else -out, share)
		_arms[side].rotation.x = lerpf(_arms[side].rotation.x, 0.3, share)
		_forearms[side].rotation.x = lerpf(_forearms[side].rotation.x, 0.45, share)
	_body.rotation.x = lerpf(_body.rotation.x, -0.1, share)
	_coat.set_shader_parameter("flap", maxf(_pace * 0.28, 0.34 * share))


func _hold_arms(delta: float) -> void:
	for side in 2:
		var pose: Array = STANCES.get(stance, [])
		var first := 3 if side == 0 else 0
		var used: bool = pose.size() > first and pose[first] != null
		_hold[side] = move_toward(_hold[side], 1.0 if used else 0.0, delta * haste * 0.55)
		for n in 3:
			if used:
				_held_arms[first + n] = lerpf(_held_arms[first + n], pose[first + n], minf(delta * haste, 1.0) if _hold[side] > 0.3 else 1.0)
		var weight := smoothstep(0.0, 1.0, _hold[side])
		_arms[side].rotation.x = lerpf(_arms[side].rotation.x, _held_arms[first], weight)
		_arms[side].rotation.z = lerpf(_arms[side].rotation.z, _held_arms[first + 1] * (1.0 if side == 1 else -1.0), weight)
		_forearms[side].rotation.x = lerpf(_forearms[side].rotation.x, _held_arms[first + 2], weight)
	# Whatever the arms do, a carried thing hangs upright.
	left_hand.global_basis = global_basis.orthonormalized()
	right_hand.global_basis = left_hand.global_basis * Basis(Vector3.RIGHT, -tilt)


# --- For the weapon in their hands, see Bearing. 0 is the left side, and 1 the right. ------

func body() -> Node3D:
	return _body


func head() -> Node3D:
	return _head


func arm(side: int) -> Node3D:
	return _arms[side]


func forearm(side: int) -> Node3D:
	return _forearms[side]


func hand(side: int) -> Node3D:
	return _hands[side]


func leg(side: int) -> Node3D:
	return _legs[side]


func shin(side: int) -> Node3D:
	return _shins[side]


func foot(side: int) -> Node3D:
	return _feet[side]


func hip_height() -> float:
	return _hip_height


## The hem follows the leg that is forward, and flies out when they turn fast.
func swing_coat(after_leg: float, flying: float, share: float) -> void:
	_coat.set_shader_parameter("stride", lerpf(_stride, after_leg, share))
	_coat.set_shader_parameter("flap", lerpf(_pace * 0.28, flying, share))

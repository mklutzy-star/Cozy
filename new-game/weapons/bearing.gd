class_name Bearing
extends RefCounted
## Stands the detective as a FightPose says and puts their hands on the weapon. The arms and
## legs bend as far as they must, and the feet stay where they are until they have to step.

const ARM := Vector2(0.21, 0.2)
const LEG := Vector2(0.38, 0.31)
## From the wrist to the middle of what the closed right hand holds.
const PALM := Vector3(-0.02, -0.066, -0.004)
## How far a handle can tip over in the hand, away from the forearm and in line with it, and
## how far the hand can turn round it, in radians.
const TIPS := Vector2(-0.35, 1.05)
const TURNS := 0.7
## From a thumb on top of a handle to fingers that hang down, as the hand is modelled.
const HANGING := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
## The ankle is this high, and the ball of the foot this far ahead of it.
const ANKLE := 0.09
const BALL := 0.1
const STRAIGHT := 0.685
## A foot steps once it is this far from where it should be, or turned this far, in radians.
const SLACK := 0.09
const TWISTED := 0.6

var pose := FightPose.new()
## How much of the arms goes to the weapon, and how much of the body and the legs. While
## they walk about with it, the legs are free.
var armed := 0.0
var braced := 0.0
## The weapon is in the left hand.
var lefty := false
## The hand can turn it round, so that the blade comes out at the bottom.
var flips := false
## How each hand holds it: up is where the thumb is, and back is away from the knuckles.
var grasps: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
## How far up they look, in radians.
var gaze := 0.0
## They have nothing under their feet.
var aloft := false
## Where the weapon hangs.
var place := Node3D.new()
## How far each hand is from where it should be. More than a little would show.
var short := Vector2.ZERO

var _model: DetectiveModel
var _body: Node3D
## How the hand turned out that _arm_to last found an arm for.
var _hand := Basis.IDENTITY
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _toes := Vector2.ZERO
## Where each foot steps from, how far it has got, and how far it has to go.
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _toes_from := Vector2.ZERO
var _steps := Vector2.ONE
var _far := Vector2.ZERO
var _standing := false
var _was_at := Vector3.ZERO
var _was_aloft := false
var _last_twist := 0.0
var _spin := 0.0


func _init(model: DetectiveModel) -> void:
	_model = model
	_body = model.body()
	_body.add_child(place)


## Call it once the model has moved for this frame. `pace` is how much of the way of walking
## is in the arms: they swing with it.
func bear(delta: float, sway: float) -> void:
	if armed <= 0.0:
		_standing = false
		_show_fists(false, false)
		return
	var sink := _stand(delta) if braced > 0.0 else 0.0
	var bow := Basis(Vector3.RIGHT, -deg_to_rad(pose.body.y)) * Basis(Vector3.BACK, -deg_to_rad(pose.body.z))
	var posed := Transform3D(bow * Basis(Vector3.UP, deg_to_rad(pose.body.x)), Vector3(0, _model.hip_height() - pose.body.w - sink, 0))
	_body.transform = _body.transform.interpolate_with(posed, braced)
	if braced > 0.0:
		_bend_legs()
		_look_ahead(delta)
	# What the hips go down, the arms go down as well.
	var lower := posed.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3.DOWN * sink)
	var handle := lower * Transform3D(Basis(pose.turn), pose.at)
	var first := 0 if lefty else 1
	# While they walk, the arm swings with what is in it.
	var shoulder := Transform3D(Basis.IDENTITY, _model.arm(first).position)
	handle = shoulder * Transform3D(Basis(Vector3.RIGHT, sway), Vector3.ZERO) * shoulder.affine_inverse() * handle
	var turned_round := Basis(Vector3.BACK, PI * pose.works.x) if flips else Basis.IDENTITY
	var limb := _arm_to(first, handle, turned_round * grasps[0], pose.elbows.x)
	short[first] = _missed(first, handle, limb)
	_pose_arm(first, limb, _hand, armed)
	# The weapon goes wherever the hand has got to.
	handle = _in_body(first) * Transform3D(_hand.inverse() * handle.basis, _palm(first))
	place.transform = handle * Transform3D(Basis.IDENTITY, -pose.by)
	var second := 1 - first
	var much := armed * maxf(braced, pose.both)
	if much > 0.0:
		_reach_too(second, handle * Transform3D(Basis.IDENTITY, pose.on), lower * pose.off, much)
	_show_fists(armed > 0.5 if lefty else much > 0.5, much > 0.5 if lefty else armed > 0.5)


## Where the second hand holds something, seen from the weapon.
func other_hand() -> Vector3:
	var side := 1 if lefty else 0
	return place.transform.affine_inverse() * (_in_body(side) * _palm(side))


## The other hand is somewhere between the weapon and where it is when it is free.
func _reach_too(side: int, handle: Transform3D, free: Vector3, share: float) -> void:
	var limb := _arm_to(side, handle, grasps[1], pose.elbows.y)
	var hand := _hand
	short[side] = _missed(side, handle, limb) if pose.both >= 1.0 else 0.0
	if pose.both < 1.0:
		var wrist := free.lerp(handle.origin - hand * _palm(side), pose.both)
		limb = Limbs.reach(_model.arm(side).position, wrist, ARM, _elbow(side, pose.elbows.y))
		hand = limb.second().slerp(hand.orthonormalized(), pose.both)
	_pose_arm(side, limb, hand, share)


## How far a hand is from what it should hold, because the arm is too short.
func _missed(side: int, handle: Transform3D, limb: Limbs) -> float:
	return (handle.origin - _hand * _palm(side)).distance_to(limb.end)


## Bends the arm so that its hand is round a handle, and turns that hand as little as the
## handle allows.
func _arm_to(side: int, handle: Transform3D, grasp: Basis, elbow: float) -> Limbs:
	var shoulder := _model.arm(side).position
	var held := handle.basis * grasp
	var wrist := handle.origin.move_toward(shoulder, 0.07)
	var limb: Limbs
	for tries in 4:
		limb = Limbs.reach(shoulder, wrist, ARM, _elbow(side, elbow))
		var fore := (limb.end - limb.joint).normalized()
		var flat := fore - held.y * fore.dot(held.y)
		var round_ := clampf((-held.z).signed_angle_to(flat, held.y), -TURNS, TURNS) if flat.length() > 0.05 else 0.0
		var turned := held.rotated(held.y, round_)
		var tip := clampf(atan2(fore.dot(turned.y), fore.dot(-turned.z)), TIPS.x, TIPS.y)
		_hand = turned * Basis(Vector3.RIGHT, tip) * HANGING
		wrist = handle.origin - _hand * _palm(side)
	limb = Limbs.reach(shoulder, wrist, ARM, _elbow(side, elbow))
	return limb


func _pose_arm(side: int, limb: Limbs, hand: Basis, share: float) -> void:
	var upper := _model.arm(side)
	var fore := _model.forearm(side)
	upper.basis = upper.basis.orthonormalized().slerp(limb.first, share)
	fore.basis = fore.basis.orthonormalized().slerp(Basis(Vector3.RIGHT, limb.bent), share)
	_model.hand(side).basis = Basis.IDENTITY.slerp((limb.second().inverse() * hand).orthonormalized(), share)


## Which way an elbow goes: down and a little out, or up and out.
func _elbow(side: int, high: float) -> Vector3:
	var out := 1.0 if side == 1 else -1.0
	return Vector3(0.45 * out, -1.0, 0.3).lerp(Vector3(0.9 * out, 0.35, 0.5), high)


func _palm(side: int) -> Vector3:
	return Vector3(PALM.x if side == 1 else -PALM.x, PALM.y, PALM.z)


## A hand, seen from the body.
func _in_body(side: int) -> Transform3D:
	return _model.arm(side).transform * _model.forearm(side).transform * _model.hand(side).transform


func _show_fists(of_left: bool, of_right: bool) -> void:
	for side in 2:
		var shut := of_right if side == 1 else of_left
		(_model.hand(side).get_node("Fist") as Node3D).visible = shut
		(_model.hand(side).get_node("Open") as Node3D).visible = not shut


# --- The feet ------------------------------------------------------------------------

## Moves the feet, and gives how much further the hips have to go down for both to reach.
func _stand(delta: float) -> float:
	var ground := _model.global_transform.orthonormalized()
	var facing := ground.basis.get_euler().y
	for side in 2:
		var wish := pose.left if side == 0 else pose.right
		var want := ground * Vector3(wish.x, 0, wish.y)
		var toes := facing + deg_to_rad(wish.z)
		if not _standing:
			_feet[side] = want
			_toes[side] = toes
			_steps[side] = 1.0
			continue
		if aloft:
			# The feet hang from the hips, a little behind.
			_feet[side] += ground.origin - _was_at
			_feet[side] = _feet[side].lerp(ground * Vector3(wish.x * 0.8, 0.03, wish.y * 0.6 + 0.08), 1.0 - exp(-delta * 16.0))
			_toes[side] = lerp_angle(_toes[side], toes, 1.0 - exp(-delta * 16.0))
			_steps[side] = 1.0
			continue
		if _was_aloft:
			_feet[side].y = want.y
		if _steps[side] >= 1.0:
			var off := _feet[side].distance_to(want)
			var astray := off > SLACK or absf(angle_difference(_toes[side], toes)) > TWISTED
			if not astray or _steps[1 - side] < 0.6 and off < 0.5:
				continue
			_from[side] = _feet[side]
			_toes_from[side] = _toes[side]
			_steps[side] = 0.0
			_far[side] = off
		_steps[side] = minf(_steps[side] + delta / lerpf(0.2, 0.11, clampf(_far[side] / 0.5, 0.0, 1.0)), 1.0)
		var share := smoothstep(0.0, 1.0, _steps[side])
		_feet[side] = _from[side].lerp(want, share)
		_feet[side].y += sin(PI * _steps[side]) * clampf(_far[side] * 0.3, 0.03, 0.12)
		_toes[side] = lerp_angle(_toes_from[side], toes, share)
	_standing = true
	_was_aloft = aloft
	_was_at = ground.origin
	var sink := 0.0
	while sink < 0.08 and (_heel_up(0, sink) > 1.0 or _heel_up(1, sink) > 1.0):
		sink += 0.01
	# Too fast for a step: the foot that is left behind drags its toes.
	for side in 2:
		var under := _hip(side, sink)
		for tries in 40:
			if _heel_up(side, sink) <= 1.0:
				break
			_feet[side] = _feet[side].move_toward(Vector3(under.x, _feet[side].y, under.z), 0.03)
	return sink


func _hip(side: int, sink: float) -> Vector3:
	return _model.global_transform * Vector3(-0.06 if side == 0 else 0.06, _model.hip_height() - 0.02 - pose.body.w - sink, 0)


## How far a heel has to come up for its leg to reach, in radians. More than 1 is too far.
func _heel_up(side: int, sink: float) -> float:
	var hip := _hip(side, sink)
	var up := 0.0
	while up <= 1.0 and hip.distance_to(_ankle(side, up)) > STRAIGHT:
		up += 0.05
	return up


func _ankle(side: int, heel: float) -> Vector3:
	var turned := Basis(Vector3.UP, _toes[side])
	return _feet[side] + turned * (Vector3(0, 0, -BALL) + Basis(Vector3.RIGHT, -heel) * Vector3(0, ANKLE, BALL))


func _bend_legs() -> void:
	var to_body := _body.global_transform.affine_inverse()
	var spread := Vector2.ZERO
	for side in 2:
		var leg := _model.leg(side)
		var hip := _body.global_transform * leg.position
		var heel := 0.0
		while heel < 1.0 and hip.distance_to(_ankle(side, heel)) > STRAIGHT:
			heel += 0.05
		var foot := Basis(Vector3.UP, _toes[side]) * Basis(Vector3.RIGHT, -heel)
		var knee := Basis(Vector3.UP, _toes[side]) * Vector3.FORWARD
		var limb := Limbs.reach(leg.position, to_body * _ankle(side, heel), LEG, to_body.basis * knee, -1.0)
		leg.basis = leg.basis.orthonormalized().slerp(limb.first, braced)
		var shin := _model.shin(side)
		shin.basis = shin.basis.orthonormalized().slerp(Basis(Vector3.RIGHT, limb.bent), braced)
		_model.foot(side).basis = Basis.IDENTITY.slerp((limb.second().inverse() * to_body.basis * foot).orthonormalized(), braced)
		var way := limb.end - leg.position
		spread[side] = atan2(-way.z, -way.y)
	_model.swing_coat((spread.y - spread.x) * 0.5, _spin, braced)


func _look_ahead(delta: float) -> void:
	var twist := deg_to_rad(pose.body.x)
	_spin = lerpf(_spin, clampf(absf(twist - _last_twist) / maxf(delta, 0.001) * 0.035, 0.0, 0.4), minf(delta * 14.0, 1.0))
	_last_twist = twist
	var ahead := _body.basis.orthonormalized().inverse() * Basis(Vector3.RIGHT, gaze)
	var turned := Basis.IDENTITY.slerp(ahead.orthonormalized(), 0.85)
	_model.head().basis = _model.head().basis.orthonormalized().slerp(turned, braced)

class_name Aim
extends RefCounted
## Where the crosshair points: a line from the camera through the middle of the
## screen, and the thing closest to it. A little to the side still counts,
## because a thumb on glass is not exact.

## Leaves are too small to aim a spell at. One on the ground takes them in.
const TOO_SMALL: Array[String] = ["leaf"]
## How far off the crosshair a thing can be, in radians: about 5 degrees.
const CONE := 0.09
## And a spell of theirs that stands or hangs somewhere, for each metre that it is away.
const BESIDE := 0.03
const FAR := 30.0

var eye: Vector3
var way: Vector3
var feet: Vector3
## The first solid surface under the crosshair, or empty air at FAR metres.
var point: Vector3
## What the ray hit: {position, normal, collider}, or empty.
var hit: Dictionary


static func from(player: Player) -> Aim:
	var aim := Aim.new()
	var camera := player.camera()
	aim.eye = camera.get_camera_transform().origin
	aim.way = -camera.global_basis.z.normalized()
	aim.feet = player.global_position
	# Start level with the detective, so nothing between them and the camera counts.
	var start := aim.eye + aim.way * maxf((aim._chest() - aim.eye).dot(aim.way), 0.0)
	aim.hit = Matter.current.ray(start, start + aim.way * FAR, Matter.GROUND | Matter.BIG)
	aim.point = aim.hit.position if aim.hit else start + aim.way * FAR
	return aim


## The thing nearest the crosshair that fits and is this close to the detective.
func pick(reach: float, fits: Callable, cone := CONE) -> Thing:
	var best: Thing = null
	var least := INF
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or not fits.call(thing):
			continue
		var middle := thing.middle()
		if away(middle) > reach or absf(middle.y - _chest().y) > maxf(reach, 2.0):
			continue
		var to := middle - eye
		var off := to.angle_to(way)
		if off < least and off < cone + atan(thing.half_size() * 0.6 / to.length()) and _is_clear(middle):
			least = off
			best = thing
	return best


## The ball of an earlier spell that the crosshair is on, if there is one this close. What is
## solid stops the crosshair by itself.
func ball(reach: float) -> SpellBall:
	var best: SpellBall = null
	var nearest := (_chest() - eye).dot(way)
	var least := eye.distance_to(point)
	for one in SpellBall.all:
		if not one.is_there() or one.group.how in ["hand", "round"] or one.group.circles is Player:
			continue
		var to := one.global_position - eye
		var along := to.dot(way)
		var off := away(one.global_position)
		if along > nearest and along < least and off < reach and off > one.radius + 0.3 and (to - way * along).length() < one.radius * 1.2 + along * BESIDE:
			least = along
			best = one
	return best


## Distance from the detective, on the level.
func away(place: Vector3) -> float:
	return Vector2(place.x - feet.x, place.z - feet.z).length()


func _chest() -> Vector3:
	return feet + Vector3.UP * 1.2


func _is_clear(spot_there: Vector3) -> bool:
	return Matter.current.ray(_chest(), spot_there, Matter.GROUND).is_empty()

class_name Aim
extends RefCounted
## Where the crosshair points: a line from the camera through the middle of the
## screen, and the thing closest to it. A little to the side still counts,
## because a thumb on glass is not exact.

## How far off the crosshair a thing can be, in radians: about 5 degrees.
const CONE := 0.09
const FAR := 30.0

var eye: Vector3
var way: Vector3
var feet: Vector3
## The first solid surface under the crosshair, or empty air at FAR metres.
var point: Vector3
## What the ray hit: {position, normal, collider}, or empty.
var hit: Dictionary
## The cloud that hangs before all of that, and where the crosshair is on it. Null if none does.
var cloud: Cloud
var cloud_at := Vector3.INF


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
	var before := Cloud.in_the_way(start, aim.point)
	if before:
		aim.cloud = before.cloud
		aim.cloud_at = before.at
	return aim


## Where the crosshair meets the top of open water, with nothing solid before it. INF if it
## doesn't: `point` is what lies under the water then.
func on_water() -> Vector3:
	var top := Matter.current.water_top(point)
	if point.y >= top or way.y > -0.001:
		return Vector3.INF
	var at := eye + way * ((top - eye.y) / way.y)
	return at if is_equal_approx(Matter.current.water_top(at), top) else Vector3.INF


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


## Distance from the detective, on the level.
func away(place: Vector3) -> float:
	return Vector2(place.x - feet.x, place.z - feet.z).length()


func _chest() -> Vector3:
	return feet + Vector3.UP * 1.2


func _is_clear(spot_there: Vector3) -> bool:
	return Matter.current.ray(_chest(), spot_there, Matter.GROUND).is_empty()

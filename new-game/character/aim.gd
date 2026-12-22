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

## Nobody is taking this aim, so it can only pick the thing it was made for.
var _made_up := false
var _only: Thing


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


## An aim that nobody takes, for a spell that goes off somewhere else: at this
## place, as if from over there. The bodies in `past` are not in the way.
static func at(place: Vector3, over_there: Vector3, thing: Thing = null, past: Array[RID] = []) -> Aim:
	var aim := Aim.new()
	aim._made_up = true
	aim._only = thing
	aim.feet = over_there
	aim.eye = aim._chest()
	aim.way = aim.eye.direction_to(place)
	aim.hit = Matter.current.ray(aim.eye, place + aim.way * 0.3, Matter.GROUND | Matter.BIG, past)
	aim.point = aim.hit.position if aim.hit else place
	return aim


## The thing nearest the crosshair that fits and is this close to the detective.
## A spent paper that is rotting away doesn't count.
func pick(reach: float, fits: Callable, cone := CONE) -> Thing:
	if _made_up:
		return _only if _only and fits.call(_only) else null
	var best: Thing = null
	var least := INF
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.facts.has("rotting") or not fits.call(thing):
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


## The spot under the crosshair, brought to within reach and out of any wall.
func spot(reach: float, least := 0.6) -> Vector3:
	var flat := Vector3(point.x - feet.x, 0, point.z - feet.z)
	if flat.length() < least:
		flat = Vector3(way.x, 0, way.z).normalized() * least
	var from_wall := 0.2 if hit and hit.normal.y < 0.5 else 0.0
	var level := flat.normalized() * clampf(flat.length() - from_wall, least, maxf(reach, least))
	var top := feet + level + Vector3.UP * (lerpf(1.2, point.y - feet.y + 1.2, clampf(level.length() / maxf(flat.length(), 0.01), 0.0, 1.0)))
	top.y = clampf(top.y, feet.y + 0.6, feet.y + 4.0)
	var under := Matter.current.ray(top, top + Vector3.DOWN * 30.0, Matter.GROUND)
	return under.position if under else feet + level


func _chest() -> Vector3:
	return feet + Vector3.UP * 1.2


func _is_clear(spot_there: Vector3) -> bool:
	return Matter.current.ray(_chest(), spot_there, Matter.GROUND).is_empty()

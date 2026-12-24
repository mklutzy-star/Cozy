class_name FollowCamera
extends Node3D
## Holds the camera behind the detective, and finds somewhere better for it in
## tight rooms. It looks past beams and posts, looks down from higher up when
## there is no room behind, and as a last resort backs into the wall itself,
## which can't be seen from the inside.

const BALL := 0.18
## Closer than this, it tries from higher up.
const ENOUGH := 1.3
## How much higher it can swing for room, in radians. More than this would put
## the detective off the bottom of the screen.
const LIFTS: Array[float] = [0.0, 0.2, 0.4]
const STEEPEST := -1.45
## How far it can back into a wall. Walls of 0.3 m or more have room for some.
const INTO_WALL: Array[float] = [0.6, 0.4, 0.2]
## Nothing wider than this either side of the middle counts as a beam or a post.
const NARROW := 0.35
const GROW_SPEED := 5.0

## How far back the player wants it.
var zoom := 3.6
## How far to the right it sits, so the crosshair has a clear view.
var shoulder := 0.5

var _lift := 0.0
var _lift_to := 0.0
var _since_look := 0.0
var _distance := 3.6
var _ball := SphereShape3D.new()
var _shake := 0.0
var _was_in_wall := false

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	_ball.radius = BALL


func _physics_process(delta: float) -> void:
	_since_look += delta
	if _since_look > 0.1:
		_since_look = 0.0
		_lift_to = _best_lift()
	_lift = move_toward(_lift, _lift_to, delta * 2.5)
	_distance = minf(_room_behind(_lift), _distance + GROW_SPEED * delta)
	camera.position = Vector3(0, sin(_lift), cos(_lift)) * _distance
	camera.h_offset = minf(camera.h_offset + delta * 2.0, _room_beside())
	# What is behind a wall isn't drawn. From inside a wall that would be the whole room, so there
	# everything is. What is on the screen lies between this step and the one before.
	var in_wall := _is_in_wall(camera.get_camera_transform().origin)
	get_viewport().use_occlusion_culling = not in_wall and not _was_in_wall
	_was_in_wall = in_wall
	_shake = move_toward(_shake, 0.0, delta * 0.25)
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.35
	camera.rotation.z = randf_range(-1.0, 1.0) * _shake * 0.12


## A jolt that dies away. 0.1 is a heavy thud.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## How far the camera is from the detective's shoulders.
func distance() -> float:
	return _distance


## The smallest lift with enough room, or the one with the most.
func _best_lift() -> float:
	var best := 0.0
	var most := -1.0
	for lift in LIFTS:
		if lift > 0.0 and rotation.x - lift < STEEPEST:
			break
		var room := _room_behind(lift)
		# A little stubborn, so that it doesn't bob up and down on the limit.
		if room >= minf(ENOUGH + (0.3 if lift < _lift_to else 0.0), zoom):
			return lift
		var worth := room - lift * 0.2 + (0.3 if lift == _lift_to else 0.0)
		if worth > most:
			most = worth
			best = lift
	return best


func _room_behind(lift: float) -> float:
	var way := global_basis * Vector3(0, sin(lift), cos(lift))
	var from := global_position
	var gone := 0.0
	for passes in 3:
		gone += _cast(from + way * gone, way * (zoom - gone))
		if gone > zoom - 0.01:
			return _up_to_glass(from, way, zoom)
		var past := _past_narrow(from + way * gone, way)
		if past == 0.0 or gone + past > zoom:
			break
		gone += past
	return _up_to_glass(from, way, _into_wall(from, way, gone))


## Windows hold it back, also open ones and the post between two of them, and so do shut doors.
func _up_to_glass(from: Vector3, way: Vector3, gone: float) -> float:
	var aside := way.cross(Vector3.UP).normalized() * BALL
	for side: Vector3 in [Vector3.ZERO, aside, -aside]:
		var pane := _pane(from + side, from + side + way * (gone + BALL))
		if pane:
			gone = maxf(pane.position.distance_to(from + side) - BALL, 0.0)
	return gone


func _cast(from: Vector3, motion: Vector3) -> float:
	var query := _ball_at(from)
	query.motion = motion
	var free := get_world_3d().direct_space_state.cast_motion(query)[0] * motion.length()
	# Fixed window glass is only solid from the outside, so the ball goes out through
	# it. Looking back in finds it.
	for panes in 3:
		var pane := _ray(from + motion.normalized() * free, from)
		if pane.is_empty():
			break
		free = maxf(from.distance_to(pane.position) - BALL, 0.0)
	return free


func _ball_at(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _ball
	query.transform.origin = at
	query.collision_mask = Matter.GROUND
	return query


## How much further on the camera is clear of a beam or post. Zero if what it
## met is wider than that.
func _past_narrow(at: Vector3, way: Vector3) -> float:
	for side: Vector3 in [global_basis.x, global_basis.y]:
		if not _is_open(at, side * NARROW, way) or not _is_open(at, side * -NARROW, way):
			continue
		for past: float in [0.45, 0.6, 0.75]:
			if get_world_3d().direct_space_state.intersect_shape(_ball_at(at + way * past), 1).is_empty():
				return past
	return 0.0


## True if there is a clear view past what is at a spot, this far to one side of it.
func _is_open(at: Vector3, aside: Vector3, way: Vector3) -> bool:
	# Beside a beam there is air. Beside the middle of a ceiling there is only more
	# ceiling, and looking on from there would find the attic.
	var before := at - way * 0.1
	return _is_clear(before, before + aside) and _is_clear(before + aside, at + aside + way * 0.8)


func _into_wall(from: Vector3, way: Vector3, gone: float) -> float:
	var wall := _ray(from + way * gone, from + way * (gone + BALL * 3.0))
	if wall.is_empty() or absf(wall.normal.y) > 0.4:
		return gone
	for more in INTO_WALL:
		var there := gone + more
		if there <= zoom and _ray(from + way * there, from).is_empty() and _sees_only_the_room(from + way * there, from):
			return there
	return gone


## From inside a wall that bends, the edge of the view can slip out past it to
## the far side. Whatever it sees there has to be in sight of the detective too.
## Beside a window it would look through the glass from outside.
func _sees_only_the_room(at: Vector3, detective: Vector3) -> bool:
	at += global_basis.x * shoulder
	# Looking over the shoulder, it can be out on the other side already.
	if _ray(at, detective) or _pane(at, detective):
		return false
	for turn: float in [0.0, -0.4, 0.4, -0.85, 0.85]:
		var way := -global_basis.z.rotated(global_basis.y, turn)
		var seen := _ray(at, at + way * 6.0)
		if seen and absf(turn) < 0.5 and at.distance_to(seen.position) < 0.7:
			return false
		var end: Vector3 = seen.position - way * 0.02 if seen else at + way * 6.0
		# Looking back from there finds the face where the view leaves the wall.
		var way_out := _ray(end, at)
		if way_out and _ray(way_out.position + way * 0.05, detective):
			return false
	return true


## Panels and battlements stand a little out of what is solid, so it needs both.
func _is_in_wall(at: Vector3) -> bool:
	return not _ray(global_position, at).is_empty() or BehindWalls.between(global_position, at)


## How far right the camera can sit without going into a wall.
func _room_beside() -> float:
	var here := camera.global_position
	var there := here + camera.global_basis.x * (shoulder + 0.25)
	var room := shoulder
	for hit: Dictionary in [_ray(here, there), _pane(here, there)]:
		if hit:
			room = minf(room, here.distance_to(hit.position) - 0.25)
	return maxf(room, 0.0)


func _is_clear(one: Vector3, other: Vector3) -> bool:
	return _ray(one, other).is_empty() and _ray(other, one).is_empty()


## Only what can be seen: the backs of walls don't count.
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Matter.GROUND)
	query.hit_back_faces = false
	return get_world_3d().direct_space_state.intersect_ray(query)


func _pane(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Matter.PANES))

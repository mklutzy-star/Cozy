class_name WayThere
extends RefCounted
## Finds the way to a place for something that flies at chest height: through doorways,
## round corners, up stairs and over water. It feels its way over the floor from square
## to square, the likeliest first (this is known as A*), and only a little at a time, so
## that no frame has to wait for it.

const SQUARE := 0.5
const CHEST := 1.1
## The most that the floor can rise from one square to the next, and fall.
const RISES := 0.6
const FALLS := 3.0
## It gives up after this many squares.
const MOST := 2600
## Microseconds in one tick for all of the searches together.
const SPENDS := 1200
## Squares are sorted by how long the way through them looks, in steps this long.
const ROUGHLY := 0.25
## From this near, a clear view of the place is as good as being there.
const SEES := 3.0
## A thing against a wall or on a table can't be touched all over. This near will do.
const LEANS := 0.35

static var _searching := 0

## From where it is now to the place itself, once `is_done`. If there is no way, it leads
## as near as it gets.
var points: Array[Vector3] = []
var is_done := false
var is_whole := false

var _to := Vector3.ZERO
var _wide := 0.2
var _origin := Vector3.ZERO
var _feeler := PhysicsShapeQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
## Squares still to look at, by how long the way through them looks.
var _waiting: Dictionary[int, Array] = {}
var _shortest := 0
## For each square: how long the way to it is, where that comes from, and its floor.
var _cost: Dictionary[Vector3i, float] = {}
var _came: Dictionary[Vector3i, Vector3i] = {}
var _floor: Dictionary[Vector3i, float] = {}
var _seen: Dictionary[Vector3i, bool] = {}
var _nearest := Vector3i.ZERO
var _least := INF


## `wide` is the radius of what has to get through. The bodies in `past` don't stop it.
func _init(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, wide: float, past: Array[RID] = []) -> void:
	_searching += 1
	_space = space
	_to = to
	_origin = from
	_wide = wide
	var ball := SphereShape3D.new()
	ball.radius = wide
	_feeler.shape = ball
	_feeler.collision_mask = Matter.GROUND | Matter.BIG | Matter.BARRIER | Matter.SHELL
	_feeler.exclude = past
	var under := _floor_under(from, FALLS)
	var level := under if under > -INF else from.y - CHEST
	_look_at_later(_square(from, level), _square(from, level), 0.0, level)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not is_done:
		_searching -= 1


## Looks a little further. Call it every tick until `is_done`.
func search() -> void:
	@warning_ignore("integer_division")
	var until := Time.get_ticks_usec() + SPENDS / maxi(_searching, 1)
	for n in MOST:
		if is_done or n > 3 and Time.get_ticks_usec() > until:
			return
		_look_at_one()


## How long the way is, in metres.
func length() -> float:
	var sum := 0.0
	for n in points.size() - 1:
		sum += points[n].distance_to(points[n + 1])
	return sum


## True if it has been somewhere from where that place can be seen. After a search that
## found no way, whatever this doesn't reach can't be reached either.
func reaches(place: Vector3) -> bool:
	for square in _seen:
		var chest := _chest(square)
		if chest.distance_squared_to(place) < SEES * SEES and _is_clear(chest, place - chest.direction_to(place) * 0.2):
			return true
	return false


func _look_at_one() -> void:
	while _waiting.get(_shortest, []).is_empty():
		_waiting.erase(_shortest)
		if _waiting.is_empty() or _seen.size() > MOST:
			_finish(_nearest, false)
			return
		_shortest += 1
	var square: Vector3i = _waiting[_shortest].pop_back()
	if _seen.has(square):
		return
	_seen[square] = true
	var here := _chest(square)
	var away := here.distance_to(_to)
	if away < _least:
		_least = away
		_nearest = square
	if away < SQUARE or away < SEES and _ends_there(here):
		_finish(square, true)
		return
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var there := here + side * SQUARE
		var level := _floor_under(there, FALLS)
		if level == -INF or level > _floor[square] + RISES:
			continue
		var next := _square(there, level)
		var cost := _cost[square] + SQUARE + absf(level - _floor[square])
		if _seen.has(next) or _cost.get(next, INF) <= cost or not _is_free(here, side * SQUARE):
			continue
		_look_at_later(next, square, cost, level)


func _look_at_later(square: Vector3i, from: Vector3i, cost: float, level: float) -> void:
	_cost[square] = cost
	_came[square] = from
	_floor[square] = level
	var looks := maxi(floori((cost + _chest(square).distance_to(_to)) / ROUGHLY), _shortest)
	if not _waiting.has(looks):
		_waiting[looks] = []
		if _waiting.size() == 1:
			_shortest = looks
	_waiting[looks].append(square)


func _finish(last: Vector3i, whole: bool) -> void:
	is_done = true
	is_whole = whole
	_searching -= 1
	var at := last
	while _came.get(at, at) != at:
		points.append(_chest(at))
		at = _came[at]
	points.append(_origin)
	points.reverse()
	if whole:
		points.append(_to)


func _square(at: Vector3, level: float) -> Vector3i:
	return Vector3i(roundi((at.x - _origin.x) / SQUARE), roundi((level - _origin.y) / 1.5), roundi((at.z - _origin.z) / SQUARE))


func _chest(square: Vector3i) -> Vector3:
	return Vector3(_origin.x + square.x * SQUARE, _floor[square] + CHEST, _origin.z + square.z * SQUARE)


## The height of the floor or the water below, or -INF.
func _floor_under(at: Vector3, deep: float) -> float:
	var under := Matter.current.ray(at, at + Vector3.DOWN * (CHEST + deep), Matter.GROUND | Matter.BARRIER)
	var level: float = under.position.y if under else -INF
	if level < 1.0:
		var water := Matter.current.water_top(at)
		if water > -100.0:
			level = maxf(level, water)
	return level


## True if it could fly from here right up to the place, or up to what a lamp there hangs on.
func _ends_there(from: Vector3) -> bool:
	_feeler.transform = Transform3D(Basis.IDENTITY, from)
	_feeler.motion = _to - from
	var gets := _space.cast_motion(_feeler)[0] * from.distance_to(_to)
	return gets > from.distance_to(_to) - _wide - LEANS and _is_clear(from, _to - from.direction_to(_to) * 0.1)


func _is_free(from: Vector3, step: Vector3) -> bool:
	_feeler.transform = Transform3D(Basis.IDENTITY, from)
	_feeler.motion = step
	return _space.cast_motion(_feeler)[1] >= 1.0


func _is_clear(from: Vector3, to: Vector3) -> bool:
	return Matter.current.ray(from, to, Matter.GROUND | Matter.BARRIER).is_empty()

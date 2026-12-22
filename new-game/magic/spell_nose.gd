class_name SpellNose
extends RefCounted
## What Homing gives a ball: a nose for what its elements want. It picks something, finds
## the way there, and says where to fly next.

## Seconds between two sniffs, and between two looks at whether the way is clear.
const SNIFFS := 0.3
const LOOKS := 0.2
## A thrown one has no time to wait. After this long it just goes.
const PATIENCE := 0.5

## Metres before a bend where it can begin to turn.
const AHEAD := 0.4

var ball: SpellBall
## What it is after now. Null while it has nothing.
var wants: Scent
## How many things it still goes to.
var left := 1
## Those that it has been to, and those that it couldn't reach.
var been: Array[Scent] = []

var _way: WayThere
## The last search that found no way: all the places that can be reached from here.
var _shut_in: WayThere
## Which point of the way it flies to now.
var _next := 0
var _is_in_sight := false
var _since_sniff := INF
var _since_look := INF


func _init(of: SpellBall, first: Scent = null) -> void:
	ball = of
	left = maxi(of.group.orders.homing, 1)
	if first:
		_go_after(first)


## Where to fly now, or INF while it has nothing to go for or is still finding the way.
func next(delta: float) -> Vector3:
	if wants and not wants.is_fresh():
		give_up()
	if wants == null:
		_since_sniff += delta
		if _since_sniff < SNIFFS:
			return Vector3.INF
		_since_sniff = 0.0
		var found := smell(Scent.FAR)
		if found == null:
			return Vector3.INF
		_go_after(found)
	_since_look += delta
	if _since_look > LOOKS:
		_since_look = 0.0
		_is_in_sight = _is_clear(wants.at())
		if not _is_in_sight and _way == null:
			if _shut_in and not _shut_in.reaches(wants.at()):
				give_up()
				_since_sniff = 0.0
				return Vector3.INF
			_way = WayThere.new(ball.get_world_3d().direct_space_state, ball.global_position, wants.at(), ball.feels(), ball.passes())
			_next = 1
	if _is_in_sight:
		return wants.at()
	if not _way.is_done:
		_way.search()
		return Vector3.INF
	if not _way.is_whole:
		_shut_in = _way
		give_up()
		return Vector3.INF
	return _along_the_way()


## The nearest thing it wants, and if it can, one that no other ball of this casting is
## after.
func smell(far: float) -> Scent:
	var found := Scent.nearest(ball.ball, ball.global_position, far, been + ball.cast.claimed(), ball.cast.player)
	return found if found else Scent.nearest(ball.ball, ball.global_position, far, been, ball.cast.player)


## True while it still has to find out where to go.
func is_searching() -> bool:
	return wants != null and not _is_in_sight and (_way == null or not _way.is_done)


## All the points from here to what it wants, for a zap.
func path() -> Array[Vector3]:
	if _is_in_sight or _way == null or not _way.is_whole:
		return [ball.global_position, wants.at()]
	return _way.points


## How fast it can go and still take the bends ahead, if it turns this many radians a second.
func keeps_to(turns: float) -> float:
	var fast := INF
	if _is_in_sight or _way == null or not _way.is_whole:
		return fast
	var here := ball.global_position
	var far := AHEAD
	for n in range(_next, mini(_next + 8, _way.points.size() - 1)):
		var corner := _way.points[n]
		far += here.distance_to(corner)
		var bend := (corner - here).angle_to(_way.points[n + 1] - corner)
		fast = minf(fast, turns * far / tan(clampf(bend, 0.05, 2.6) / 2.0))
		here = corner
	return fast


## It has got there. True if there is one more that it goes to.
func arrive() -> bool:
	left -= 1
	give_up()
	return left > 0


## It leaves this one, and doesn't come back to it.
func give_up() -> void:
	if wants:
		been.append(wants)
	wants = null
	_way = null
	_is_in_sight = false
	_since_sniff = INF


func _go_after(scent: Scent) -> void:
	wants = scent
	_way = null
	_since_look = INF


func _along_the_way() -> Vector3:
	var here := ball.global_position
	while _next < _way.points.size() - 1 and here.distance_to(_way.points[_next]) < 0.35:
		_next += 1
	# It cuts corners: one point further on, as soon as nothing is in between.
	if _next < _way.points.size() - 1 and _is_clear(_way.points[_next + 1]):
		_next += 1
	return _way.points[_next]


## True if the whole of it could fly straight there.
func _is_clear(there: Vector3) -> bool:
	var hit := ball.in_the_way(there - ball.global_position)
	return hit.is_empty() or touches(hit)


## True if running into this is as good as getting there: it is the thing itself, or what
## a lamp hangs on. The other side of a thin wall isn't.
func touches(hit: Dictionary) -> bool:
	if wants == null:
		return false
	if hit.collider and hit.collider == wants.thing:
		return true
	var there := wants.at()
	return (hit.position as Vector3).distance_to(there) < ball.radius + WayThere.LEANS and Matter.current.ray(ball.global_position, there + there.direction_to(ball.global_position) * 0.1, Matter.GROUND).is_empty()

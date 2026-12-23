class_name SpellWall
extends AnimatableBody3D
## Balls that can be stood on, as one solid body: a wall, a pillar, a step or a ledge. Out
## of the ground it rises, and lifts whoever stands there. In the air it forms in place.
## With space in it, it weighs nothing: it drifts where they look while they ride on it.

## Metres a second that it rises.
const RISES := 3.6
## Balls wider than this are round to walk on. Smaller ones make a flat top, and so does
## every piece of a wall.
const ROUND := 0.6
## How fast it drifts, how fast it climbs and how fast it sets them down in the end, in
## metres a second.
const DRIFTS := 2.6
const CLIMBS := 1.6
const SETTLES := 2.4
## Seconds that it waits when something is in the way there.
const HANGS := 0.7
## How high it keeps above the ground or the water, and how high it can climb.
const HOVERS := 0.2
const HIGHEST := 14.0
## How the camera is tilted when they look ahead, and how much more or less doesn't count.
const LEVEL := -0.2
const STEADY := 0.12

var cast: PageCast
var group: PageCast.Group
var balls: Array[SpellBall] = []

var _shapes: Dictionary[SpellBall, Array] = {}
## How far it comes up.
var _high := 0.0
var _is_rising := false
var _is_leaving := false
## The detective, while they are where it forms. It lets them out first.
var _inside: Player
## It weighs nothing, and this is where it is going.
var _floats := false
var _going := Vector3.ZERO
## It isn't where it formed any more.
var _has_left := false
## For how many seconds it has been kept from coming down in the end.
var _hung_for := 0.0
## Where water has been told that it can't run.
var _parted := AABB()


func _init(of: PageCast = null, its_group: PageCast.Group = null) -> void:
	cast = of
	group = its_group
	collision_layer = Matter.GROUND
	_floats = of != null and of.plan.ball.can("floating_rock")
	collision_mask = Matter.GROUND | Matter.BIG if _floats else 0
	sync_to_physics = false
	set_meta("passing", true)


## One for a single ball that has stopped in the air or against something.
static func around(ball: SpellBall) -> SpellWall:
	var alone := PageCast.Group.new()
	alone.orders = ball.group.orders
	alone.radius = ball.radius
	alone.cell = Vector3.ONE * ball.radius * 1.9
	var body := SpellWall.new(ball.cast, alone)
	ball.cast.world.add_child(body)
	body.global_transform = Transform3D(ball.global_basis.orthonormalized(), ball.global_position)
	body.reset_physics_interpolation()
	ball.reparent(body)
	body._take(ball)
	body._mind_the_detective()
	body._part_water()
	return body


func _ready() -> void:
	if group.balls.is_empty():
		return
	transform = Transform3D(group.turn, group.middle())
	for n in group.balls.size():
		var ball := group.balls[n]
		ball.wall = self
		add_child(ball)
		ball.position = transform.affine_inverse() * group.spots[n]
		_take(ball)
	_mind_the_detective()
	if group.rises:
		_high = ((group.rows.max() as int) + 1) * group.cell.y + 0.15
		for ball in balls:
			# It comes up whole.
			ball.wait = -SpellBall.FORMS
		var there := position.y
		position.y -= _high
		_is_rising = true
		_move(there, clampf(_high / RISES, 0.45, 2.6)).tween_callback(func() -> void: _is_rising = false)
	reset_physics_interpolation()


func _take(ball: SpellBall) -> void:
	balls.append(ball)
	var those: Array[CollisionShape3D] = []
	for shape: Shape3D in [BoxShape3D.new(), SphereShape3D.new()]:
		var part := CollisionShape3D.new()
		part.shape = shape
		add_child(part)
		those.append(part)
	_shapes[ball] = those
	resize(ball)


## Makes room for a ball of the size that it is now.
func resize(ball: SpellBall) -> void:
	if not _shapes.has(ball):
		return
	var by := ball.radius / group.radius
	var box: CollisionShape3D = _shapes[ball][0]
	var ball_shape: CollisionShape3D = _shapes[ball][1]
	var is_round := ball.radius > ROUND and not ball.is_block()
	ball_shape.position = ball.position
	(ball_shape.shape as SphereShape3D).radius = ball.radius
	ball_shape.disabled = not is_round
	# The top of a big one is as round as it looks, and only its middle is filled in.
	var foot := -group.cell.y * by / 2.0
	var top := ball.radius * 0.6 if is_round else -foot
	var deep := group.cell.z * by if ball.is_block() else ball.radius * (1.2 if is_round else 1.7)
	(box.shape as BoxShape3D).size = Vector3(group.cell.x * by, top - foot, deep)
	box.position = ball.position + Vector3.UP * (top + foot) / 2.0


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	if _inside == null:
		if _floats and not _is_rising and balls:
			_drift(delta)
		return
	var top := top_at(_inside.global_position)
	if top > -INF and group.rises:
		# The physics alone would push them aside.
		if _inside.global_position.y < top + 0.05:
			_inside.global_position.y = top + 0.01
			_inside.velocity.y = 0.0
		if not _is_rising:
			_let_out()
	elif not _is_rising and top < _inside.global_position.y + 0.05:
		_let_out()


# --- A rock that weighs nothing ----------------------------------------------------------

## It goes where they look, for as long as they stand still on it. Once the spell is over
## it sets them down.
func _drift(delta: float) -> void:
	var player := cast.player
	var wanted := Vector3.ZERO
	var has_rider := _has_rider()
	if _is_leaving:
		wanted.y = -SETTLES
	elif group.orders.stays:
		return
	elif has_rider and not (player.busy or player.aiming or player.pointing) and Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back").length() < 0.2:
		var ahead := player.way_of(Vector2.UP)
		var tilt := player.arm().rotation.x - LEVEL
		wanted = ahead * DRIFTS
		wanted.y = clampf(signf(tilt) * maxf(absf(tilt) - STEADY, 0.0) * 3.5, -1.0, 1.0) * CLIMBS
		if not _has_left:
			_has_left = true
			cast.say("The rock floats", "Stand still and it goes where you look. Look up to climb, and walk to get off.")
	var gap := _gap()
	if _is_leaving:
		wanted.y = maxf(wanted.y, -gap * 4.0 - 0.1)
	elif _has_left:
		wanted.y = maxf(wanted.y, clampf((HOVERS - gap) * 4.0, -DRIFTS, DRIFTS))
		if gap > HIGHEST:
			wanted.y = minf(wanted.y, 0.0)
	_going = _going.move_toward(wanted, delta * 4.0)
	var step := _clear_way(_going * delta, has_rider)
	if _is_leaving:
		_hung_for = _hung_for + delta if step.y > -0.0005 else 0.0
		if gap < 0.03 or _hung_for > (0.0 if gap < 0.5 else HANGS):
			_break_up()
			return
	if step.length() < 0.0001:
		return
	global_position += step
	for ball in balls:
		ball.has_moved()
	if global_position.distance_to(_parted.get_center()) > 1.0:
		_part_water()


func _has_rider() -> bool:
	var feet := cast.player.global_position
	return cast.player.is_on_floor() and absf(top_at(feet) - feet.y) < 0.3


## How far its underside is above the ground or the water, here and a little further on.
func _gap() -> float:
	var low := INF
	var out := group.radius
	for ball in balls:
		low = minf(low, ball.position.y - group.cell.y / 2.0)
		out = maxf(out, Vector2(ball.position.x, ball.position.z).length() + group.radius)
	var ahead := Vector3(_going.x, 0, _going.z).limit_length(1.0) * (out + 0.3)
	var most := -INF
	for from: Vector3 in [global_position, global_position + ahead]:
		var ground := Matter.current.ray(from + Vector3.UP * 0.6, from + Vector3.DOWN * 60.0, Matter.GROUND, [get_rid()] as Array[RID])
		most = maxf(most, maxf(ground.position.y if ground else -INF, Matter.current.water_top(from)))
	return global_position.y + low - most


## As much of a step as there is room for, for it and for whoever rides on it. It slides
## along what is in the way.
func _clear_way(step: Vector3, has_rider: bool) -> Vector3:
	for n in 2:
		var hit := move_and_collide(step, true, 0.01)
		if hit == null:
			break
		if n == 1:
			return Vector3.ZERO
		step = step.slide(hit.get_normal())
	if not has_rider or step.length() < 0.0001:
		return step
	var feet := cast.player.global_position
	var past: Array[RID] = [get_rid()]
	for high: float in [0.5, 1.1, 1.6]:
		var from := feet + Vector3.UP * high
		var bump := Matter.current.ray(from, from + step + Vector3(step.x, 0, step.z).normalized() * 0.36, Matter.GROUND | Matter.BIG, past)
		if bump:
			step = step.slide(Vector3(bump.normal.x, 0, bump.normal.z).normalized())
	if step.y > 0.0 and Matter.current.ray(feet + Vector3.UP * 1.5, feet + Vector3.UP * (1.8 + step.y), Matter.GROUND | Matter.BIG, past):
		step.y = 0.0
	return step


func _break_up() -> void:
	for ball in balls.duplicate():
		ball.end(0.4)


# --- What becomes of it ------------------------------------------------------------------

func is_moving() -> bool:
	return _is_rising or _is_leaving


## How high its top is here, or -INF where there is none.
func top_at(place: Vector3) -> float:
	var here := global_transform.affine_inverse() * place
	var top := -INF
	for ball in _shapes:
		var off := Vector2(here.x - ball.position.x, here.z - ball.position.z)
		var high := -INF
		if ball.radius > ROUND and not ball.is_block():
			var out := off.length() / (ball.radius + 0.1)
			if out < 0.95:
				high = ball.radius * sqrt(1.0 - out * out)
		elif absf(off.x) < group.cell.x / 2.0 + 0.12 and absf(off.y) < (group.cell.z / 2.0 if ball.is_block() else ball.radius * 0.85) + 0.12:
			high = group.cell.y / 2.0
		top = maxf(top, global_position.y + ball.position.y + high)
	return top


## The ball that something at this place has hit.
func nearest(place: Vector3) -> SpellBall:
	var best: SpellBall = null
	for ball in balls:
		if best == null or ball.global_position.distance_to(place) < best.global_position.distance_to(place):
			best = ball
	return best


func _mind_the_detective() -> void:
	if top_at(cast.player.global_position) > cast.player.global_position.y - 0.1 and _is_near():
		_inside = cast.player
		add_collision_exception_with(_inside)


## Within reach of where they stand, and not on another floor.
func _is_near() -> bool:
	var least := INF
	for ball in balls:
		least = minf(least, absf(ball.global_position.y - cast.player.global_position.y - 0.8))
	return least < 1.0 + group.radius


func _let_out() -> void:
	remove_collision_exception_with(_inside)
	_inside = null


## One of its balls is gone, and what filled its place.
func lose(ball: SpellBall) -> void:
	for part: CollisionShape3D in _shapes.get(ball, []):
		part.queue_free()
	_shapes.erase(ball)
	balls.erase(ball)
	# Once it is really gone.
	Matter.current.water.recheck.call_deferred(_room_of(ball))
	if balls.is_empty():
		_end()


## The spell is over. It goes back into the ground, or breaks up where it hangs. A rock with
## somebody on it comes down first.
func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	if _floats and _inside == null and _has_rider() and (_has_left or not group.rises):
		return
	if group.rises and not _has_left:
		_move(position.y - _high - 0.2, clampf(_high / RISES * 1.4, 0.7, 3.0)).tween_callback(_end)
	else:
		_break_up()


## The field round it, or round one of its balls, gives back whatever is in it.
func _end() -> void:
	_part_water()
	for part: SpellField in find_children("*", "SpellField", true, false):
		part.reparent(cast.world)
		part.leave()
	queue_free()


func _move(to: float, seconds: float) -> Tween:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_part_water)
	return tween


## Water can't run through where it is now, and can again where it was.
func _part_water() -> void:
	var was := _parted
	_parted = AABB()
	for ball in balls:
		_parted = _parted.merge(_room_of(ball)) if _parted.has_volume() else _room_of(ball)
	for room: AABB in [was, _parted]:
		if room.has_volume():
			Matter.current.water.recheck.call_deferred(room)


func _room_of(ball: SpellBall) -> AABB:
	return AABB(ball.global_position, Vector3.ZERO).grow(maxf(ball.radius, group.cell.x / 2.0))

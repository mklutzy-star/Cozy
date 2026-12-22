class_name SpellWall
extends AnimatableBody3D
## Balls that can be stood on, as one solid body: a wall, a pillar, a step or a ledge. Out
## of the ground it rises, and lifts whoever stands there. In the air it forms in place.

## Metres a second that it rises.
const RISES := 3.6
## Balls wider than this are round to walk on. Smaller ones make a flat top.
const ROUND := 0.6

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


func _init(of: PageCast = null, its_group: PageCast.Group = null, its_balls: Array[SpellBall] = []) -> void:
	cast = of
	group = its_group
	balls = its_balls
	collision_layer = Matter.GROUND
	collision_mask = 0
	sync_to_physics = false


## One for a single ball that has stopped in the air or against something.
static func around(ball: SpellBall) -> SpellWall:
	var alone := PageCast.Group.new()
	alone.orders = ball.group.orders
	alone.radius = ball.radius
	alone.turn = ball.global_basis.orthonormalized()
	alone.cell = Vector3.ONE * ball.radius * 1.9
	alone.spots.append(ball.global_position)
	alone.rows.append(0)
	var body := SpellWall.new(ball.cast, alone)
	ball.cast.world.add_child(body)
	body.global_transform = ball.global_transform
	body.reset_physics_interpolation()
	ball.reparent(body)
	body.balls.append(ball)
	body._add_shapes(ball)
	body._mind_the_detective()
	return body


func _ready() -> void:
	if balls.is_empty():
		return
	transform = Transform3D(group.turn, group.middle())
	for n in balls.size():
		balls[n].wall = self
		add_child(balls[n])
		balls[n].position = transform.affine_inverse() * group.spots[n]
		_add_shapes(balls[n])
	_mind_the_detective()
	if group.on_ground:
		_high = ((group.rows.max() as int) + 1) * group.cell.y + 0.15
		for ball in balls:
			# It comes up whole.
			ball.wait = -SpellBall.FORMS
		var there := position.y
		position.y -= _high
		_is_rising = true
		_move(there, clampf(_high / RISES, 0.45, 2.6)).tween_callback(func() -> void: _is_rising = false)
	reset_physics_interpolation()


func _add_shapes(ball: SpellBall) -> void:
	var those: Array[CollisionShape3D] = []
	var box := BoxShape3D.new()
	box.size = Vector3(group.cell.x, group.cell.y, group.radius * 1.7)
	var at := ball.position
	if group.radius > ROUND:
		# Its top is as round as it looks, and only its middle is filled in.
		var ball_shape := SphereShape3D.new()
		ball_shape.radius = group.radius
		those.append(_shape(ball_shape, at))
		var top := group.radius * 0.6
		var foot := -group.cell.y / 2.0
		box.size = Vector3(group.cell.x, top - foot, group.radius * 1.2)
		at.y += (top + foot) / 2.0
	those.append(_shape(box, at))
	_shapes[ball] = those


func _shape(shape: Shape3D, at: Vector3) -> CollisionShape3D:
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = at
	add_child(part)
	return part


func _physics_process(_delta: float) -> void:
	if _inside == null:
		return
	var top := top_at(_inside.global_position)
	if top > -INF and group.on_ground:
		# The physics alone would push them aside.
		if _inside.global_position.y < top + 0.05:
			_inside.global_position.y = top + 0.01
			_inside.velocity.y = 0.0
		if not _is_rising:
			_let_out()
	elif not _is_rising and top < _inside.global_position.y + 0.05:
		_let_out()


## How high its top is here, or -INF where there is none.
func top_at(place: Vector3) -> float:
	var here := global_transform.affine_inverse() * place
	var top := -INF
	for ball in _shapes:
		var off := Vector2(here.x - ball.position.x, here.z - ball.position.z)
		var high := -INF
		if group.radius > ROUND:
			var out := off.length() / (group.radius + 0.1)
			if out < 0.95:
				high = group.radius * sqrt(1.0 - out * out)
		elif absf(off.x) < group.cell.x / 2.0 + 0.12 and absf(off.y) < group.radius * 0.85 + 0.12:
			high = group.cell.y / 2.0
		top = maxf(top, global_position.y + ball.position.y + high)
	return top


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
	if balls.is_empty():
		queue_free()


## The spell is over. It goes back into the ground, or breaks up where it hangs.
func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	if group.on_ground:
		_move(position.y - _high - 0.2, clampf(_high / RISES * 1.4, 0.7, 3.0)).tween_callback(queue_free)
	else:
		for ball in balls.duplicate():
			ball.end(0.4)


func _move(to: float, seconds: float) -> Tween:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void: Matter.current.water.recheck())
	return tween

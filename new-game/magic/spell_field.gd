class_name SpellField
extends Ward
## A force field: one closed skin round a ball with space in it, or round all the balls of
## a wall. The detective walks through it and can stand on top. Things, water, wind, fire
## and other spells stay on their own side of it. What else is in the spell is inside.

## How far it bounces back what hits it.
const BOUNCES := 0.7
## Big enough to walk into, from this radius on.
const ROOM := 0.8
## The middle of a big one is this high above the ground, and the ground cuts it off.
const MIDDLE := 0.95
## A thing that changes its speed by this much near it has run into it.
const BUMP := 0.7
## Metres a second that Raise carries up, and how near to a thin one it takes hold.
const RISES := 2.4
const TAKES := 0.5
## How fast Area drives things out, in metres a second.
const DRIVES := 3.0
## How round the edges of one are round a wall, for the radius of its balls.
const BOXED := 0.3

static var all: Array[SpellField] = []

var cast: PageCast
var group: PageCast.Group
## The balls inside it, and the one that it goes with.
var balls: Array[SpellBall] = []
var ball: SpellBall
var half := Vector3.ONE * Ball.RADIUS
var bend := Ball.RADIUS
var skin: FieldSkin
## How much bigger than its ball it is, and how far it is blown up on top of that.
var swell := 1.0
var puffed := 1.0
## What is in it can get out for a moment.
var is_open := false
## What it does with what is in it.
var inside: InField

var _part := CollisionShape3D.new()
var _solid := SphereShape3D.new()
var _player: Player
## True while the detective is on top, where it holds them.
var _holds := false
var _was_away := INF
var _is_still := false
var _is_leaving := false
## Where water has been told that it can't run.
var _parted := AABB()
var _shaped := Vector3.ZERO
## How fast the things near it were going.
var _coming: Dictionary[Thing, Vector3] = {}
## Things that were half in and half out when it formed.
var _across: Array[Thing] = []
var _since_look := 1.0


## Round one ball, which it goes with, or round all of a group that stands.
func _init(of: Array[SpellBall] = []) -> void:
	super()
	if of.is_empty():
		return
	balls = of
	@warning_ignore("integer_division")
	ball = of[of.size() / 2]
	cast = ball.cast
	group = ball.group
	_player = cast.player
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = BOUNCES


## How high the middle of one is above the ground that it stands on. One that is big enough
## to walk into is a dome.
static func middle_above(radius: float) -> float:
	return radius * 0.95 if radius < ROOM else clampf(MIDDLE, radius * 0.35, radius * 0.86)


## How big it is, seen from the middle of a group that is turned like this.
static func room_for(its_group: PageCast.Group) -> Vector3:
	var most := Vector3.ZERO
	var middle := its_group.middle()
	for spot in its_group.spots:
		most = most.max((its_group.turn.inverse() * (spot - middle)).abs())
	return most + Vector3.ONE * its_group.radius


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if balls.size() > 1:
		half = room_for(group)
		# Round a wall with flat sides its edges are only a little round.
		bend = group.radius * (BOXED if ball.is_block() else 1.0)
		if not get_parent() is SpellWall:
			global_transform = Transform3D(group.turn, group.middle())
			reset_physics_interpolation()
	else:
		half = Vector3.ONE * ball.radius
		bend = ball.radius
	_part.disabled = true
	add_child(_part)
	get_tree().create_timer(SpellBall.FORMS).timeout.connect(_close)
	for one in balls:
		one.look.has_skin = false
	skin = FieldSkin.new(half, bend, ball.ball)
	add_child(skin)
	skins.append(skin.paint)
	skin.open()
	Matter.current.blown.connect(_on_blown)


## From now on nothing gets in or out.
func _close() -> void:
	if _is_leaving or not is_inside_tree():
		return
	inside = InField.new(self)
	collision_layer = Matter.BARRIER
	_shape()
	_part.disabled = not has_body()
	_part_water()


## A rock in a wall has a body already, what an arrow is stuck in is held another way, and
## the one that goes with the detective is a Bubble. One that is thrown and has something in
## it lets its ball hit things.
func has_body() -> bool:
	return not is_instance_valid(ball.wall) and ball.stuck_in == null and group.how != "round" and not (ball.is_moving() and ball.ball.kinds() > 1)


## A ball that moves shoves with all of its body. One that stays where it is, is hollow.
func _shape() -> void:
	var stays := balls.size() > 1 or not ball.goes()
	if stays == _is_still and _shaped.distance_to(half) < half.x * 0.04:
		return
	_shaped = half
	if stays:
		if not _is_still:
			_find_across()
		_part.shape = FieldSkin.body(half, bend)
	else:
		_solid.radius = half.x
		_part.shape = _solid
	_is_still = stays


## How far a place is from its skin, in metres. Less than 0 is inside.
func away(at: Vector3) -> float:
	return FieldSkin.away(global_transform.affine_inverse() * at, half, bend)


## The nearest spot on its skin.
func on_skin(at: Vector3) -> Vector3:
	var here := global_transform.affine_inverse() * at
	return global_transform * (here - FieldSkin.out_of(here, half, bend) * FieldSkin.away(here, half, bend))


func out_of(at: Vector3) -> Vector3:
	return global_basis * FieldSkin.out_of(global_transform.affine_inverse() * at, half, bend)


## How high its top is here, or -INF beside it.
func top_at(at: Vector3) -> float:
	var here := (global_transform.affine_inverse() * at).abs()
	var off := (Vector2(here.x, here.z) - Vector2(half.x - bend, half.z - bend)).max(Vector2.ZERO)
	if off.length() >= bend:
		return -INF
	return global_position.y + half.y - bend + sqrt(bend * bend - off.length_squared())


## Something inside it can be this far from its middle.
func holds(at: Vector3) -> bool:
	return away(at) < 0.0


## How many kilograms it shoves out of its way.
func strength() -> float:
	return ball.ball.strength("field", ball.size, ball.power)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _is_leaving:
		return
	balls = balls.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_inside_tree())
	if balls.is_empty():
		leave()
		return
	if balls.size() == 1 and is_instance_valid(ball) and group.balls.size() < 2:
		bend = ball.radius * swell * puffed
		half = Vector3.ONE * bend
		if skin:
			skin.scale = half
	var works := inside
	if works:
		works.go(delta)
	if inside == null:
		# A boiler can be the end of it.
		return
	_part.disabled = not has_body()
	if _part.disabled:
		return
	_shape()
	_let_the_detective_through()
	_feel(delta)


## Sends something along with it, this fast at least.
func shove(thing: Thing, going: Vector3) -> void:
	thing.sleeping = false
	thing.linear_velocity = thing.linear_velocity.slide(going.normalized()) * 0.3 + going + Vector3.UP * going.length() * 0.12
	touched(on_skin(thing.middle()), 1.0)


## True where they can breathe at the bottom of the sea.
static func has_air(at: Vector3) -> bool:
	return all.any(func(one: SpellField) -> bool: return one.inside != null and one.inside.ball.can("air") and one.holds(at))


## True when one of two places is in a field and the other isn't, so that nothing gets from
## one to the other.
static func parts(one: Vector3, other: Vector3) -> bool:
	return all.any(func(field: SpellField) -> bool: return field.inside != null and not field.is_open and field.holds(one) != field.holds(other))


# --- Who gets through --------------------------------------------------------------------

## They walk in and out of it from the side, and it carries them on top.
func _let_the_detective_through() -> void:
	var feet := _player.global_position
	var on_top := feet.y > top_at(feet) - 0.12 and top_at(feet) > -INF
	if on_top == _holds and _was_away < INF:
		pass
	elif on_top:
		remove_collision_exception_with(_player)
	else:
		add_collision_exception_with(_player)
	_holds = on_top
	var chest := feet + Vector3.UP * 1.15
	var now := away(chest)
	if _was_away < INF and signf(now) != signf(_was_away):
		touched(on_skin(chest), 0.8)
	_was_away = now


## It closes round what an arrow went into.
func wrap(thing: Thing) -> void:
	var grow := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(self, "swell", (thing.half_size() * 1.08 + 0.06) / ball.radius, 0.3)
	grow.tween_property(self, "position", ball.global_transform.affine_inverse() * thing.middle(), 0.3)


## Things that stood in the way of it when it formed may get out of it first.
func _find_across() -> void:
	for thing in Matter.current.things:
		if thing.is_inside_tree() and absf(away(thing.middle())) < thing.half_size() * 0.8:
			_across.append(thing)
			add_collision_exception_with(thing)


## Whatever runs into it sends a ring over it.
func _feel(delta: float) -> void:
	_since_look += delta
	if _since_look > 0.2:
		_since_look = 0.0
		for thing: Variant in _across.duplicate():
			if not is_instance_valid(thing):
				_across.erase(thing)
			elif not thing.is_inside_tree() or absf(away(thing.middle())) > thing.half_size():
				_across.erase(thing)
				remove_collision_exception_with(thing)
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.sleeping or thing.freeze or absf(away(thing.middle())) > thing.half_size() + 0.25:
			_coming.erase(thing)
			continue
		var now := thing.linear_velocity
		var changed: Vector3 = now - _coming.get(thing, now)
		if changed.length() > BUMP:
			touched(on_skin(thing.middle()), clampf(changed.length() * 0.2, 0.3, 1.0))
		_coming[thing] = now


func _on_blown(centre: Vector3, reach: float, _wind: Vector3) -> void:
	if not _part.disabled and absf(away(centre)) < reach:
		touched(on_skin(centre), 0.5)


# --- The end of it ---------------------------------------------------------------------------

func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	collision_layer = 0
	_part.disabled = true
	if inside:
		inside.stop()
		inside = null
	if skin:
		skin.close()
	_part_water()
	get_tree().create_timer(0.5).timeout.connect(queue_free)


## Water has to run round it, where it is now, and no longer where it was.
func _part_water() -> void:
	var was := _parted
	_parted = global_transform * AABB(-half, half * 2.0)
	for room: AABB in [was, _parted]:
		if room.has_volume():
			Matter.current.water.recheck.call_deferred(room)

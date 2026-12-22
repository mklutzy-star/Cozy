class_name SpellBall
extends Node3D
## One ball of a spell in the world. It feels its way ahead with a ball a little smaller
## than itself, so that it can't go through anything.

const STOPS := Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL
const FEELS := 0.8
## Seconds it takes to form, and to float to its place.
const FORMS := 0.22
const DRIFTS := 0.5
## Metres after which it is gone.
const RANGE := 45.0
## How often it can fly back from a barrier.
const BOUNCES := 4

static var all: Array[SpellBall] = []

var cast: PageCast
var group: PageCast.Group
var ball: Ball
var radius: float: set = _set_radius
var look: SpellLook
## Seconds before it begins to form.
var wait := 0.0
## Where it forms, and where it goes from there.
var start := Vector3.ZERO
var place := Vector3.ZERO
var velocity := Vector3.ZERO
## The wall it is part of.
var wall: SpellWall
## What it is stuck in, and where in that.
var stuck_in: Node3D
var _stuck_at := Transform3D.IDENTITY

var _age := 0.0
var _flown := 0.0
var _bounced := 0
var _is_flying := false
var _is_there := false
var _is_gone := false
var _feeler := PhysicsShapeQueryParameters3D.new()


func _init(of: PageCast = null, its_group: PageCast.Group = null) -> void:
	cast = of
	group = its_group
	ball = of.plan.ball
	look = SpellLook.new(ball, group.radius)
	radius = group.radius
	look.arrow = group.how == "arrow"
	_feeler.shape = SphereShape3D.new()
	_feeler.collision_mask = STOPS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _enter_tree() -> void:
	all.append(self)


func _ready() -> void:
	add_child(look)
	look.scale = Vector3.ONE * 0.01
	if not wall:
		global_transform = Transform3D(group.turn, start)
		reset_physics_interpolation()


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _is_gone:
		return
	_age += delta
	var formed := (_age - wait) / FORMS
	if formed < 1.0:
		look.scale = Vector3.ONE * clampf(sin(formed * 2.0) * 1.1, 0.01, 1.1)
		return
	if not _is_flying and not _is_there:
		look.scale = Vector3.ONE
		_set_off()
	if _is_flying:
		_fly(delta)
	elif group.how == "float":
		_float(delta)
	if stuck_in:
		if is_instance_valid(stuck_in) and stuck_in.is_inside_tree():
			global_transform = stuck_in.global_transform * _stuck_at
		else:
			end()


func _set_off() -> void:
	match group.how:
		"stand", "float":
			_is_there = true
		"drop":
			# In a curve out of the hand, to come down where it should.
			var fall := sqrt(2.0 * PageCast.HAND / (PageCast.WEIGHT * ball.falls()))
			velocity = Vector3(place.x - start.x, 0, place.z - start.z) / fall
			velocity.y = (place.y - start.y) / fall
			_is_flying = true
		_:
			velocity = group.velocity
			_is_flying = true


## Out of the hand to its place, and then up or down as slowly as it likes.
func _float(delta: float) -> void:
	var t := (_age - wait - FORMS) / DRIFTS
	if t < 1.0:
		global_position = start.lerp(place, 1.0 - (1.0 - t) ** 3)
	elif ball.falls() < 0.0:
		var up := Vector3.UP * -ball.falls() * 8.0 * delta
		if _in_the_way(up).is_empty():
			global_position += up


func _fly(delta: float) -> void:
	if group.how != "arrow":
		velocity.y -= PageCast.WEIGHT * ball.falls() * delta
	look.going = velocity
	var step := velocity * delta
	var hit := _in_the_way(step)
	if hit:
		global_position += step * (hit.free as float)
		_meet(hit)
		return
	_flown += step.length()
	global_position += step
	if _flown >= group.stops_at:
		_stay()
	elif _flown > RANGE or global_position.y < -12.0:
		end(0.3)


## What it would run into on the way: {position, normal, collider, free}, or empty.
func _in_the_way(step: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	(_feeler.shape as SphereShape3D).radius = maxf(radius * FEELS, 0.02)
	_feeler.transform = Transform3D(Basis.IDENTITY, global_position)
	_feeler.motion = step
	var free := space.cast_motion(_feeler)
	if free.is_empty() or free[1] >= 1.0:
		return {}
	_feeler.transform.origin += step * free[1] + step.normalized() * 0.01
	var touch := space.get_rest_info(_feeler)
	if touch.is_empty():
		return {}
	return {position = touch.point, normal = touch.normal, collider = instance_from_id(touch.collider_id), free = free[0]}


func _meet(hit: Dictionary) -> void:
	if hit.collider is Ward and _bounced < BOUNCES:
		_bounced += 1
		hit.collider.touched(hit.position, 1.0)
		velocity = velocity.bounce(hit.normal)
		return
	if hit.collider is Thing:
		var thing: Thing = hit.collider
		thing.sleeping = false
		# It hits with its own weight, and no harder than would send it flying.
		thing.apply_impulse(velocity.normalized() * minf(ball.mass() * velocity.length() * 0.3, thing.mass * 5.0), hit.position - thing.global_position)
	if group.how == "arrow":
		_stick(hit)
	elif group.orders.stays:
		global_position = hit.position + hit.normal * radius * 0.9
		_stay()
	else:
		cast.land(self, hit)


## An arrow goes into what it hits, and goes where that goes.
func _stick(hit: Dictionary) -> void:
	global_position = hit.position - velocity.normalized() * radius * 0.2
	if hit.collider is Thing:
		stuck_in = hit.collider
		_stuck_at = stuck_in.global_transform.affine_inverse() * global_transform
	_stay()


## It stays where it is now, also in the air.
func _stay() -> void:
	velocity = Vector3.ZERO
	look.going = Vector3.ZERO
	_is_flying = false
	_is_there = true
	if ball.is_solid() and not stuck_in:
		wall = SpellWall.around(self)
	cast.keep(self)


func is_there() -> bool:
	return _is_there and not _is_gone


## Goes out, wherever it is.
func end(seconds := 0.12) -> void:
	if _is_gone:
		return
	_is_gone = true
	if is_inside_tree() and is_instance_valid(look):
		look.reparent(cast.world)
		look.leave(seconds)
	if is_instance_valid(wall):
		wall.lose(self)
	queue_free()


func _set_radius(value: float) -> void:
	radius = value
	if look:
		look.radius = value

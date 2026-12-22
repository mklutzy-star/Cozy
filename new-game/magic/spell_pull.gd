class_name SpellPull
extends Node3D
## Draws loose things to a ball. Light ones fly and circle it, and heavy ones slide.

const REACH := 3.0
const FURTHER := 2.0
## The heaviest that flies, and the heaviest that moves at all, in kilograms.
const LIFTS := 5.0
const DRAGS := 80.0
const MOST := 16

var ball: SpellBall
var reach := REACH

## How far round each thing is, in radians.
var _held: Dictionary[Thing, float] = {}
var _since_look := 1.0


func _init(of: SpellBall = null, strong := 0) -> void:
	ball = of
	reach = REACH + FURTHER * ((strong if strong else of.group.orders.pull) - 1)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or not (ball.is_there() or ball.is_moving()):
		return
	_since_look += delta
	if _since_look > 0.2:
		_since_look = 0.0
		_look_round()
	for thing: Variant in _held.keys():
		if is_instance_valid(thing) and thing.is_inside_tree():
			_draw(thing, delta)
		else:
			_held.erase(thing)


func _look_round() -> void:
	var here := ball.global_position
	var near: Dictionary[Thing, float] = {}
	var past: Array[RID] = []
	if is_instance_valid(ball.wall):
		past.append(ball.wall.get_rid())
	for thing in Matter.current.things:
		if near.size() == MOST:
			break
		if not thing.is_inside_tree() or thing.freeze or thing.mass > DRAGS:
			continue
		var there := thing.middle()
		if there.distance_to(here) > reach + ball.radius + thing.half_size() or not Matter.current.ray(here, there, Matter.GROUND, past).is_empty():
			continue
		near[thing] = _held.get(thing, atan2(there.z - here.z, there.x - here.x))
	_held = near


func _draw(thing: Thing, delta: float) -> void:
	var here := ball.global_position
	var off := here - thing.global_position
	thing.sleeping = false
	if thing.mass > LIFTS:
		off.y = 0.0
		if off.length() > ball.radius + thing.half_size() + 0.15 and thing.linear_velocity.dot(off.normalized()) < 1.6:
			thing.apply_central_force(off.normalized() * thing.mass * 8.5)
		return
	_held[thing] += delta * 2.6
	var out := ball.radius + thing.half_size() + 0.25
	var round_it := Vector3(cos(_held[thing]), 0.25 * sin(_held[thing] * 1.7 + thing.get_index()), sin(_held[thing])) * out
	var speed := (here + round_it - thing.global_position) * 16.0 - thing.linear_velocity * 6.5
	thing.apply_central_force((speed.limit_length(45.0) + Vector3.UP * 9.8) * thing.mass)

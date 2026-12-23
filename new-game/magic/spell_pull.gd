class_name SpellPull
extends Node3D
## Draws loose things to a ball. Light ones fly and circle it, and heavy ones slide.

const REACH := 3.0
const FURTHER := 2.0
## The heaviest that flies, and the heaviest that moves at all, in kilograms.
const LIFTS := 5.0
const DRAGS := 80.0
const MOST := 16
## Fire draws in fire, and water draws in water. It gets this many times as strong at most.
const DRINKS := 3.0

var ball: SpellBall
var reach := REACH

## How far round each thing is, in radians.
var _held: Dictionary[Thing, float] = {}
var _since_look := 1.0
## How much it has drawn in so far, as a share of what it had.
var _drunk := 0.0
var _since_drink := 0.0


func _init(of: SpellBall = null, strong := 0) -> void:
	ball = of
	reach = REACH + FURTHER * ((strong if strong else of.group.orders.pull) - 1)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or not (ball.is_there() or ball.is_moving()):
		return
	_since_drink += delta
	if _since_drink > 0.5 and _drunk < DRINKS - 1.0:
		_since_drink = 0.0
		_drink()
	_since_look += delta
	if _since_look > 0.2:
		_since_look = 0.0
		_look_round()
	for thing: Variant in _held.keys():
		# What is gone is forgotten the next time that it looks round.
		if is_instance_valid(thing) and thing.is_inside_tree():
			_draw(thing, delta)


## It grows on whatever there is of itself round about.
func _drink() -> void:
	var here := ball.global_position
	var more := 0.0
	if ball.ball.can("burn"):
		for blaze in Matter.current.blazes:
			if blaze.is_burning() and blaze.global_position.distance_to(here) < reach + ball.radius:
				_show_going_in(blaze.global_position, SpellLook.TONES.fire[1])
				blaze.put_out()
				more = 0.4
				break
	elif ball.ball.can("soak"):
		var under := Matter.current.ray(here, here + Vector3.DOWN * reach, Matter.GROUND)
		if under:
			more = Matter.current.water.drink(under.position, reach, 3.0) / Ball.LITRES
			if more > 0.02:
				_show_going_in(under.position, SpellLook.TONES.water[1])
	if more > 0.02:
		var before := 1.0 + _drunk
		_drunk = minf(_drunk + more, DRINKS - 1.0)
		ball.power *= (1.0 + _drunk) / before
		ball.grow_to(ball.radius * pow((1.0 + _drunk) / before, 1.0 / 3.0))


func _show_going_in(from: Vector3, color: Color) -> void:
	var bits := Shapes.sparks(from, color, 16, 0.6, 0.5, 0.05, 0.0)
	bits.direction = from.direction_to(ball.global_position)
	bits.spread = 14.0
	bits.initial_velocity_min = from.distance_to(ball.global_position) * 1.6
	bits.initial_velocity_max = from.distance_to(ball.global_position) * 2.2
	ball.cast.world.add_child(bits)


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
	if ball.ball.can("door"):
		# In at the first one, and out of the next without coming back.
		var door := SpellDoor.made_by(ball)
		if door and door.to and door.number == 0:
			var into := here - thing.middle()
			var flies := thing.mass <= LIFTS
			if not flies:
				into.y = 0.0
			thing.apply_central_force(((into.normalized() * 4.0 - thing.linear_velocity).limit_length(4.0) * 5.0 + Vector3.UP * (PageCast.WEIGHT if flies else 0.0)) * thing.mass)
		return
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

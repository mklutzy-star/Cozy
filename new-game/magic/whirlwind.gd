class_name Whirlwind
extends Node3D
## A spout that a storm cloud has let down to the ground. It wanders off, and everything loose
## that it comes to goes up in it and round and round, one thing after the other. When it is
## over it lets go of them, wherever it has got to. It never takes anybody.

## Seconds for once round, for the way up, and from one thing to the next.
const ROUND := 1.0
const UP_IN := 1.6
const ONE_BY_ONE := 0.12
const FASTEST := 14.0
const MOST := 14
const LOOKS_EVERY := 0.2
## So much of its speed a thing keeps when it is let go.
const KEEPS := 0.45

## How fast the wind goes round, how high it takes things, how far round it finds them, and
## what the heaviest of them weighs, in kilos.
var speed := 5.0
var high := 2.2
var reach := 2.0
var kilos := 200.0
## Which way it goes, in metres a second, and for how long.
var goes := Vector3.ZERO
var seconds := 4.0
var big := 1.0

var _shown: Flecks
var _age := 0.0
var _since := LOOKS_EVERY
## What it has taken: how long ago, and from which side and how far off.
var _taken: Dictionary[Thing, Vector3] = {}
var _next := 0.0
var _going := false


static func let_down(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(6.0)
	if ground.is_empty() and not spot.is_open_water():
		return false
	var wind := Whirlwind.new()
	wind.speed = with.speed
	wind.high = with.high
	wind.reach = with.reach
	wind.kilos = with.kilos
	wind.seconds = with.stays
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	if way.length() < 0.1:
		way = spot.caster.facing() if spot.caster else Cloud.WIND
	wind.goes = way.normalized() * (with.goes as float)
	wind.big = spot.big_of("whirlwind")
	wind.position = ground.position if ground else spot.at
	spot.world.add_child(wind)
	return true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shown = Flecks.lasting("whirlwind", global_position, big)
	Matter.current.add_child(_shown)
	Matter.current.blow_out(global_position, reach, speed)
	Furnishings.come_loose(global_position, reach, kilos)


func _exit_tree() -> void:
	_let_go()
	if is_instance_valid(_shown):
		_shown.finish()


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	_age += delta
	if _age > seconds:
		_going = true
		_let_go()
		_shown.finish()
		queue_free()
		return
	_go_on(delta)
	_since += delta
	if _since > LOOKS_EVERY:
		_since = 0.0
		_look()
		# Plants bend to it, and other clouds are drawn along.
		Matter.current.blown.emit(global_position, reach, goes.normalized() * speed)
	for thing: Variant in _taken.keys():
		if is_instance_valid(thing) and (thing as Thing).is_inside_tree():
			_whirl(thing as Thing, delta)
		else:
			_taken.erase(thing)


## Over the ground, and along a wall that is in its way.
func _go_on(delta: float) -> void:
	var from := global_position + Vector3.UP * 0.8
	var wall := Matter.current.ray(from, from + goes.normalized() * (0.7 + goes.length() * delta), Matter.GROUND)
	if wall and absf(wall.normal.y) < 0.5:
		goes = goes.slide(wall.normal)
		goes.y = 0.0
	else:
		global_position += goes * delta
	var under := Matter.current.ray(global_position + Vector3.UP * 1.2, global_position + Vector3.DOWN * 5.0, Matter.GROUND)
	if under:
		global_position.y = move_toward(global_position.y, maxf(under.position.y, Matter.current.water_top(global_position)), 3.0 * delta)
	_shown.global_position = global_position


func _look() -> void:
	for thing in Matter.current.things:
		if _taken.size() >= MOST or not thing.is_inside_tree() or _taken.has(thing) or thing.facts.has("rooted") or thing.mass > kilos:
			continue
		var off := thing.middle() - global_position
		if Vector2(off.x, off.z).length() > reach or absf(off.y) > high + 0.5:
			continue
		var wall := Matter.current.ray(global_position + Vector3.UP * 0.4, thing.middle(), Matter.GROUND)
		if wall:
			continue
		_next = maxf(_next, _age)
		# Since when, from which side, and how far off.
		_taken[thing] = Vector3(_age - _next, atan2(off.z, off.x), Vector2(off.x, off.z).length())
		_next += ONE_BY_ONE
		thing.freeze = false
		thing.sleeping = false


func _whirl(thing: Thing, delta: float) -> void:
	var its := _taken[thing]
	its.x += delta
	_taken[thing] = its
	if its.x < 0.0:
		return
	thing.gravity_scale = 0.0
	var up := clampf(its.x / UP_IN, 0.0, 1.0)
	# It is narrow at the foot and wide above.
	var out := lerpf(its.z, speed * ROUND / TAU * lerpf(0.75, 1.25, up) + thing.half_size() * 0.4, clampf(its.x * 2.5, 0.0, 1.0))
	var turn := its.y - its.x * TAU / ROUND
	var goal := global_position + Vector3(cos(turn) * out, thing.half_size() * 0.5 + high * up * up * (3.0 - 2.0 * up), sin(turn) * out)
	thing.linear_velocity = ((goal - thing.middle()) * 11.0 + goes).limit_length(FASTEST)
	thing.angular_velocity = thing.angular_velocity.move_toward(Vector3(1.6 * sin(its.y * 3.0), -TAU / ROUND, 1.2 * cos(its.y * 5.0)), 12.0 * delta)


func _let_go() -> void:
	for thing: Variant in _taken:
		if is_instance_valid(thing):
			(thing as Thing).gravity_scale = 1.0
			(thing as Thing).sleeping = false
			(thing as Thing).linear_velocity *= KEEPS
	_taken.clear()

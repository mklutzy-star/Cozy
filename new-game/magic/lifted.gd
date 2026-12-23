class_name Lifted
extends Node
## Takes the weight off a piece of iron. It rises, hangs in the air, and can be pushed about
## there. Over ice one push sends it to the other end, and the wind can take it along like a
## boat. When its time is up it falls.

## How fast it rises to where it hangs, over the ground and over ice, and how far it goes up
## and down there, in metres.
const RISES := 2.6
const RISES_OVER_ICE := 5.0
const BOBS := 0.05
## How fast it stops when nobody pushes it, and turns upright.
const SLOWS := 1.4
## Over ice it goes this share of the way that is left in a second, but no faster than this,
## once somebody has pushed it this hard.
const GLIDES := 1.5
const FASTEST := 9.0
const PUSHED := 0.5
## No ice is longer than this, in metres. It looks at so much of it to each side of the way
## that it goes, and over holes in it that are no longer than this.
const LONGEST := 40.0
const STRIP := 0.5
const GAP := 1.5
## Seconds that the line to the far end of the ice is seen.
const POINTS_FOR := 4.0
## How fast the wind behind it makes it, in metres a second for each second, and how far it
## leans back, in radians.
const SAILS := 3.8
const LEANS := 0.1

var high := 1.0
var spell: LastingSpell
## One push sends it to the end of the ice that it hangs over.
var glides := false

var _thing: Thing
var _from := 0.0
var _age := 0.0
var _was_fixed := false
var _rings: Flecks
## Where it glides to, and how fast it was made to go last. INF if it doesn't.
var _end := Vector3.INF
var _went := Vector3.ZERO
## The wind that is behind it, and for how many seconds yet.
var _wind := Vector3.ZERO
var _blows_for := 0.0
var _trail: Flecks


static func is_on(thing: Thing) -> bool:
	return thing.has_node("Lifted")


static func of(thing: Thing) -> Lifted:
	return thing.get_node_or_null("Lifted") as Lifted


static func lift(thing: Thing, its_high: float, its_spell: LastingSpell) -> Lifted:
	if is_on(thing):
		return of(thing)
	var lifted := Lifted.new()
	lifted.name = "Lifted"
	lifted.high = its_high
	lifted.spell = its_spell
	thing.add_child(lifted)
	return lifted


func _ready() -> void:
	_thing = get_parent() as Thing
	_from = _thing.global_position.y
	_was_fixed = _thing.freeze
	_thing.freeze = false
	_thing.gravity_scale = 0.0
	_thing.sleeping = false
	_rings = Flecks.lasting("floats", _thing.global_position, clampf(_thing.half_size() * 2.0, 0.75, 1.5))
	Matter.current.add_child(_rings)
	spell.join(self)
	spell.ended.connect(queue_free)


## Whoever picks it up feels its weight again, and so does the ground.
func _exit_tree() -> void:
	if is_instance_valid(_thing):
		_thing.gravity_scale = 1.0
		_thing.freeze = _was_fixed and _thing.facts.has("rooted")
		_thing.sleeping = false
	for shown: Flecks in [_rings, _trail]:
		if is_instance_valid(shown):
			shown.finish()
	queue_free()


## It hangs over ice, and a line shows where the ice ends this way.
func point_along(way: Vector3) -> void:
	glides = true
	var end := _far_end(way)
	if not end.is_finite():
		return
	var line := Flecks.between("points to", _thing.middle(), end + Vector3.UP * 0.1)
	Matter.current.add_child(line)
	get_tree().create_timer(POINTS_FOR, false).timeout.connect(line.finish)


## The wind takes it this way for so many seconds.
func sail(wind: Vector3, seconds: float) -> void:
	_wind = wind
	_blows_for = seconds
	_end = Vector3.INF
	if not is_instance_valid(_trail):
		_trail = Flecks.lasting("fly air", _thing.middle(), 1.0, wind)
		Matter.current.add_child(_trail)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	var rises := RISES_OVER_ICE if glides else RISES
	var goal := _from + high * (1.0 - exp(-rises * _age)) + BOBS * sin(_age * 2.0) * minf(_age, 1.0)
	# As it is this moment: what pushed it since the last step isn't in linear_velocity yet.
	var going: Vector3 = PhysicsServer3D.body_get_state(_thing.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var upright := Vector3.UP
	if _blows_for > 0.0:
		_blows_for -= delta
		_follow_the_ground(delta)
		going = going.move_toward(Vector3(_wind.x, going.y, _wind.z), SAILS * delta)
		upright = (Vector3.UP - _wind.normalized() * LEANS).normalized()
		_trail.global_position = _thing.middle() - _wind.normalized() * _thing.half_size()
		_trail.going = going
		if _blows_for <= 0.0:
			_trail.finish()
	elif glides:
		going = _glide(going)
	else:
		going.x = move_toward(going.x, 0.0, SLOWS * delta)
		going.z = move_toward(going.z, 0.0, SLOWS * delta)
	going.y = (goal - _thing.global_position.y) * 6.0
	_thing.linear_velocity = going
	# It turns slowly, and comes back upright.
	var tilt := _thing.global_basis.y.cross(upright)
	_thing.angular_velocity = _thing.angular_velocity.move_toward(tilt * 2.0 + Vector3.UP * (0.35 if _blows_for <= 0.0 else 0.0), delta * 3.0)
	_rings.global_position = _thing.global_position + Vector3.DOWN * 0.15


## Somebody has pushed it, or it goes on to where the last push sends it.
func _glide(going: Vector3) -> Vector3:
	var flat := Vector3(going.x, 0.0, going.z)
	if flat.distance_to(_went) > PUSHED or not _end.is_finite():
		# Whatever stops it stops it. A push the other way sends it back.
		_end = _far_end(flat) if flat.length() > PUSHED else Vector3.INF
	if _end.is_finite():
		var to := _end - _thing.global_position
		to.y = 0.0
		_went = (to * GLIDES).limit_length(FASTEST)
		if to.length() < 0.05:
			_end = Vector3.INF
			_went = Vector3.ZERO
	else:
		_went = Vector3.ZERO
	return Vector3(_went.x, going.y, _went.z)


## Where the ice under it ends this way. INF if there is none. Ice on grass has holes, so it
## looks at a strip of it, and goes over gaps that are no longer than GAP.
func _far_end(way: Vector3) -> Vector3:
	var ahead := Vector3(way.x, 0.0, way.z).normalized()
	var at := _thing.global_position
	var steps: Array[float] = []
	for place in Matter.current.water.ice_near(Vector3(at.x, _from, at.z), LONGEST):
		var off := place - at
		if absf(off.dot(ahead.cross(Vector3.UP))) < STRIP and off.dot(ahead) > -GAP:
			steps.append(off.dot(ahead))
	# Ice that somebody walks on over deep water is made of plates.
	for n in roundi(LONGEST / GAP):
		if Ice.holds(Vector3(at.x, _from, at.z) + ahead * GAP * n):
			steps.append(GAP * n)
	steps.sort()
	var end := 0.0
	for step in steps:
		if step > end + GAP:
			break
		end = maxf(end, step)
	return Vector3(at.x, _from, at.z) + ahead * end if end > Water.SIDE else Vector3.INF


## With the wind behind it, it goes uphill and downhill, and never into the ground.
func _follow_the_ground(delta: float) -> void:
	var at := _thing.global_position
	var under := Matter.current.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 6.0, Matter.GROUND)
	var ground: float = maxf(under.position.y if under else -1000.0, Matter.current.water_top(at))
	if ground > -999.0:
		_from = move_toward(_from, ground, delta * 3.0)

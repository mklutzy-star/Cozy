class_name Lifted
extends Node
## Takes the weight off a piece of iron. It rises, hangs in the air, and can be pushed about
## there. When its time is up it falls.

## How fast it rises to where it hangs, and how far it goes up and down there, in metres.
const RISES := 2.6
const BOBS := 0.05
## How fast it stops when nobody pushes it, and turns upright.
const SLOWS := 1.4

var high := 1.0
var spell: LastingSpell

var _thing: Thing
var _from := 0.0
var _age := 0.0
var _was_fixed := false
var _rings: Flecks


static func is_on(thing: Thing) -> bool:
	return thing.has_node("Lifted")


static func lift(thing: Thing, its_high: float, its_spell: LastingSpell) -> void:
	if is_on(thing):
		return
	var lifted := Lifted.new()
	lifted.name = "Lifted"
	lifted.high = its_high
	lifted.spell = its_spell
	thing.add_child(lifted)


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
	if is_instance_valid(_rings):
		_rings.finish()
	queue_free()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	var goal := _from + high * (1.0 - exp(-RISES * _age)) + BOBS * sin(_age * 2.0) * minf(_age, 1.0)
	var going := _thing.linear_velocity
	going.y = (goal - _thing.global_position.y) * 6.0
	going.x = move_toward(going.x, 0.0, SLOWS * delta)
	going.z = move_toward(going.z, 0.0, SLOWS * delta)
	_thing.linear_velocity = going
	# It turns slowly, and comes back upright.
	var tilt := _thing.global_basis.y.cross(Vector3.UP)
	_thing.angular_velocity = _thing.angular_velocity.move_toward(tilt * 2.0 + Vector3.UP * 0.35, delta * 3.0)
	_rings.global_position = _thing.global_position + Vector3.DOWN * 0.15

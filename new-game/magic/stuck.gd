class_name Stuck
extends Node
## Squares that stick to a thing for a while: pollen, or snow. They turn and move with it,
## and are gone when their time is up, or when somebody picks it up. On a person it is only
## seen now and then, as a glint.

## Seconds between two looks at whether it is still there.
const LOOKS_EVERY := 0.05
## This many squares on a thing that is this long, and never more than so many.
const FOR_EACH_METRE := 160.0
const MOST := 220
## Seconds from one glint on a person to the next, and how tall and wide a person is.
const GLINTS_EVERY := 0.7
const PERSON := Vector2(0.28, 1.6)

var left := 60.0
var tones := "gold"

## What it sticks to. A person isn't a thing.
var _thing: Thing
var _shown: Flecks
var _since := 0.0


## Sticks this to a thing or a person, or gives what sticks there already more time.
static func on(what: Node3D, its_tones: String, seconds: float) -> void:
	var key := "Stuck " + its_tones
	var there := what.get_node_or_null(key) as Stuck
	if there:
		there.left = maxf(there.left, seconds)
		return
	var stuck := Stuck.new()
	stuck.name = key
	stuck.tones = its_tones
	stuck.left = seconds
	what.add_child(stuck)


static func is_on(what: Node3D, its_tones: String) -> bool:
	return what.has_node("Stuck " + its_tones)


static func off(what: Node3D, its_tones: String) -> void:
	if is_on(what, its_tones):
		what.remove_child(what.get_node("Stuck " + its_tones))


func _ready() -> void:
	_thing = get_parent() as Thing
	if _thing == null:
		return
	_shown = Flecks.cover(_places(), tones, 2.0, _thing.global_position)
	Matter.current.add_child(_shown)
	_follow()


## Places on the outside of its mesh, as seen from its middle while it stands straight.
func _places() -> PackedVector3Array:
	var places := PackedVector3Array()
	var faces := _thing.mesh.mesh.get_faces()
	if faces.is_empty():
		return places
	var to_thing := _thing.global_transform.affine_inverse() * _thing.mesh.global_transform
	var many := clampi(roundi(_thing.half_size() * 2.0 * FOR_EACH_METRE), 24, MOST)
	@warning_ignore("integer_division")
	var triangles := faces.size() / 3
	for n in many:
		var k := (randi() % triangles) * 3
		var one := randf()
		var other := randf()
		if one + other > 1.0:
			one = 1.0 - one
			other = 1.0 - other
		var at := faces[k] + (faces[k + 1] - faces[k]) * one + (faces[k + 2] - faces[k]) * other
		places.append(to_thing * at + (to_thing * at).normalized() * 0.01)
	return places


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	left -= delta
	_since += delta
	if left <= 0.0:
		queue_free()
		return
	if _thing == null:
		if _since > GLINTS_EVERY:
			_since = 0.0
			var out := Vector2.from_angle(randf() * TAU) * PERSON.x
			Matter.current.add_child(Flecks.burst("twinkles, glass as " + tones, (get_parent() as Node3D).global_position + Vector3(out.x, randf() * PERSON.y, out.y), 0.25))
		return
	if _since > LOOKS_EVERY:
		_since = 0.0
		_follow()


func _follow() -> void:
	_shown.global_position = _thing.global_position
	_shown.turn(_thing.global_basis.get_rotation_quaternion())


func _exit_tree() -> void:
	# Whoever picks the thing up brushes it off.
	if is_instance_valid(_shown):
		_shown.finish()
	queue_free()

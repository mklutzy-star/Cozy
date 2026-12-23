class_name Stuck
extends Node
## Squares that stick to a thing for a while: pollen, snow, moss or mud. They turn and move with
## it, and are gone when their time is up, or when somebody picks it up. Water washes mud off.
## What falls or grows lies on top of a thing more than at its sides. On a person it is only seen now and then: pollen as a glint, and mud as it drips off them.

## Seconds between two looks at whether it is still there.
const LOOKS_EVERY := 0.05
## This many squares on a thing that is this long, and never more than so many.
const FOR_EACH_METRE := 160.0
const MOST := 220
## Of these there is this share of all the places at its sides and under it.
const LIES_ON_TOP := {"moss": 0.16, "snow": 0.1}
## What is seen of it on a person, by its tones, and how big. The rest glints.
const ON_A_PERSON := {"mud": ["clods, earth as mud, sand as mud", 0.25]}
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
	if tones == "mud":
		Matter.current.doused.connect(_on_doused)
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
	# As much of it on each triangle as that is large.
	var sums := PackedFloat32Array()
	var sum := 0.0
	for k in range(0, faces.size(), 3):
		var across := (faces[k + 1] - faces[k]).cross(faces[k + 2] - faces[k])
		var up := (to_thing.basis * across).normalized().y
		sum += across.length() * (1.0 if absf(up) > 0.5 else LIES_ON_TOP.get(tones, 1.0) as float)
		sums.append(sum)
	for n in many:
		var k := mini(sums.bsearch(randf() * sum), sums.size() - 1) * 3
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
			var seen: Array = ON_A_PERSON.get(tones, ["twinkles, glass as " + tones, 0.25])
			Matter.current.add_child(Flecks.burst(seen[0], (get_parent() as Node3D).global_position + Vector3(out.x, randf() * PERSON.y, out.y), seen[1]))
		return
	if _since > LOOKS_EVERY:
		_since = 0.0
		_follow()


func _on_doused(at: Vector3, near: float) -> void:
	var rain := Cloud.pouring_on(at)
	if Matter.current.water.is_mud(at) or rain and rain.tint.y > 0.0:
		# More of the same.
		return
	if at.distance_to((get_parent() as Node3D).global_position) < near + 0.4:
		get_parent().remove_child(self)


func _follow() -> void:
	_shown.global_position = _thing.global_position
	_shown.turn(_thing.global_basis.get_rotation_quaternion())


func _exit_tree() -> void:
	# Whoever picks the thing up brushes it off.
	if is_instance_valid(_shown):
		_shown.finish()
	queue_free()

class_name Left
extends Node3D
## Something that a reaction leaves and that is there from then on: a hole, a slab of brick,
## a wall of glass, a geyser. Its name is one of those in elements.json, and with that it has
## its tags, so the next element that comes meets it. What it looks like and what it does is
## up to each kind of it.

static var all: Array[Left] = []

## Its name in elements.json, where its tags are.
var what := ""
## How far round its middle it is, and how high, in metres.
var reach := 0.6
var high := 1.0
var caster: Player
## What says how long it stays. Without one it is there for good, until there are too many.
var spell: LastingSpell
var is_over := false


## What is at this place, or null. With `its_what` only one of that name.
static func at_spot(at: Vector3, its_what := "") -> Left:
	for left in all:
		if not left.is_over and (its_what == "" or left.what == its_what) and left.holds(at):
			return left
	return null


func _enter_tree() -> void:
	all.append(self)
	var same := all.filter(func(one: Left) -> bool: return one.what == what and not one.is_over)
	if same.size() > most():
		(same[0] as Left).finish()


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if spell:
		spell.join(self)
		spell.ended.connect(finish)
	_begin()


func tags() -> Array:
	return Reactions.tags(what)


## As many of its kind as there can be. When one more comes, the oldest goes.
func most() -> int:
	return 6


## Whether a place is on it or in it.
func holds(at: Vector3) -> bool:
	var off := at - global_position
	return Vector2(off.x, off.z).length() < reach and off.y > -0.4 and off.y < high


## Somebody who stands where a body of it comes walks out of it, and then it is solid for
## them.
func let_out(body: PhysicsBody3D, someone: Player) -> void:
	if someone == null or not holds(someone.global_position + Vector3.UP * 0.2):
		return
	body.add_collision_exception_with(someone)
	while is_inside_tree() and is_instance_valid(someone) and holds(someone.global_position + Vector3.UP * 0.2):
		await get_tree().physics_frame
	if is_instance_valid(body) and is_instance_valid(someone):
		body.remove_collision_exception_with(someone)


## It goes, each kind in its own way.
func finish() -> void:
	if is_over:
		return
	is_over = true
	if is_instance_valid(spell):
		spell.part(self)
	_end()


func _begin() -> void:
	pass


func _end() -> void:
	queue_free()

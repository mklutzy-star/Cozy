class_name Falls
extends Node
## Waits until a thing that falls has come down, and says where.

signal landed(at: Vector3, fast: float)

## It has landed when it is this much slower than it was, and it fell at least this fast.
const SLOWER := 0.5
const FELL := 1.2
## Nobody waits longer than this for it, in seconds.
const WAITS := 6.0

var _thing: Thing
var _fastest := 0.0
var _age := 0.0


## Says it once, for this thing. One that falls already begins anew.
static func watch(thing: Thing) -> Falls:
	var before := thing.get_node_or_null("Falls")
	if before:
		thing.remove_child(before)
		before.queue_free()
	var falls := Falls.new()
	falls.name = "Falls"
	thing.add_child(falls)
	return falls


func _ready() -> void:
	_thing = get_parent() as Thing


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	var down := -_thing.linear_velocity.y
	if _fastest > FELL and (down < _fastest * SLOWER or _thing.sleeping):
		var under := Matter.current.ray(_thing.middle() + Vector3.UP * 0.1, _thing.middle() + Vector3.DOWN * (_thing.half_size() + 0.6), Matter.GROUND | Matter.BIG, [_thing.get_rid()])
		landed.emit(under.position if under else _thing.global_position, _fastest)
		queue_free()
		return
	_fastest = maxf(_fastest, down)
	if _age > WAITS or _thing.freeze:
		queue_free()


## Whoever picks it up in the meantime has it.
func _exit_tree() -> void:
	queue_free()

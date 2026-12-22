class_name Blaze
extends Node3D
## Fire on something that can't be picked up: the ground, a wall, the table.
## How long it burns depends on what is under it. It leaves a scorch mark.

const BURNS_FOR := {"wood": 14.0, "soil": 7.0, "stone": 1.6}
const MARK_STAYS := 60.0
const MOST := 12

var stuff := "stone"
var normal := Vector3.UP
var size := 1.0
## How many more times it can creep to dry ground beside it.
var creeps := 2

var _flame := Flame.new()
var _mark := MeshInstance3D.new()
var _left := 0.0


func _ready() -> void:
	_left = BURNS_FOR.get(stuff, 1.6)
	_mark.mesh = Shapes.disc()
	_mark.basis = Shapes.upright_on(normal).scaled_local(Vector3(0.2, 1, 0.17))
	_mark.position = normal * 0.012
	_mark.material_override = Shapes.flat(Color("2b2522"), 0.75)
	add_child(_mark)
	_flame.tall = 0.34
	_flame.position = normal * 0.04
	add_child(_flame)
	Matter.current.blazes.append(self)


func _exit_tree() -> void:
	Matter.current.blazes.erase(self)


func is_burning() -> bool:
	return _flame != null


## A light wind feeds a fire that has something to burn, and blows out one that
## hasn't.
func fan() -> void:
	if stuff == "stone":
		put_out()
	elif size < 1.8:
		size += 0.4
		_flame.scale = Vector3.ONE * size
		_left += 4.0


## A strong wind blows out a small fire, and drives a big one along.
func gust(way: Vector3) -> void:
	if size < 1.3:
		put_out()
	else:
		_left += 3.0
		for n in range(1, 4):
			_creep(way * 0.8 * n, 0)


## Starts another fire close by, if what is there can burn.
func _creep(by: Vector3, more: int) -> void:
	var from := global_position + by + Vector3.UP * 1.0
	var hit := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND | Matter.BIG)
	if hit.is_empty() or Matter.current.blazes.size() >= MOST:
		return
	var there := Matter.current.stuff_of(hit.collider, hit.position)
	if there in ["soil", "wood"] and Matter.current.water.depth_at(hit.position) < 0.001:
		var blaze := Matter.current.heat_spot(hit.position, hit.normal, there)
		if blaze:
			blaze.creeps = more


func put_out() -> void:
	if _flame == null:
		return
	_flame.queue_free()
	_flame = null
	Matter.current.puff(global_position + normal * 0.1, Color("8b8783"))
	var fade := create_tween()
	fade.tween_interval(MARK_STAYS)
	fade.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if _flame == null or Matter.current.paused:
		return
	_left -= delta
	if creeps > 0 and stuff == "soil" and _left < 3.5:
		_creep(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.75, creeps - 1)
		creeps = 0
	if _left <= 0.0 or Matter.current.water.depth_at(global_position) > 0.002:
		put_out()

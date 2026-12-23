class_name Blaze
extends Node3D
## Fire on something that can't be picked up: the ground, a wall, the table.
## How long it burns depends on what is under it. It leaves a scorch mark.

## Seconds that it burns on what can't burn.
const ON_NOTHING := 1.6
const MARK_STAYS := 60.0
const MOST := 12

## The tags of what it burns on.
var tags: Array = []
var normal := Vector3.UP
var size := 1.0
## How its flames look, as Flame has it.
var kind := ""
## How many more times it can creep to dry ground beside it.
var creeps := 2
## Seconds that it burns, if what is under it doesn't say.
var burns_for := 0.0

var _flame := Flame.new()
var _mark := MeshInstance3D.new()
var _burnt := ShaderMaterial.new()
var _left := 0.0


func _ready() -> void:
	var fed := fed_by(tags)
	_left = burns_for if burns_for > 0.0 else fed
	# What is out before the ground has caught has no time to creep.
	if _left < fed:
		creeps = 0
	_burnt.shader = load("res://matter/scorch.gdshader")
	_burnt.set_shader_parameter("seed", randf() * 50.0)
	_mark.mesh = Shapes.drape(global_position, normal, 0.34, 4)
	_mark.material_override = _burnt
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	var spread := create_tween().set_parallel()
	spread.tween_method(func(grown: float) -> void: _burnt.set_shader_parameter("grown", grown), 0.25, 1.0, 2.5)
	spread.tween_method(func(embers: float) -> void: _burnt.set_shader_parameter("embers", embers), 1.0, 0.45, 5.0)
	_flame.tall = maxf(Tags.most(tags, "flame"), 0.34)
	_flame.kind = kind
	_flame.position = normal * 0.04
	add_child(_flame)
	_flame.flare(0.45, size)
	Matter.current.blazes.append(self)


func _exit_tree() -> void:
	Matter.current.blazes.erase(self)


func is_burning() -> bool:
	return _flame != null


## Seconds that a fire burns on something with these tags. What feeds it longest counts: an
## iron bed has blankets on it.
static func fed_by(its_tags: Array) -> float:
	return Tags.most(its_tags, "feeds", ON_NOTHING)


## A light wind feeds a fire that has something to burn, and blows out one that
## hasn't.
func fan() -> void:
	if fed_by(tags) <= ON_NOTHING:
		put_out()
	elif size < 1.8:
		size += 0.4
		_flame.grow_to(size)
		_left += 4.0


## More fire on the same spot: it is no smaller than that, and burns on as long.
func feed(as_big: float, seconds: float) -> void:
	if _flame == null:
		return
	_left = maxf(_left, seconds)
	if as_big > size:
		size = as_big
		_flame.grow_to(size)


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
	if fed_by(Matter.current.tags_on(hit)) > ON_NOTHING and Matter.current.water.depth_at(hit.position) < 0.001:
		var blaze := Matter.current.heat_spot(hit)
		if blaze:
			blaze.creeps = more


func put_out() -> void:
	if _flame == null:
		return
	_flame.die_down(0.2)
	_flame = null
	Matter.current.puff(global_position + normal * 0.1, Color("8b8783"), 0.14 + 0.1 * size)
	var fade := create_tween()
	fade.tween_method(func(embers: float) -> void: _burnt.set_shader_parameter("embers", embers), 0.45, 0.0, 6.0)
	fade.tween_interval(MARK_STAYS)
	fade.tween_method(func(grown: float) -> void: _burnt.set_shader_parameter("grown", grown), 1.0, 0.0, 4.0)
	fade.tween_callback(queue_free)


## Something grows over the mark it left.
func heal() -> void:
	var fade := create_tween()
	fade.tween_method(func(grown: float) -> void: _burnt.set_shader_parameter("grown", grown), 1.0, 0.0, 2.5)
	fade.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if _flame == null or Matter.current.paused:
		return
	_left -= delta
	if creeps > 0 and Tags.most(tags, "creeps") > 0.0 and _left < 3.5:
		_creep(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.75, creeps - 1)
		creeps = 0
	if _left <= 0.0 or Matter.current.water.depth_at(global_position) > 0.002:
		put_out()

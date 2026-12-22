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
## How its flames look, as Flame has it.
var kind := ""
## Neither wind nor water puts it out.
var is_kept := false
## How many more times it can creep to dry ground beside it.
var creeps := 2
## How the spell that lit it was cast.
var manner: Manner

var _flame := Flame.new()
var _mark := MeshInstance3D.new()
var _burnt := ShaderMaterial.new()
var _left := 0.0


func _ready() -> void:
	_left = BURNS_FOR.get(stuff, 1.6)
	if manner:
		size = clampf(sqrt(manner.strength), 0.7, 2.2)
	_burnt.shader = load("res://matter/scorch.gdshader")
	_burnt.set_shader_parameter("seed", randf() * 50.0)
	_mark.mesh = Shapes.drape(global_position, normal, 0.34, 4)
	_mark.material_override = _burnt
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	var spread := create_tween().set_parallel()
	spread.tween_method(func(grown: float) -> void: _burnt.set_shader_parameter("grown", grown), 0.25, 1.0, 2.5)
	spread.tween_method(func(embers: float) -> void: _burnt.set_shader_parameter("embers", embers), 1.0, 0.45, 5.0)
	_flame.tall = 0.4 if stuff == "wood" else 0.34
	_flame.kind = kind
	_flame.position = normal * 0.04
	add_child(_flame)
	_flame.flare(0.45, size)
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
		_flame.create_tween().tween_property(_flame, "scale", Vector3.ONE * size, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
		var blaze := Matter.current.heat_spot(hit.position, hit.normal, there, manner)
		if blaze:
			blaze.creeps = more


## Nothing puts it out for as long as this spell goes on, or else for as long as it burns.
func keep_going(spell: LastingSpell) -> void:
	is_kept = true
	creeps = 0
	if spell:
		_left = maxf(_left, spell.left())
		spell.ended.connect(func() -> void: _left = minf(_left, 1.0))


func put_out() -> void:
	if _flame == null or is_kept and _left > 0.0 or manner and manner.is_kept():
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
	_left -= delta * (manner.pace if manner else 1.0)
	if creeps > 0 and stuff == "soil" and _left < 3.5:
		_creep(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.75, creeps - 1)
		creeps = 0
	if _left <= 0.0 or not is_kept and Matter.current.water.depth_at(global_position) > 0.002:
		put_out()

class_name Shrub
extends Node3D
## A bush or a tree that magic has grown: the island's own gorse and its hawthorn, so that
## it looks as if it had always stood there. It stays for good, until there are too many.
## Fire burns it down, unless water gets there first.

const MOST := {"bush": 24, "tree": 10}
const GROWS_IN := {"bush": 1.0, "tree": 2.0}
## How far from its foot each reaches, for one of the usual size.
const REACH := {"bush": 0.9, "tree": 1.6}
## Where each burns, from its foot, and for how many seconds.
const BURNS_AT := {"bush": [Vector3(0, 0.4, 0)], "tree": [Vector3(0.7, 3.0, 0.1), Vector3(1.7, 3.0, -0.5), Vector3(0.3, 1.2, 0.0)]}
const BURNS_FOR := {"bush": 3.0, "tree": 7.0}
## Seconds until fire in one of them has reached the next.
const FIRE_SPREADS := 0.9
## It stands over a place that is this much of its reach off.
const STANDS_OVER := 0.4
## Seconds between two looks at whether it is warm enough to wake.
const LOOKS_EVERY := 0.5
## The trunk of a tree is in the way, as those of the island are.
const TRUNK := 0.32

static var all: Array[Shrub] = []
static var _meshes: Dictionary[String, Mesh] = {}

var kind := "bush"
var size := 1.0

var _look := MeshInstance3D.new()
var _trunk: StaticBody3D
var _fires: Array[Flecks] = []
var _going := false
## Whoever may stand where its trunk comes up. They walk out of it, and then it is solid.
var rider: Player
## It stands still under snow, until something warm comes to it.
var asleep := false

## The snow on it, one for each part of its mesh.
var _snow: Array[ShaderMaterial] = []
var _passes: Player
var _since_look := 0.0


## The island's own mesh for one of these, from wherever it has some standing.
static func mesh_of(what: String) -> Mesh:
	if not _meshes.has(what):
		_meshes[what] = null
		var plants := Matter.current.get_node_or_null("../Island/Plants")
		var named: String = {"bush": "Gorse_", "tree": "Tree_"}[what]
		for child in plants.get_children() if plants else []:
			if child is MultiMeshInstance3D and String(child.name).begins_with(named):
				_meshes[what] = (child as MultiMeshInstance3D).multimesh.mesh
				break
	return _meshes[what]


## How many of this kind stand within reach of a spot.
static func near(at: Vector3, within: float, what: String) -> int:
	return all.filter(func(one: Shrub) -> bool: return one.kind == what and not one._going and one.global_position.distance_to(at) < within).size()


## Those that stand over a place that reaches this far. With `sleeping`, only those that
## winter has put to sleep.
static func around(at: Vector3, near_by: float, sleeping := false) -> Array[Shrub]:
	return all.filter(func(one: Shrub) -> bool:
		var off := one.global_position - at
		return not one._going and (one.asleep or not sleeping) and Vector2(off.x, off.z).length() < one.reach() * STANDS_OVER + near_by and absf(off.y) < 4.0)


func _ready() -> void:
	all.append(self)
	var same := all.filter(func(one: Shrub) -> bool: return one.kind == kind and not one._going)
	if same.size() > (MOST[kind] as int):
		(same[0] as Shrub).wither()
	_look.mesh = mesh_of(kind)
	_look.scale = Vector3.ONE * 0.02
	add_child(_look)
	rotation.y = randf() * TAU
	var grow := create_tween()
	grow.tween_property(_look, "scale", Vector3.ONE * size, GROWS_IN[kind]).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if kind == "tree":
		grow.tween_callback(_add_trunk)
	Matter.current.heated.connect(_on_heated)
	Matter.current.doused.connect(_on_doused)


func _exit_tree() -> void:
	all.erase(self)
	for fire in _fires:
		if is_instance_valid(fire):
			fire.finish()


func reach() -> float:
	return (REACH[kind] as float) * size


func _add_trunk() -> void:
	_trunk = StaticBody3D.new()
	_trunk.collision_layer = Matter.GROUND
	_trunk.collision_mask = 0
	_trunk.set_meta("tags", ["wood", "plant"])
	_trunk.set_meta("burns_by_itself", true)
	var shape := CollisionShape3D.new()
	var round_it := CylinderShape3D.new()
	round_it.radius = TRUNK * size
	round_it.height = 4.0 * size
	shape.shape = round_it
	shape.position.y = 1.5 * size
	_trunk.add_child(shape)
	add_child(_trunk)
	_step_aside(rider)


## Somebody who stands where the trunk is walks out of it, and then it is solid for them.
func _step_aside(someone: Player) -> void:
	if someone and Vector2(someone.global_position.x - global_position.x, someone.global_position.z - global_position.z).length() < TRUNK * size + 0.5:
		_passes = someone
		_trunk.add_collision_exception_with(someone)


## Snow lies on every leaf of it, and it stands still until it is warm.
func sleep() -> void:
	asleep = true
	_snow.clear()
	for n in _look.mesh.get_surface_count():
		var under := _look.mesh.surface_get_material(n).duplicate() as ShaderMaterial
		var snow := ShaderMaterial.new()
		snow.shader = load("res://magic/winter.gdshader")
		var leaves: Variant = under.get_shader_parameter("leaf_cards")
		if leaves is Texture2D:
			snow.set_shader_parameter("leaf_cards", leaves)
			snow.set_shader_parameter("has_cards", true)
		under.next_pass = snow
		_look.set_surface_override_material(n, under)
		_snow.append(snow)
	create_tween().tween_method(_let_it_lie, 0.0, 1.0, 0.6)


func _let_it_lie(share: float) -> void:
	for snow in _snow:
		snow.set_shader_parameter("lies", share)


func wake() -> void:
	if not asleep:
		return
	asleep = false
	var melts := create_tween()
	melts.tween_method(_let_it_lie, 1.0, 0.0, 1.5)
	melts.tween_callback(func() -> void:
		if not asleep:
			for n in _look.mesh.get_surface_count():
				_look.set_surface_override_material(n, null)
			_snow.clear())


func _physics_process(delta: float) -> void:
	if asleep:
		_since_look += delta
		if _since_look > LOOKS_EVERY:
			_since_look = 0.0
			if Matter.current.warmth_at(global_position + Vector3.UP * 0.3) > 0.3:
				wake()
	if _passes and is_instance_valid(_trunk) and Vector2(_passes.global_position.x - global_position.x, _passes.global_position.z - global_position.z).length() > TRUNK * size + 0.55:
		_trunk.remove_collision_exception_with(_passes)
		_passes = null


func _on_heated(at: Vector3) -> void:
	if _going or not _fires.is_empty() or not is_inside_tree() or at.distance_to(global_position + Vector3.UP * reach() * 0.5) > reach() + 0.6:
		return
	if asleep:
		# The snow goes first.
		wake()
		return
	for spot: Vector3 in BURNS_AT[kind]:
		var fire := Flecks.lasting("fire", to_global(spot * size), 1.5 if kind == "tree" else 1.0)
		Matter.current.add_child(fire)
		_fires.append(fire)
	var glow := Glow.new(Flame.LIGHT, 1.4, 6.0)
	glow.flickers = true
	glow.position = (BURNS_AT[kind][0] as Vector3) * size
	glow.name = "Glow"
	add_child(glow)
	await get_tree().create_timer(FIRE_SPREADS).timeout
	if _fires.is_empty() or not is_inside_tree():
		return
	# Whatever grows beside it catches too.
	Matter.current.heated.emit(global_position + Vector3.UP * 0.3)
	await get_tree().create_timer((BURNS_FOR[kind] as float) - FIRE_SPREADS).timeout
	if _fires.is_empty() or not is_inside_tree():
		return
	Matter.current.heat_spot({position = global_position, normal = Vector3.UP, collider = Matter.current.ground_body()}, 0.8)
	wither(0.7)


## Water puts it out, and it lives.
func _on_doused(at: Vector3, near_by: float) -> void:
	if _going or _fires.is_empty() or at.distance_to(global_position + Vector3.UP * reach() * 0.5) > reach() + near_by:
		return
	for fire in _fires:
		if is_instance_valid(fire):
			fire.finish()
	_fires.clear()
	if has_node("Glow"):
		get_node("Glow").queue_free()
	Matter.current.puff(global_position + Vector3.UP * reach(), Color("e8eef2"), 0.3)


## It shrinks back into the ground.
func wither(seconds := 1.5) -> void:
	if _going:
		return
	_going = true
	for fire in _fires:
		if is_instance_valid(fire):
			fire.finish()
	_fires.clear()
	var back := create_tween()
	back.tween_property(_look, "scale", Vector3.ONE * 0.02, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	back.tween_callback(queue_free)

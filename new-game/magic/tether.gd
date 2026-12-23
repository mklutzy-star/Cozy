class_name Tether
extends Node3D
## A vine from the detective's hand to what hangs in the air over them, as the string of a
## balloon. It hangs as a string does, and what it is tied to comes along when it is tight.

const SHADER := preload("res://magic/tether.gdshader")
## As many places along it as the shader has.
const POINTS := 14
const THICK := 0.017
const SIDES := 5
const STEPS := 40
const LEAVES := 9
## How hard it is pulled down, how much of its swing it loses, and how often it is made as
## long again as it is, each step.
const FALLS := 7.0
const LOSES := 0.05
const TIMES := 5
const GROWS_IN := 0.45

static var _shape: ArrayMesh

var someone: Player
## What it is tied to: a thing, or a stone.
var thing: Thing
var stone: Mound
var long := 2.5
var is_over := false

var _skin := ShaderMaterial.new()
var _points := PackedVector3Array()
var _before := PackedVector3Array()
var _part := MeshInstance3D.new()


func _ready() -> void:
	top_level = true
	transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _shape == null:
		_shape = _make()
	_skin.shader = SHADER
	_skin.set_shader_parameter("plants", load("res://magic/plants.png"))
	_skin.set_shader_parameter("grown", 0.0)
	_part.mesh = _shape
	_part.material_override = _skin
	add_child(_part)
	for n in POINTS:
		_points.append(_hand().lerp(_knot(), float(n) / (POINTS - 1)))
	_before = _points.duplicate()
	_show()
	create_tween().tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 0.0, 1.0, GROWS_IN)


func _hand() -> Vector3:
	return someone.model.right_hand.global_position


## Where it is tied on.
func _knot() -> Vector3:
	if is_instance_valid(stone):
		return stone.global_position + Vector3.DOWN * (Afloat.ROOTED + Afloat.BELLY * 0.7)
	if is_instance_valid(thing) and thing.is_inside_tree():
		return thing.middle() + Vector3.DOWN * thing.mesh.mesh.get_aabb().size.y * 0.45
	return _points[-1] if _points else Vector3.ZERO


## How far what hangs at a place is behind, over the ground: nothing while the vine is slack.
func pull(at: Vector3) -> Vector3:
	if is_over or not is_instance_valid(someone):
		return Vector3.ZERO
	var off := someone.global_position - at
	var flat := Vector3(off.x, 0.0, off.z)
	var up := _knot().y - _hand().y
	var slack := sqrt(maxf(long * long - up * up, 0.25)) * 0.92
	return flat.normalized() * maxf(flat.length() - slack, 0.0)


func finish() -> void:
	if is_over:
		return
	is_over = true
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("wither", share), 0.0, 1.0, 0.5)
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 1.0, 0.0, 0.35)
	goes.tween_callback(queue_free)


func _process(delta: float) -> void:
	if Matter.current.paused or not is_instance_valid(someone):
		return
	delta = minf(delta, 0.05)
	for n in range(1, POINTS):
		var now := _points[n]
		_points[n] += (now - _before[n]) * (1.0 - LOSES) + Vector3.DOWN * FALLS * delta * delta
		_before[n] = now
	var hand := _hand()
	# Once it is let go of at the top it falls out of the air.
	var knot := _points[-1] if is_over else _knot()
	var each := long / (POINTS - 1)
	# A tight one is as long as it has to be.
	each = maxf(each, hand.distance_to(knot) / (POINTS - 1))
	for time in TIMES:
		_points[0] = hand
		if not is_over:
			_points[-1] = knot
		for n in POINTS - 1:
			var off := _points[n + 1] - _points[n]
			var by := off * (0.5 * (1.0 - each / maxf(off.length(), 0.001)))
			_points[n] += by
			_points[n + 1] -= by
	_points[0] = hand
	if not is_over:
		_points[-1] = knot
	_show()


func _show() -> void:
	_skin.set_shader_parameter("points", _points)
	var box := AABB(_points[0], Vector3.ZERO)
	for point in _points:
		box = box.expand(point)
	_part.custom_aabb = box.grow(0.3)


## A tube and leaves, which the shader puts along the vine. UV.y is how far along, UV2.x is 1
## for a leaf, and UV2.y its own number.
static func _make() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in STEPS:
		for side in SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var turn := TAU * (side + corner.x) / SIDES
				tool.set_uv(Vector2(float(side + corner.x) / SIDES, float(step + corner.y) / STEPS))
				tool.set_uv2(Vector2.ZERO)
				tool.set_normal(Vector3(cos(turn), 0.0, sin(turn)))
				tool.add_vertex(Vector3(cos(turn), 0.0, sin(turn)) * THICK)
	for leaf in LEAVES:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(Vector2(corner.x, 1.0 - corner.y))
			tool.set_uv2(Vector2(1.0, float(leaf + 1) / (LEAVES + 1)))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(corner.x - 0.5, corner.y, leaf))
	return tool.commit()

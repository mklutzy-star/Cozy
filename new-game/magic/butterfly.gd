class_name Butterfly
extends MeshInstance3D
## A butterfly that comes to what Quicken grows. It goes from flower to flower,
## flees from anyone in a hurry, and settles on the detective's hat if they stand
## still for long enough.

const ACROSS := 0.27
const SPEED := 1.3
const FLEES_WITHIN := 1.3
## Seconds of standing still before it trusts the detective.
const TRUSTS_AFTER := 5.0

static var _wings: ArrayMesh
## Only one at a time sits on the hat.
static var _on_hat: Butterfly

var garden: Growth
var player: Player
var wing := 18
## The tops of the flowers.
var perches: Array[Vector3] = []

var _skin := ShaderMaterial.new()
var _speed := Vector3.ZERO
var _goal := Vector3.ZERO
var _rest := 0.0
var _time := randf() * 20.0
var _phase := 0.0
var _beat := 1.0
var _still := 0.0
var _comes_in := randf_range(1.0, 2.5)


func _ready() -> void:
	if _wings == null:
		_wings = _build()
	mesh = _wings
	_skin.shader = load("res://magic/butterfly.gdshader")
	_skin.set_shader_parameter("plants", load("res://magic/plants.png"))
	_skin.set_shader_parameter("wing", float(wing))
	material_override = _skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	# It comes from somewhere out of sight.
	global_position = garden.global_position + Vector3(randf_range(-5, 5), randf_range(2.5, 4.0), randf_range(-5, 5))
	_choose()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	_comes_in -= delta
	if _comes_in > 0.0:
		return
	visible = true
	_still = _still + delta if player.velocity.length() < 0.2 and not player.busy else 0.0
	var to_player := global_position - (player.global_position + Vector3.UP)
	if _still <= 0.0 and to_player.length() < FLEES_WITHIN:
		if _on_hat == self:
			_on_hat = null
		_rest = 0.0
		_goal = garden.global_position + Vector3(to_player.x, 0, to_player.z).normalized() * randf_range(1.5, 3.0) + Vector3.UP * randf_range(1.4, 2.4)
	if _on_hat == self:
		_goal = _hat()
	var way := _goal - global_position
	if _rest > 0.0 and way.length() < 0.3:
		_rest -= delta
		_speed = Vector3.ZERO
		global_position = _goal
		if _rest <= 0.0:
			if _on_hat == self:
				_on_hat = null
				_still = 0.0
			_choose()
	else:
		# It never flies straight.
		var wander := Vector3(sin(_time * 5.3) + sin(_time * 2.1), 1.5 * sin(_time * 8.7), cos(_time * 4.7) + cos(_time * 2.9)) * minf(way.length(), 0.8) * 0.8
		_speed = _speed.lerp(way.limit_length(1.0) * SPEED + wander, minf(delta * 4.0, 1.0))
		global_position += _speed * delta
		if way.length() < 0.07:
			_rest = randf_range(2.0, 5.0) if _on_hat != self else randf_range(6.0, 12.0)
	var resting := _rest > 0.0 and _speed == Vector3.ZERO
	_beat = move_toward(_beat, 0.0 if resting else 1.0, delta * 5.0)
	_phase += delta * lerpf(2.2, 34.0, _beat)
	_skin.set_shader_parameter("beat", _beat)
	_skin.set_shader_parameter("phase", _phase)
	if Vector2(_speed.x, _speed.z).length() > 0.15:
		basis = basis.slerp(Basis(Vector3.UP, atan2(-_speed.x, -_speed.z)), minf(delta * 6.0, 1.0)).orthonormalized()


func _choose() -> void:
	_goal = perches.pick_random() if perches else garden.global_position + Vector3.UP * 0.6
	if _still > TRUSTS_AFTER and _on_hat == null and player.global_position.distance_to(global_position) < 4.0:
		_on_hat = self
		_goal = _hat()


func _hat() -> Vector3:
	return player.model.crown()


static func _build() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.set_uv2(Vector2(side, 0))
			tool.add_vertex(Vector3(corner.x * side * 0.5, 0, corner.y - 0.55) * ACROSS)
	return tool.commit()

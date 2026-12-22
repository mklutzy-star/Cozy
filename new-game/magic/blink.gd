class_name Blink
extends MeshInstance3D
## The look of a Flash: everything a spell has, gone in half a second.

const FRAMES := 16.0
const A_SECOND := 24.0

var _paint := ShaderMaterial.new()


func _init(words: Dictionary, across := 2.6) -> void:
	mesh = QuadMesh.new()
	scale = Vector3.ONE * across
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_paint.shader = load("res://magic/blink.gdshader")
	_paint.set_shader_parameter("color", words.color)
	_paint.set_shader_parameter("pale", words.pale)
	material_override = _paint


func _ready() -> void:
	var go := create_tween()
	go.tween_method(func(frame: float) -> void: _paint.set_shader_parameter("frame", frame), 0.0, FRAMES, FRAMES / A_SECOND)
	go.tween_callback(queue_free)

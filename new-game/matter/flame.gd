class_name Flame
extends Node3D
## A flat two-tone flame with a warm light.

const OUTER := Color("ff9a4a")
const INNER := Color("ffd27a")
## The Compatibility renderer allows 8 lights on a mesh; keep well under it.
const MOST_LIGHTS := 4

static var _lights := 0

## Height in metres.
var tall := 0.06
var _tongues: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _time := randf() * 10.0


func _ready() -> void:
	for n in 4:
		var tongue := MeshInstance3D.new()
		tongue.mesh = Shapes.leaf()
		var material := Shapes.flat(INNER if n == 3 else OUTER)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		material.billboard_keep_scale = true
		material.render_priority = 1 if n == 3 else 0
		tongue.material_override = material
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tongue.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(tongue)
		_tongues.append(tongue)
	if _lights < MOST_LIGHTS:
		_lights += 1
		_light = OmniLight3D.new()
		_light.light_color = Color("ffb066")
		_light.omni_range = 3.5
		_light.position.y = tall
		add_child(_light)


func _exit_tree() -> void:
	if _light and is_queued_for_deletion():
		_lights -= 1
		_light = null


func _process(delta: float) -> void:
	_time += delta
	for n in 4:
		var sway := sin(_time * (7.0 + n * 1.7) + n * 2.1)
		var inner := n == 3
		_tongues[n].position = Vector3((n - 1) * tall * 0.16 if not inner else 0.0, 0, tall * 0.02 * n)
		_tongues[n].scale = Vector3(1.0, 0.8 + 0.2 * sway, 1.0) * tall * (0.55 if inner else [0.7, 1.0, 0.75][n])
	if _light:
		_light.light_energy = 1.3 + 0.2 * sin(_time * 9.0)

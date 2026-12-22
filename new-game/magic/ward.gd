class_name Ward
extends AnimatableBody3D
## Something made of light that nothing gets through. Rings run over it from
## wherever it is touched.

const SPARKS := Color("e9f1ff")
## How many rings can run at once, and for how many seconds.
const RINGS := 4
const RINGS_FOR := 1.2

## The materials that show the rings.
var skins: Array[ShaderMaterial] = []

var _touches := PackedVector4Array()
var _force := Vector4.ZERO
var _next := 0


func _init() -> void:
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0
	_touches.resize(RINGS)
	_touches.fill(Vector4(0, 0, 0, RINGS_FOR))


## Something hits it here, softly at 0.2 and hard at 1.
func touched(at: Vector3, force := 0.6) -> void:
	var here := global_transform.affine_inverse() * at
	for touch in _touches:
		# Something leaning on it doesn't ring it over and over.
		if touch.w < 0.3 and here.distance_to(Vector3(touch.x, touch.y, touch.z)) < 0.4:
			return
	_touches[_next] = Vector4(here.x, here.y, here.z, 0.0)
	_force[_next] = force
	_next = (_next + 1) % RINGS
	if force > 0.4:
		get_parent().add_child(Shapes.sparks(at, SPARKS, int(12 * force), 2.2 * force, 0.45, 0.026, 2.0))


func _process(delta: float) -> void:
	for n in RINGS:
		_touches[n].w += delta
	for skin in skins:
		skin.set_shader_parameter("touches", _touches)
		skin.set_shader_parameter("force", _force)

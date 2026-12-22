class_name MudPrints
extends MultiMeshInstance3D
## The footprints in mud. Each of them stays until the mud is gone from there, or water has
## come to it and washed it away.

const MOST := 160
## Seconds between two looks at whether there is still mud, and to fade.
const LOOKS := 0.5
const SOLE := Vector2(0.21, 0.42)

var _water: Water
var _places: Array[Transform3D] = []
var _sides: Array[int] = []
var _left: Array[float] = []
var _since := 0.0


func _init(water: Water) -> void:
	_water = water
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var flat := PlaneMesh.new()
	flat.size = SOLE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = flat
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	var paint := ShaderMaterial.new()
	paint.shader = load("res://matter/mud_prints.gdshader")
	# Over the mud, which is see-through at its edges.
	paint.render_priority = 1
	material_override = paint


## `side` is 1 for a left foot.
func add(place: Transform3D, side: int) -> void:
	if _places.size() >= MOST:
		_places.pop_front()
		_sides.pop_front()
		_left.pop_front()
	_places.append(place)
	_sides.append(side)
	_left.append(1.0)
	_lay()


func _physics_process(delta: float) -> void:
	_since += delta
	if _places.is_empty() or _since < LOOKS:
		return
	for n in range(_places.size() - 1, -1, -1):
		_left[n] = 1.0 if _water.is_mud(_places[n].origin) else _left[n] - _since
		if _left[n] <= 0.0:
			_places.remove_at(n)
			_sides.remove_at(n)
			_left.remove_at(n)
	_since = 0.0
	_lay()


func _lay() -> void:
	multimesh.visible_instance_count = _places.size()
	for n in _places.size():
		var place := _places[n]
		place.origin.y = _water.top_at(place.origin) + 0.01
		multimesh.set_instance_transform(n, place)
		multimesh.set_instance_custom_data(n, Color(_sides[n], _left[n], 0, 0))

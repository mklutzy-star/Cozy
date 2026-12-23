class_name MudPrints
extends MultiMeshInstance3D
## The footprints in mud. Each of them stays until the mud is gone from there, or water has
## come to it and washed it away. While the mud is frozen, nothing changes them.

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
	_lay_out(self, MOST)
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	multimesh.visible_instance_count = 0


## Prints that stay as they are, in something else than mud. `tones` are what they are drawn
## in: the sole, its nails, the side that catches the sun and the side that doesn't.
static func kept(places: Array[Transform3D], sides: Array[int], tones: Array[Color]) -> MultiMeshInstance3D:
	var made := MultiMeshInstance3D.new()
	_lay_out(made, places.size())
	var paint := made.material_override as ShaderMaterial
	for n in 4:
		paint.set_shader_parameter(["sole_tone", "nail_tone", "lit_tone", "dark_tone"][n], tones[n])
	for n in places.size():
		made.multimesh.set_instance_transform(n, places[n])
		made.multimesh.set_instance_custom_data(n, Color(sides[n], 1.0, 0, 0))
	return made


static func _lay_out(on: MultiMeshInstance3D, count: int) -> void:
	on.top_level = true
	on.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flat := PlaneMesh.new()
	flat.size = SOLE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = flat
	many.instance_count = count
	on.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = load("res://matter/mud_prints.gdshader")
	# Over the mud, which is see-through at its edges.
	paint.render_priority = 1
	on.material_override = paint


## Takes out those that are within reach of a spot, for something that keeps them: how each
## lies, and which foot it was.
func take(at: Vector3, reach: float, places: Array[Transform3D], sides: Array[int]) -> void:
	for n in range(_places.size() - 1, -1, -1):
		if _places[n].origin.distance_to(at) < reach:
			places.append(_places[n])
			sides.append(_sides[n])
			_places.remove_at(n)
			_sides.remove_at(n)
			_left.remove_at(n)
	_lay()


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
		var at := _places[n].origin
		_left[n] = 1.0 if _water.is_mud(at) or _water.is_hard_mud(at) else _left[n] - _since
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

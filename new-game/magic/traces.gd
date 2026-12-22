class_name Traces
extends MultiMeshInstance3D
## The old footprints that the light of a spell falls on, or its dust. They are drawn all at
## once, and their shader works out how much each of them gets.

const MOST := 500
## The most lights that it can tell apart, and seconds between two looks at which prints
## are near one.
const LAMPS := 8
const LOOKS := 0.2
## Nobody has to look for prints that they have only just made. In moments of PastSteps.
const FRESH := 30
## Prints further off than this aren't drawn.
const SEEN_FROM := 60.0
## How big one is drawn, and the light that stands on it.
const SOLE := Vector2(0.19, 0.40)
const RISES := Vector2(0.22, 0.42)

static var current: Traces

var _since := INF
var _paint := ShaderMaterial.new()


## There is one of these in the world, from the first light on.
static func wake(world: Node3D) -> void:
	if not is_instance_valid(current):
		current = Traces.new()
		world.add_child(current)


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _mesh()
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	_paint.shader = load("res://magic/look/traces.gdshader")
	material_override = _paint


## A sole flat on the ground, and a sheet that stands on it.
static func _mesh() -> ArrayMesh:
	var join := SurfaceTool.new()
	join.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stands: bool in [false, true]:
		var half := (RISES if stands else SOLE) / 2.0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			join.set_normal(Vector3.UP)
			join.set_uv(corner * 0.5 + Vector2(2.5 if stands else 0.5, 0.5))
			join.add_vertex(Vector3(corner.x * half.x, half.y * (1.0 - corner.y), 0) if stands else Vector3(corner.x * half.x, 0, corner.y * half.y))
	return join.commit()


func _process(delta: float) -> void:
	var lights := _lights()
	visible = not lights.is_empty()
	if not visible:
		_since = INF
		return
	var ends := PackedVector4Array()
	var starts := PackedVector4Array()
	for light in lights:
		var at := light.global_position
		ends.append(Vector4(at.x, at.y, at.z, light.now()))
		starts.append(Vector4(light.from.x, light.from.y, light.from.z, _style(light)))
	_paint.set_shader_parameter("lamps", ends)
	_paint.set_shader_parameter("starts", starts)
	_paint.set_shader_parameter("many", lights.size())
	_since += delta
	if _since > LOOKS:
		_since = 0.0
		_lay(lights)


## How they are drawn there: golden for light, pale where there is dark in it, and chalky in
## dust, which only shows old ones with Strength.
static func _style(light: Aura) -> float:
	if light is Dust:
		return 2.0 if light.power < Dust.SHARP else 3.0
	return 1.0 if (light as Shine).is_memory else 0.0


## The ones that are there now, the nearest first if there are too many.
func _lights() -> Array[Aura]:
	var lights: Array[Aura] = []
	lights.assign(Shine.all)
	lights.append_array(Dust.all)
	lights = lights.filter(func(one: Aura) -> bool: return one.grown > 0.0 and not Darkness.covers(one.global_position))
	var eye := get_viewport().get_camera_3d()
	if lights.size() > LAMPS and eye:
		var here := eye.global_position
		lights.sort_custom(func(a: Aura, b: Aura) -> bool: return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
		lights.resize(LAMPS)
	return lights


## Every print near one of them.
func _lay(lights: Array[Aura]) -> void:
	var eye := get_viewport().get_camera_3d()
	var here := eye.global_position if eye else Vector3.ZERO
	var laid := 0
	for steps in PastSteps.all:
		var last := steps.spots.size() - FRESH
		for n in range(steps.footprints.size() - 1, -1, -1):
			if laid >= MOST:
				break
			var at := steps.footprints[n].origin
			if steps.moments[n] > last or at.distance_to(here) > SEEN_FROM or not lights.any(func(light: Aura) -> bool: return Geometry3D.get_closest_point_to_segment(at, light.from, light.global_position).distance_to(at) < light.reach + 0.5):
				continue
			multimesh.set_instance_transform(laid, steps.footprints[n])
			multimesh.set_instance_custom_data(laid, Color(fposmod(n * 0.045, 1.0), steps.sides[n], float(last - steps.moments[n]) / PastSteps.MOST, 0))
			laid += 1
	multimesh.visible_instance_count = laid

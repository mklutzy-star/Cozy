class_name Crater
extends Left
## A hole that a blast has torn in the ground, with a rim of clods round it and embers in it
## for a while. The ground of the island is one shape with squares wider than this, so the
## hole is there for the eye alone: the ground isn't drawn inside it, a bowl is, and whoever
## stands in it is drawn as much lower as the bowl is deep there. Ground that a spell brings
## up in it fills it again.
##
## A floor is too thin for one, and only gets scorched.

## How deep it is under the ground, in metres, and how wide from the middle.
var deep := 0.35
var made_of: Array = ["soil"]

## The bowl goes on this far beyond the hole, as a share of it, and its rim is this high.
const GOES_TO := 1.42
const RIM := 0.075
const RIM_AT := 1.1
const SIDES := 22
## Clods that lie round it.
const CLODS := 11
## Seconds that it smoulders, and seconds to fill.
const SMOULDERS := 20.0
const FILLS_IN := 0.8
## Height over the ground from which nothing sinks into it any more.
const FALLS_IN := 0.4

var _skin := ShaderMaterial.new()
var _bowl := MeshInstance3D.new()
var _smoke: Flecks
var _glow: Glow
var _age := 0.0
## What is drawn lower now, because it lies in it.
var _low: Array[Thing] = []


## Tears one open where a spell has landed. False where the ground isn't the island's own.
static func dig(spot: Acts.Spot, its_deep: float, wide: float) -> bool:
	var ground := _under_stones(spot.at)
	if ground.is_empty() or ground.collider != Matter.current.ground_body() or ground.normal.y < 0.6 or Matter.current.water_top(ground.position) > ground.position.y:
		return false
	var there := Left.at_spot(ground.position, "hole") as Crater
	if there and there.global_position.distance_to(ground.position) < there.reach * 0.7:
		# It goes deeper, and no wider than it has to.
		its_deep = minf(there.deep + its_deep * 0.5, 0.8)
		wide = maxf(wide, there.reach)
		ground = Matter.current.ray(there.global_position + Vector3.UP, there.global_position + Vector3.DOWN, Matter.GROUND)
		there.is_over = true
		there.queue_free()
		if ground.is_empty():
			return false
	var hole := Crater.new()
	hole.what = "hole"
	hole.deep = its_deep
	hole.reach = wide
	hole.high = 0.5
	hole.caster = spot.caster
	hole.made_of = Tags.solid(Matter.current.tags_on(ground))
	hole.position = ground.position
	spot.world.add_child(hole)
	return true


## The ground below a place, and not the melted rock or the stone that lies on it there.
static func _under_stones(at: Vector3) -> Dictionary:
	var past: Array[RID] = []
	for n in 5:
		var under := Matter.current.ray(at + Vector3.UP * 0.4, at + Vector3.DOWN * 3.0, Matter.GROUND, past)
		if under.is_empty() or not under.collider is Mound:
			return under
		past.append(under.rid)
	return {}


## How much lower than the ground a place is, in metres. 0 where there is no hole.
static func depth_at(at: Vector3) -> float:
	var most_deep := 0.0
	for left in Left.all:
		var hole := left as Crater
		if hole:
			most_deep = maxf(most_deep, hole._depth(at))
	return most_deep


func _depth(at: Vector3) -> float:
	var off := at - global_position
	var far := Vector2(off.x, off.z).length() / reach
	return deep * (1.0 - far * far) * _bowl.scale.y if far < 1.0 and absf(off.y) < 1.0 else 0.0


## It is what the ground is.
func tags() -> Array:
	return made_of


func most() -> int:
	return 8


func _begin() -> void:
	_bowl.mesh = _shape()
	_skin.shader = load("res://magic/crater.gdshader")
	_skin.set_shader_parameter("wide", reach)
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_skin.set_shader_parameter("stony", 1.0 if made_of.has("stone") else 0.0)
	_bowl.material_override = _skin
	add_child(_bowl)
	_open_the_ground()
	_smoke = Flecks.lasting("smoulders", global_position + Vector3.DOWN * deep * 0.6, reach / 0.75)
	add_child(_smoke)
	_glow = Glow.new(Color("ff7a33"), 1.1, 2.4 + reach)
	_glow.position.y = 0.15
	add_child(_glow)


## All the holes there are, for the ground to be left open there.
static func _open_the_ground() -> void:
	var holes := PackedVector3Array()
	for left in Left.all:
		if left is Crater and not left.is_queued_for_deletion():
			holes.append(Vector3(left.global_position.x, left.global_position.z, left.reach))
	Matter.current.leave_open(holes)


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	var hot := clampf(1.0 - _age / SMOULDERS, 0.0, 1.0)
	_skin.set_shader_parameter("hot", hot)
	if _glow:
		_glow.energy = 1.1 * hot
	if hot < 0.35 and _smoke:
		_smoke.finish()
		_smoke = null
	if hot <= 0.0 and _glow:
		_glow.queue_free()
		_glow = null


## What lies in it is seen to lie in it.
func _physics_process(_delta: float) -> void:
	for thing in _low:
		if is_instance_valid(thing) and thing.is_inside_tree():
			thing.look.position = Vector3.ZERO
	_low.clear()
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.look.get_parent() != thing:
			continue
		var down := _depth(thing.global_position) * (1.0 - clampf((thing.global_position.y - global_position.y - 0.1) / FALLS_IN, 0.0, 1.0))
		if down > 0.005:
			thing.look.global_position = thing.global_position + Vector3.DOWN * down
			_low.append(thing)


func _exit_tree() -> void:
	super()
	for thing in _low:
		if is_instance_valid(thing) and thing.look.get_parent() == thing:
			thing.look.position = Vector3.ZERO
	if Matter.current and Matter.current.is_inside_tree():
		_open_the_ground()


## It fills from below.
func _end() -> void:
	if _smoke:
		_smoke.finish()
	var fill := create_tween()
	fill.tween_property(_bowl, "scale:y", 0.02, FILLS_IN).set_trans(Tween.TRANS_SINE)
	fill.tween_callback(queue_free)


## A bowl that lies on the ground as it is there, with a rim, and clods all round.
func _shape() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	var rings: Array[float] = [0.0, 0.3, 0.55, 0.78, 0.94, 1.02, RIM_AT, 1.24, GOES_TO]
	var points: Array[PackedVector3Array] = []
	for far in rings:
		var row := PackedVector3Array()
		for n in SIDES:
			var out := Vector2.from_angle(TAU * n / SIDES) * far * reach
			var rough := dice.randf_range(-0.02, 0.02) if far > 0.0 and far < 0.9 else 0.0
			var bump := RIM * exp(-pow((far - RIM_AT) / 0.12, 2.0)) * dice.randf_range(0.55, 1.35)
			var sinks := -deep * (1.0 - far * far) if far < 1.0 else 0.0
			row.append(Vector3(out.x, _slope(out) + sinks + bump + rough + (0.004 if far > 1.0 else 0.0), out.y))
		points.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for k in rings.size() - 1:
		for n in SIDES:
			var next := (n + 1) % SIDES
			for corner: Vector2i in [Vector2i(k, n), Vector2i(k + 1, n), Vector2i(k + 1, next)]:
				_corner(tool, points[corner.x][corner.y], 0.0)
			if k > 0:
				for corner: Vector2i in [Vector2i(k, n), Vector2i(k + 1, next), Vector2i(k, next)]:
					_corner(tool, points[corner.x][corner.y], 0.0)
	for n in CLODS:
		var out := Vector2.from_angle(TAU * n / CLODS + dice.randf_range(-0.3, 0.3)) * reach * dice.randf_range(0.98, 1.5)
		var size := dice.randf_range(0.035, 0.085)
		_clod(tool, Vector3(out.x, _slope(out) + size * 0.3, out.y), size, dice)
	tool.generate_normals()
	return tool.commit()


## How much higher the ground is there than in the middle.
func _slope(out: Vector2) -> float:
	var at := global_position + Vector3(out.x, 0.0, out.y)
	return Matter.current.ground_height(at) - global_position.y


## UV is in metres from the middle, and UV2.x is 1 for a clod.
func _corner(tool: SurfaceTool, at: Vector3, clod: float) -> void:
	tool.set_uv(Vector2(at.x, at.z))
	tool.set_uv2(Vector2(clod, 0.0))
	tool.add_vertex(at)


func _clod(tool: SurfaceTool, at: Vector3, size: float, dice: RandomNumberGenerator) -> void:
	var turned := Basis.from_euler(Vector3(dice.randf() * 0.7, dice.randf() * TAU, dice.randf() * 0.7)).scaled(Vector3(1.3, 0.8, 1.0) * size)
	for way in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[way] = side
			var one := Vector3.ZERO
			one[(way + 1) % 3] = 1.0
			var two := out.cross(one)
			# The outside of a face is where its corners go round clockwise.
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_corner(tool, at + turned * (out + one * corner.x + two * corner.y) * 0.5, 1.0)

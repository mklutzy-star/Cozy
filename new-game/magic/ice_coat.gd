class_name IceCoat
extends Node3D
## A coat of clear ice round something, with icicles under it. In its last seconds it drips and
## gets thinner, and then what is left of it cracks off.

const SHADER := preload("res://magic/ice_coat.gdshader")
## How many sides it has, and how high up each of its rings is, as a share of all of it.
const SIDES := 10
const RINGS: Array[float] = [0.0, 0.1, 0.34, 0.62, 0.86, 1.0]
## How thick it is on something small, in metres, and how much that differs from place to
## place. On a big stone it is up to so many times as thick.
const THICK := 0.03
const LUMPS := 0.022
const THICKER := 2.2
const ICICLES := 7
const LONG := Vector2(0.05, 0.19)
const COMES_IN := 0.4
const MELTS_IN := 7.0
## Seconds from one drop to the next while it melts.
const DRIPS := 0.35

var spell: LastingSpell

var _skin := ShaderMaterial.new()
var _part := MeshInstance3D.new()
var _box := AABB()
var _since := 0.0
var _going := false


## Puts one on a thing or a stone, for as long as this clock goes. One that has a coat gets a
## new one.
static func put_on(what: Node3D, its_mesh: Mesh, clock: LastingSpell) -> IceCoat:
	var before := what.get_node_or_null("IceCoat") as IceCoat
	if before:
		what.remove_child(before)
		before.queue_free()
	var coat := IceCoat.new()
	coat.name = "IceCoat"
	coat.spell = clock
	coat._part.mesh = coat._shape(its_mesh)
	what.add_child(coat)
	if what is Thing:
		(what as Thing).iced = true
	return coat


static func on(what: Node3D) -> IceCoat:
	return what.get_node_or_null("IceCoat") as IceCoat


func _ready() -> void:
	_skin.shader = SHADER
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_skin.set_shader_parameter("melted", 1.0)
	_part.material_override = _skin
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_part)
	create_tween().tween_method(_melt_by, 1.0, 0.0, COMES_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	spell.join(self)
	spell.ended.connect(crack)


func _melt_by(share: float) -> void:
	_skin.set_shader_parameter("melted", share)


func _process(delta: float) -> void:
	if Matter.current.paused or _going or not is_instance_valid(spell) or spell.left() > MELTS_IN:
		return
	_melt_by(0.75 * (1.0 - spell.left() / MELTS_IN))
	_since += delta
	if _since > DRIPS:
		_since = 0.0
		var out := Vector2.from_angle(randf() * TAU) * _box.size.x * 0.35
		var foot := global_transform * (_box.get_center() + Vector3(out.x, -_box.size.y * 0.5, out.y))
		Matter.current.water.add_drop(foot, Vector3.ZERO, 0.004)


## A fire is at it: it is gone at once, in steam and drops.
func thaw() -> void:
	if _going:
		return
	_going = true
	var at := global_transform * _box.get_center()
	Matter.current.add_child(Flecks.burst("hiss", at, clampf(_box.size.length(), 0.5, 1.5)))
	for n in 10:
		Matter.current.water.add_drop(at + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _box.size * 0.8, Vector3(randf() - 0.5, 0.5, randf() - 0.5), 0.02)
	create_tween().tween_method(_melt_by, 0.3, 1.0, 0.35)
	get_tree().create_timer(0.36, false).timeout.connect(_leave)


## It cracks, and falls off in splinters.
func crack() -> void:
	if _going:
		return
	_going = true
	var at := global_transform * _box.get_center()
	Matter.current.add_child(Flecks.burst("chips, earth as ice, stone as ice", at + Vector3.DOWN * 0.2, clampf(_box.size.length() * 0.8, 0.5, 1.5)))
	_leave()


func _leave() -> void:
	if is_instance_valid(spell):
		spell.part(self)
	if get_parent() is Thing:
		(get_parent() as Thing).iced = false
	queue_free()


# --- Its shape ----------------------------------------------------------------------------------

## A lump with flat faces, everywhere a little further out than what is in it.
func _shape(its_mesh: Mesh) -> ArrayMesh:
	var corners := (its_mesh.create_convex_shape(true, true) as ConvexPolygonShape3D).points
	_box = its_mesh.get_aabb()
	var middle := _box.get_center()
	var dice := RandomNumberGenerator.new()
	dice.seed = corners.size()
	var times := clampf(_box.size.length() / 0.6, 1.0, THICKER)
	var lowest := INF
	var highest := -INF
	for corner in corners:
		lowest = minf(lowest, corner.y)
		highest = maxf(highest, corner.y)
	var rings: Array[PackedVector3Array] = []
	for share in RINGS:
		var y := _box.position.y + _box.size.y * share
		var round_it := _cut(corners, clampf(y, lowest + 0.001, highest - 0.001))
		var ring := PackedVector3Array()
		for n in SIDES:
			var way := Vector2.from_angle(TAU * (n + 0.5 * (RINGS.find(share) % 2)) / SIDES)
			var far := 0.012
			for place in round_it:
				far = maxf(far, (place - Vector2(middle.x, middle.z)).dot(way))
			# The middle of a side is nearer than its corners.
			far = far / cos(PI / SIDES) + (THICK + dice.randf() * LUMPS) * times
			if share == 0.0 or share == 1.0:
				far -= THICK * times * 0.7
			ring.append(Vector3(middle.x + way.x * far, y + ((share - 0.5) * 2.0 * THICK + dice.randf_range(-0.3, 0.3) * LUMPS) * times, middle.z + way.y * far))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for r in rings.size() - 1:
		var shift := r % 2
		for n in SIDES:
			var next := (n + 1) % SIDES
			var low := rings[r]
			var up := rings[r + 1]
			# The rings are turned half a side against each other, so that all its faces are triangles.
			if shift == 0:
				_face(tool, low[n], low[next], up[n])
				_face(tool, up[n], low[next], up[next])
			else:
				_face(tool, low[n], low[next], up[next])
				_face(tool, low[n], up[next], up[n])
	var top := Vector3(middle.x, _box.end.y + THICK * times * 1.6, middle.z)
	var foot := Vector3(middle.x, _box.position.y - THICK * times * 1.6, middle.z)
	for n in SIDES:
		var next := (n + 1) % SIDES
		_face(tool, rings[-1][n], rings[-1][next], top)
		_face(tool, rings[0][next], rings[0][n], foot)
	for n in ICICLES:
		var at := rings[0][dice.randi() % SIDES].lerp(foot, dice.randf_range(0.05, 0.6)) + Vector3.UP * 0.02
		_icicle(tool, at, dice.randf_range(LONG.x, LONG.y) * times, dice.randf_range(0.014, 0.024) * times)
	tool.generate_normals()
	return tool.commit()


## What a level cut through a lump looks like, this high up: places round it, and in it.
static func _cut(corners: PackedVector3Array, y: float) -> PackedVector2Array:
	var places := PackedVector2Array()
	for one in corners:
		if one.y > y:
			continue
		for other in corners:
			if other.y >= y and other.y - one.y > 0.0001:
				var at := one.lerp(other, (y - one.y) / (other.y - one.y))
				places.append(Vector2(at.x, at.z))
	return places


## COLOR says how many metres a place is from each side of a face, so that its edges can be
## drawn, and a number that each face has for itself.
func _face(tool: SurfaceTool, one: Vector3, other: Vector3, third: Vector3) -> void:
	var places: Array[Vector3] = [one, other, third]
	var twice := (other - one).cross(third - one).length()
	var own := randf()
	for n in 3:
		var from_side := minf(twice / maxf(places[(n + 1) % 3].distance_to(places[(n + 2) % 3]), 0.001), 1.0)
		tool.set_color(Color(from_side if n == 0 else 0.0, from_side if n == 1 else 0.0, from_side if n == 2 else 0.0, own))
		tool.set_uv(Vector2(places[n].x + places[n].z * 0.7, places[n].y))
		tool.set_uv2(Vector2.ZERO)
		tool.add_vertex(places[n])


## UV2 says how long it is, and how far down it a corner is.
func _icicle(tool: SurfaceTool, at: Vector3, long: float, wide: float) -> void:
	for n in 4:
		var one := Vector3(cos(TAU * n / 4.0), 0.0, sin(TAU * n / 4.0)) * wide
		var other := Vector3(cos(TAU * (n + 1) / 4.0), 0.0, sin(TAU * (n + 1) / 4.0)) * wide
		for corner: Array in [[at + other, Color(1, 0, 0), 0.0], [at + Vector3.DOWN * long, Color(0, 1, 0), 1.0], [at + one, Color(0, 0, 1), 0.0]]:
			var place: Vector3 = corner[0]
			tool.set_color(corner[1])
			tool.set_uv(Vector2(place.x, place.y))
			tool.set_uv2(Vector2(long, corner[2]))
			tool.add_vertex(place)

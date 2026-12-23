class_name Roots
extends Left
## Roots that have closed round what a magnet stone caught, and hold it there for good. Nobody
## can take it, and no magic but fire gets it loose.

const SHADER := preload("res://magic/roots.gdshader")
## How thick a root is where it comes out of the ground, and at its end, in metres.
const THICK := Vector2(0.036, 0.013)
const SIDES := 6
const STEPS := 18
const GROWS_IN := 1.1
const BURNS_IN := 1.0
## Roots grow a little off what they hold.
const OFF := 0.028
const LEAVES := 7

var stone: Mound

var _things: Array[Thing] = []
var _skin := ShaderMaterial.new()
var _plants: ShaderMaterial
var _age := 0.0


## Everything that this stone holds, held for good. False if it holds nothing.
static func close_round(spot: Acts.Spot, magnet: MagnetStone) -> bool:
	if magnet.held().is_empty():
		return false
	var roots := Roots.new()
	roots.what = "roots"
	roots.caster = spot.caster
	roots.stone = magnet.mound
	roots._things = magnet.held()
	roots.reach = magnet.mound.wide + 0.7
	roots.high = magnet.mound.tall + 0.6
	roots.position = Vector3(magnet.mound.global_position.x, magnet.mound.top - magnet.mound.tall, magnet.mound.global_position.z)
	spot.world.add_child(roots)
	for thing in roots._things:
		magnet.give_up(thing)
	return true


func holds(at: Vector3) -> bool:
	return _things.any(func(thing: Variant) -> bool: return is_instance_valid(thing) and (thing as Thing).is_inside_tree() and (thing as Thing).gap_to(at) < 0.12)


func _begin() -> void:
	_skin.shader = SHADER
	_skin.set_shader_parameter("plants", load("res://magic/plants.png"))
	_plants = Growth.skin()
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	for thing in _things:
		thing.facts.rooted = true
		thing.freeze = true
		var part := MeshInstance3D.new()
		part.mesh = _round(thing, places, customs)
		part.material_override = _skin
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	add_child(Growth.cards(places, customs, _plants))
	create_tween().tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 0.0, 1.0, GROWS_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Matter.current.heated.connect(_on_heated)


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	_plants.set_shader_parameter("now", _age)
	if not is_over and not (is_instance_valid(stone) and Mound.all.has(stone)):
		# The stone has gone from between them.
		finish()


func _on_heated(at: Vector3) -> void:
	if holds(at) or at.distance_to(global_position + Vector3.UP * high * 0.4) < reach * 0.6:
		burn()


## Fire takes them, and what they held falls.
func burn() -> void:
	if is_over:
		return
	for thing: Variant in _things:
		if is_instance_valid(thing) and (thing as Thing).is_inside_tree():
			Matter.current.add_child(Flecks.burst("hit fire", (thing as Thing).middle(), 0.5))
	finish()


func _end() -> void:
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void:
		_skin.set_shader_parameter("burnt", share)
		_plants.set_shader_parameter("burnt", share), 0.0, 1.0, BURNS_IN * 0.5)
	goes.tween_callback(func() -> void:
		for thing: Variant in _things:
			if is_instance_valid(thing):
				(thing as Thing).facts.erase("rooted")
				(thing as Thing).freeze = false
				(thing as Thing).sleeping = false
		_things.clear())
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 1.0, 0.0, BURNS_IN)
	goes.tween_callback(queue_free)


# --- How they grow ------------------------------------------------------------------------------

## Three roots round one thing. Two cross in front of it, and one comes up out of the ground
## before it. They all end on the stone.
func _round(thing: Thing, places: Array[Transform3D], customs: Array[Color]) -> ArrayMesh:
	var box := thing.mesh.mesh.get_aabb()
	var wide := maxf(box.size.x, box.size.z) * 0.5 + OFF
	var middle := to_local(thing.middle())
	var out := Vector3(middle.x, 0.0, middle.z).normalized()
	var side := out.cross(Vector3.UP)
	var low := middle.y - box.size.y * 0.5
	var tall := maxf(box.size.y, 0.2)
	var on_stone := stone.wide * 0.86
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hand: float in [1.0, -1.0]:
		# From the ground at one side of the stone, across the front, up to the other side.
		var lies := 0.14 if hand > 0.0 else 0.3
		var from := out * on_stone * 0.8 + side * hand * on_stone * 0.95
		var to := out * on_stone * 0.72 - side * hand * on_stone * 0.66 + Vector3.UP * minf(low + tall * 1.05, stone.tall * 0.95)
		_root(tool, [
			_on_ground(from) - Vector3.UP * 0.05,
			from.lerp(middle, 0.5) + side * hand * wide * 0.7 + Vector3.UP * (low + tall * lies - lerpf(from.y, middle.y, 0.5)),
			_at(middle, out * 0.25 + side * hand, wide, low + tall * (lies + 0.08)),
			_at(middle, out + side * hand * 0.35, wide, low + tall * (lies + 0.24)),
			_at(middle, out - side * hand * 0.4, wide, low + tall * (lies + 0.42)),
			_at(middle, out * 0.1 - side * hand, wide, low + tall * (lies + 0.56)),
			to,
		], places, customs)
	var before := middle + out * (wide + 0.22) + side * 0.1
	_root(tool, [
		_on_ground(before) - Vector3.UP * 0.05,
		_at(middle, out + side * 0.12, wide + 0.05, low + tall * 0.1),
		_at(middle, out - side * 0.1, wide, low + tall * 0.45),
		_at(middle, out + side * 0.16, wide * 0.96, low + tall * 0.8),
		_at(middle, out * 0.4 + side * 0.3, wide * 0.75, low + tall * 1.0),
		out * on_stone * 0.8 + side * 0.12 + Vector3.UP * minf(low + tall * 1.02, stone.tall * 0.98),
	], places, customs)
	return tool.commit()


## A place this far out from the middle of something, this way round it and this high.
func _at(middle: Vector3, way: Vector3, far: float, high_up: float) -> Vector3:
	var level := Vector3(way.x, 0.0, way.z).normalized() * far
	return Vector3(middle.x + level.x, high_up, middle.z + level.z)


func _on_ground(at: Vector3) -> Vector3:
	var place := to_global(at)
	var under := Matter.current.ray(place + Vector3.UP * 1.2, place + Vector3.DOWN * 1.2, Matter.GROUND, [stone.get_rid()])
	return Vector3(at.x, to_local(under.position).y if under else 0.0, at.z)


## A smooth tube through these places. UV.y is how far along it is, and UV2.x how thick it is.
func _root(tool: SurfaceTool, through: Array, places: Array[Transform3D], customs: Array[Color]) -> void:
	var curve := Curve3D.new()
	for n in through.size():
		var before: Vector3 = through[maxi(n - 1, 0)]
		var after: Vector3 = through[mini(n + 1, through.size() - 1)]
		var along := (after - before) / 6.0
		curve.add_point(through[n], -along, along)
	var long := curve.get_baked_length()
	var turns := randf() * TAU
	var rings: Array[Array] = []
	for step in STEPS + 1:
		var share := float(step) / STEPS
		var at := curve.sample_baked(share * long)
		var on := (curve.sample_baked(minf(share * long + 0.02, long)) - curve.sample_baked(maxf(share * long - 0.02, 0.0))).normalized()
		var right := on.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var front := on.cross(right)
		var thick := lerpf(THICK.x, THICK.y, share) * (1.0 + 0.16 * sin(share * 19.0 + turns))
		var ring := []
		for n in SIDES + 1:
			var normal := right * cos(TAU * n / SIDES) + front * sin(TAU * n / SIDES)
			ring.append([at + normal * thick, normal, Vector2(float(n) / SIDES, share), Vector2(thick, long)])
		rings.append(ring)
		if step > 3 and step % 5 == 0 and places.size() < LEAVES * _things.size():
			var up := (right * cos(turns + step) + front * sin(turns + step) + Vector3.UP * 0.4).normalized()
			places.append(Transform3D(Shapes.upright_on(up).scaled_local(Vector3.ONE * randf_range(0.09, 0.15)), at))
			customs.append(Color(Growth.BEAN_LEAF, share * GROWS_IN + 0.15, 0.0, randf()))
	for step in STEPS:
		for n in SIDES:
			for corner: Array in [rings[step][n], rings[step][n + 1], rings[step + 1][n], rings[step][n + 1], rings[step + 1][n + 1], rings[step + 1][n]]:
				tool.set_normal(corner[1])
				tool.set_uv(corner[2])
				tool.set_uv2(corner[3])
				tool.add_vertex(corner[0])

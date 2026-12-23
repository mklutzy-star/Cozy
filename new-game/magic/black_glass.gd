class_name BlackGlass
extends Left
## Lava that ice has stopped so fast that it had no time to turn to stone: black glass, as
## smooth as a mirror. It reared up as it froze, so there is a slab of it that stands and
## looks at whoever has cast the spell. What is round the corner shows in it, dark, for
## whoever stands in the right place. See docs/research/leftovers.md.

## The outline of the slab from the front, in metres, from its foot on the left and round.
const OUTLINE: Array[Vector2] = [Vector2(-0.66, -0.25), Vector2(-0.7, 0.5), Vector2(-0.6, 1.12), Vector2(-0.4, 1.55), Vector2(-0.06, 1.78), Vector2(0.3, 1.7), Vector2(0.55, 1.34), Vector2(0.69, 0.62), Vector2(0.64, -0.25)]
## Where the ridges of its back meet, and how far behind its face.
const BACK: Array[Vector3] = [Vector3(-0.2, 0.1, -0.34), Vector3(-0.12, 0.95, -0.24), Vector3(0.14, 1.42, -0.15), Vector3(0.24, 0.3, -0.32)]
## The chipped edge round its face: how wide, and how far back it goes, in metres.
const CHIPPED := 0.075
const EDGE := 0.05
const LEANS := 0.09
const RISES_IN := 0.42
## Splinters that stand round its foot.
const SPLINTERS := 11
const POOL_SIDES := 15

var _slab := Node3D.new()
var _skin := ShaderMaterial.new()
## What its polished side is drawn with.
var _shine := ShaderMaterial.new()
var _mirror := Mirror.new()
var _wide := 0.9


## All the lava at a place. False if there is none.
static func set_hard(spot: Acts.Spot) -> bool:
	var pool := Mound.molten_at(spot.at)
	if pool == null:
		return false
	var glass := BlackGlass.new()
	glass.what = "black glass"
	glass.caster = spot.caster
	glass._wide = clampf(pool.wide, 0.7, 1.5)
	glass.reach = glass._wide * 0.8
	glass.high = 1.9
	glass.position = Vector3(pool.global_position.x, pool.top - pool.tall, pool.global_position.z)
	var back := Vector3(-spot.way.x, 0.0, -spot.way.z)
	if spot.caster and Vector2(spot.caster.global_position.x - glass.position.x, spot.caster.global_position.z - glass.position.z).length() > 0.3:
		back = spot.caster.global_position - glass.position
	glass.rotation.y = atan2(back.x, back.z)
	# What had run down from it sets too, as plain stone.
	for mound: Mound in Mound.all.duplicate():
		if mound != pool and mound.is_molten and mound.global_position.distance_to(pool.global_position) < 4.0:
			mound.quench()
	pool.vanish()
	spot.world.add_child(glass)
	return true


func most() -> int:
	return 4


func _begin() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector2i(roundi(position.x * 10.0), roundi(position.z * 10.0)))
	_skin.shader = load("res://magic/black_glass.gdshader")
	var low := MeshInstance3D.new()
	low.mesh = _pool(dice)
	low.material_override = _skin
	add_child(low)
	add_child(_slab)
	_slab.rotation.x = -LEANS
	var stands := MeshInstance3D.new()
	stands.mesh = _stone(dice)
	stands.material_override = _skin
	_slab.add_child(stands)
	_mirror.size = Vector2(1.4, 2.0)
	_mirror.position = Vector3(0, 0.76, 0.001)
	_slab.add_child(_mirror)
	var face := MeshInstance3D.new()
	face.mesh = _face()
	_shine.shader = load("res://magic/mirror.gdshader")
	_shine.set_shader_parameter("picture", _mirror.picture())
	_shine.set_shader_parameter("squares", _mirror.size * 56.0)
	face.material_override = _shine
	_slab.add_child(face)
	var body := StaticBody3D.new()
	body.collision_layer = Matter.GROUND
	body.collision_mask = 0
	body.set_meta("tags", tags())
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner in OUTLINE:
		points.append(Vector3(corner.x, corner.y, 0.0))
	points.append_array(BACK)
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	_slab.add_child(body)
	let_out(body, caster)
	# It rears up out of the pool, a little too high, and stands.
	_slab.scale = Vector3(0.7, 0.05, 0.7)
	var up := create_tween()
	up.tween_property(_slab, "scale", Vector3.ONE, RISES_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.parallel().tween_method(func(hot: float) -> void:
		_skin.set_shader_parameter("hot", hot)
		_shine.set_shader_parameter("hot", hot), 1.0, 0.0, RISES_IN * 2.2)
	up.tween_callback(func() -> void: add_child(Flecks.burst("glints", _slab.to_global(Vector3(0, 0.8, 0.1)), 0.75)))
	Matter.current.water.recheck(AABB(global_position, Vector3.ZERO).grow(1.5))


func _process(_delta: float) -> void:
	_shine.set_shader_parameter("clear", _mirror.clear)


## It falls to pieces, and they go into the ground.
func _end() -> void:
	add_child(Flecks.burst("splits, ice as glass", global_position, 1.0))
	var down := create_tween()
	down.tween_property(self, "position:y", position.y - 2.2, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_callback(queue_free)


# --- What it looks like -----------------------------------------------------------------------

## The polished side, a little smaller than the slab. UV goes from 0 to 1 over the mirror.
func _face() -> ArrayMesh:
	var inside := _inside()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.BACK)
	for n in range(1, inside.size() - 1):
		for k: int in [0, n, n + 1]:
			var at := inside[k]
			tool.set_uv(Vector2(at.x / _mirror.size.x + 0.5, 0.5 - (at.y - _mirror.position.y) / _mirror.size.y))
			tool.add_vertex(Vector3(at.x, at.y, 0.0))
	return tool.commit()


func _inside() -> PackedVector2Array:
	var middle := Vector2(0.0, 0.7)
	var inside := PackedVector2Array()
	for corner in OUTLINE:
		inside.append(corner - (corner - middle).normalized() * CHIPPED)
	return inside


## The chipped edge and the rough back, all in flat faces.
func _stone(dice: RandomNumberGenerator) -> ArrayMesh:
	var inside := _inside()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var many := OUTLINE.size()
	for n in many:
		var next := (n + 1) % many
		# Each stretch of the edge has two or three chips in it.
		var chips := 3
		for k in chips:
			var a := float(k) / chips
			var b := float(k + 1) / chips
			var deep := EDGE * dice.randf_range(0.6, 1.4)
			var in_a := inside[n].lerp(inside[next], a)
			var in_b := inside[n].lerp(inside[next], b)
			var out_a := OUTLINE[n].lerp(OUTLINE[next], a)
			var out_b := OUTLINE[n].lerp(OUTLINE[next], b)
			_four(tool, Vector3(in_a.x, in_a.y, 0.0), Vector3(in_b.x, in_b.y, 0.0), Vector3(out_b.x, out_b.y, -deep), Vector3(out_a.x, out_a.y, -deep))
		var from := Vector3(OUTLINE[n].x, OUTLINE[n].y, -EDGE)
		var to := Vector3(OUTLINE[next].x, OUTLINE[next].y, -EDGE)
		var ridge := _nearest_ridge(from)
		var other := _nearest_ridge(to)
		_three(tool, from, to, ridge)
		if ridge != other:
			_three(tool, to, other, ridge)
	_three(tool, BACK[0], BACK[1], BACK[3])
	_three(tool, BACK[1], BACK[2], BACK[3])
	tool.generate_normals()
	return tool.commit()


static func _nearest_ridge(to: Vector3) -> Vector3:
	var best := BACK[0]
	for ridge in BACK:
		if Vector2(ridge.x - to.x, ridge.y - to.y).length() < Vector2(best.x - to.x, best.y - to.y).length():
			best = ridge
	return best


## What is left of the pool: smooth, with a ragged rim and splinters round the slab.
func _pool(dice: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for far: float in [0.55, 0.9, 1.08]:
		var row := PackedVector3Array()
		for n in POOL_SIDES:
			var out := Vector2.from_angle(TAU * n / POOL_SIDES) * far * _wide * (dice.randf_range(0.86, 1.08) if far > 0.6 else 1.0)
			var under := Matter.current.ray(global_position + basis * Vector3(out.x, 0.8, out.y), global_position + basis * Vector3(out.x, -0.8, out.y), Matter.GROUND)
			var ground: float = under.position.y - global_position.y if under else 0.0
			row.append(Vector3(out.x, ground + (0.07 if far < 0.6 else 0.055 if far < 1.0 else -0.04), out.y))
		rings.append(row)
	for n in POOL_SIDES:
		var next := (n + 1) % POOL_SIDES
		_three(tool, rings[0][n], rings[0][next], Vector3(0, 0.075, 0))
		for k in 2:
			_three(tool, rings[k + 1][n], rings[k + 1][next], rings[k][n])
			_three(tool, rings[k + 1][next], rings[k][next], rings[k][n])
	for n in SPLINTERS:
		var turn := TAU * (n + dice.randf() * 0.6) / SPLINTERS
		var out := Vector3(cos(turn), 0.0, sin(turn))
		# Low ones before the slab, so that they aren't in the way of what it shows.
		var tall := dice.randf_range(0.14, 0.3) if out.z > 0.1 else dice.randf_range(0.3, 0.75)
		_splinter(tool, out * _wide * dice.randf_range(0.5, 0.86), (Vector3.UP + out * dice.randf_range(0.3, 0.8)).normalized(), tall, dice)
	tool.generate_normals()
	return tool.commit()


func _splinter(tool: SurfaceTool, at: Vector3, up: Vector3, tall: float, dice: RandomNumberGenerator) -> void:
	var lie := Shapes.upright_on(up) * Basis(Vector3.UP, dice.randf() * TAU)
	var foot: Array[Vector3] = []
	for n in 4:
		foot.append(at + lie * Vector3(cos(TAU * n / 4.0) * tall * 0.24, -0.08, sin(TAU * n / 4.0) * tall * 0.15))
	var tip := at + lie * Vector3(tall * 0.08, tall, 0.0)
	for n in 4:
		_three(tool, foot[n], foot[(n + 1) % 4], tip)


static func _three(tool: SurfaceTool, one: Vector3, two: Vector3, three: Vector3) -> void:
	for corner: Vector3 in [one, two, three]:
		tool.add_vertex(corner)


static func _four(tool: SurfaceTool, one: Vector3, two: Vector3, three: Vector3, four: Vector3) -> void:
	_three(tool, one, two, three)
	_three(tool, one, three, four)

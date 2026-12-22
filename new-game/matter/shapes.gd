class_name Shapes
extends RefCounted
## Flat, hard-edged shapes shared by the effects.

static var _disc: ArrayMesh
static var _leaf: ArrayMesh
static var _outline: ShaderMaterial


static func flat(color: Color, alpha := 1.0, shaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color, alpha)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


static func outline() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = load("res://matter/outline.gdshader")
	return _outline


## Turned so that up points away from a surface.
static func upright_on(normal: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, normal)) if normal.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)


## A level twelve-sided disc, one metre in radius.
static func disc() -> ArrayMesh:
	if _disc == null:
		var points := PackedVector2Array()
		for n in 12:
			points.append(Vector2.from_angle(TAU * n / 12))
		_disc = _fan(points, func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y), Vector3.UP)
	return _disc


## An upright pointed leaf, one metre tall, for flames and flecks.
static func leaf() -> ArrayMesh:
	if _leaf == null:
		_leaf = _fan(PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0.14), Vector2(0.24, 0.32), Vector2(0.13, 0.62), Vector2(0.03, 1), Vector2(-0.12, 0.6), Vector2(-0.24, 0.3), Vector2(-0.18, 0.12)]),
			func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0), Vector3.BACK)
	return _leaf


## Joins pairs of points into a flat strip. UV.x runs from 0 to 1 along it.
static func strip(lefts: PackedVector3Array, rights: PackedVector3Array, tool: SurfaceTool, start := 0.0, end := 1.0) -> void:
	var last := lefts.size() - 1
	for n in last:
		var a := lerpf(start, end, float(n) / last)
		var b := lerpf(start, end, float(n + 1) / last)
		for corner: Array in [[lefts[n], a], [rights[n], a], [rights[n + 1], b], [lefts[n], a], [rights[n + 1], b], [lefts[n + 1], b]]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(corner[1], 0))
			tool.add_vertex(corner[0])


## A one-off scatter of flat flecks that frees itself.
static func burst(at: Vector3, color: Color, amount: int, size: float, rise: float, life: float, spread := 1.0, gravity := 0.0) -> CPUParticles3D:
	var flecks := CPUParticles3D.new()
	flecks.position = at
	flecks.mesh = leaf()
	flecks.amount = amount
	flecks.lifetime = life
	flecks.one_shot = true
	flecks.explosiveness = 0.85
	flecks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flecks.emission_sphere_radius = size
	flecks.direction = Vector3.UP
	flecks.spread = 60.0 * spread
	flecks.initial_velocity_min = rise * 0.6
	flecks.initial_velocity_max = rise * 1.3
	flecks.gravity = Vector3(0, -gravity, 0)
	flecks.angle_min = -180.0
	flecks.angle_max = 180.0
	flecks.scale_amount_min = size * 0.7
	flecks.scale_amount_max = size * 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.3, 1))
	shrink.add_point(Vector2(1, 0))
	flecks.scale_amount_curve = shrink
	var material := flat(color)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	flecks.material_override = material
	flecks.emitting = true
	flecks.finished.connect(flecks.queue_free)
	return flecks


static func _fan(points: PackedVector2Array, place: Callable, normal: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(1, points.size() - 1):
		for k: int in [0, n, n + 1]:
			tool.set_normal(normal)
			tool.add_vertex(place.call(points[k]))
	return tool.commit()

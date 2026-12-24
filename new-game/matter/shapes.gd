class_name Shapes
extends RefCounted
## Flat, hard-edged shapes shared by the effects.

static var _disc: ArrayMesh
static var _outline: ShaderMaterial
static var _smoke: ShaderMaterial
static var _square: QuadMesh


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


## Rolling puffs of smoke, steam or dust. `wide` is the size of one puff.
static func smoke(at: Vector3, color: Color, amount: int, wide: float, rise: float, life: float, spread := 0.5) -> CPUParticles3D:
	if _smoke == null:
		_smoke = ShaderMaterial.new()
		_smoke.shader = load("res://matter/smoke.gdshader")
	var puffs := _scatter(at, amount, wide * 0.5, rise, life, spread)
	puffs.mesh = _square_mesh()
	puffs.material_override = _smoke
	puffs.color = color
	puffs.angle_min = -180.0
	puffs.angle_max = 180.0
	puffs.angular_velocity_min = -25.0
	puffs.angular_velocity_max = 25.0
	puffs.damping_min = rise * 0.4
	puffs.damping_max = rise * 0.8
	puffs.scale_amount_min = wide * 0.75
	puffs.scale_amount_max = wide * 1.3
	puffs.scale_amount_curve = _curve([Vector2(0, 0.35), Vector2(0.35, 0.85), Vector2(1, 1.0)])
	puffs.color_ramp = _ramp([Color(1, 1, 1, 0.55), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.18, 1.0])
	return puffs


## Small square sparks that drift up from a fire, for as long as it burns.
static func embers(tall: float) -> CPUParticles3D:
	var glows := _scatter(Vector3(0, tall * 0.5, 0), int(clampf(tall * 16.0, 4.0, 14.0)), tall * 0.2, tall * 2.2, 1.3, 0.4)
	glows.one_shot = false
	glows.explosiveness = 0.0
	glows.mesh = _square_mesh()
	glows.material_override = _glint(Color("ffb14e"))
	glows.scale_amount_min = 0.012
	glows.scale_amount_max = 0.026
	glows.scale_amount_curve = _curve([Vector2(0, 1), Vector2(0.7, 0.8), Vector2(1, 0)])
	glows.tangential_accel_min = -1.5
	glows.tangential_accel_max = 1.5
	glows.gravity = Vector3(0, 0.6, 0)
	return glows


static func _scatter(at: Vector3, amount: int, wide: float, speed: float, life: float, spread: float) -> CPUParticles3D:
	var bits := CPUParticles3D.new()
	bits.position = at
	bits.amount = amount
	bits.lifetime = life
	bits.lifetime_randomness = 0.35
	bits.one_shot = true
	bits.explosiveness = 0.9
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = wide
	bits.direction = Vector3.UP
	bits.spread = 60.0 * spread
	bits.initial_velocity_min = speed * 0.5
	bits.initial_velocity_max = speed * 1.2
	bits.gravity = Vector3.ZERO
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.emitting = true
	bits.finished.connect(bits.queue_free)
	return bits


static func _square_mesh() -> QuadMesh:
	if _square == null:
		_square = QuadMesh.new()
	return _square


static func _glint(color: Color) -> StandardMaterial3D:
	var material := flat(color)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	return material


static func _curve(points: Array[Vector2]) -> Curve:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	return curve


static func _ramp(colors: Array[Color], at: Array[float]) -> Gradient:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	ramp.offsets = PackedFloat32Array(at)
	return ramp


## A sheet laid over whatever is there, following bumps and steps. Its UV runs
## from 0 to 1 across it. `reach` is half its width.
static func drape(at: Vector3, normal: Vector3, reach: float, cells := 8, past: Array[RID] = []) -> ArrayMesh:
	var lie := upright_on(normal)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var found := PackedByteArray()
	for j in cells + 1:
		for i in cells + 1:
			var flat_at := Vector2(i, j) / cells * 2.0 - Vector2.ONE
			var over := lie * Vector3(flat_at.x, 0, flat_at.y) * reach
			var hit := Matter.current.ray(at + over + normal * 0.5, at + over - normal * 0.7, Matter.GROUND | Matter.BIG, past)
			var good: bool = not hit.is_empty() and hit.normal.dot(normal) > 0.3
			points.append((hit.position - at if good else over) + normal * 0.022)
			uvs.append(flat_at * 0.5 + Vector2(0.5, 0.5))
			found.append(1 if good else 0)
	for j in cells:
		for i in cells:
			var k := j * (cells + 1) + i
			# Where it would hang in the air, over an edge, there is no sheet.
			if found[k] and found[k + 1] and found[k + cells + 1] and found[k + cells + 2]:
				order.append_array([k, k + 1, k + cells + 1, k + 1, k + cells + 2, k + cells + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	if not order.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _fan(points: PackedVector2Array, place: Callable, normal: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(1, points.size() - 1):
		for k: int in [0, n, n + 1]:
			tool.set_normal(normal)
			tool.add_vertex(place.call(points[k]))
	return tool.commit()

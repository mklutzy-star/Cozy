class_name Shapes
extends RefCounted
## Flat, hard-edged shapes shared by the effects.

static var _disc: ArrayMesh
static var _leaf: ArrayMesh
static var _outline: ShaderMaterial
static var _smoke: ShaderMaterial
static var _square: QuadMesh
static var _chip: BoxMesh
static var _stone: ArrayMesh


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


## A rough stone, half a metre across, for ItemModels' material.
static func stone() -> ArrayMesh:
	if _stone == null:
		var ball := SphereMesh.new()
		ball.radius = 0.25
		ball.height = 0.42
		ball.radial_segments = 6
		ball.rings = 3
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for point in ball.get_faces():
			var rough := 0.88 + 0.24 * absf(fmod(sin(point.dot(Vector3(12.99, 78.23, 37.72)) * 10.0) * 43.7, 1.0))
			tool.set_color(Color("9b9080"))
			tool.set_uv(Vector2(point.x + point.z, point.y) * 4.0)
			tool.set_uv2(Vector2(ItemModels.CLAY, 0))
			tool.add_vertex(point * rough)
		tool.generate_normals()
		_stone = tool.commit()
	return _stone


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


## Pen strokes as a flat shape that stands upright, facing +z. The strokes run
## from -1 to 1, and y goes down, as on paper.
static func glyph(lines: Array[PackedVector2Array], size: float, wide: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stroke in lines:
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		var last := stroke.size() - 1
		for n in stroke.size():
			var along := (stroke[mini(n + 1, last)] - stroke[maxi(n - 1, 0)]).normalized()
			var side := along.orthogonal() * wide / 2.0
			# The ends run on by half the width, so that corners have no gaps.
			var end := -along * wide / 2.0 if n == 0 else (along * wide / 2.0 if n == last else Vector2.ZERO)
			var spot := stroke[n] * size + end
			lefts.append(Vector3(spot.x + side.x, -spot.y - side.y, 0))
			rights.append(Vector3(spot.x - side.x, -spot.y + side.y, 0))
		strip(lefts, rights, tool)
	return tool.commit()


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


## A ring of dust that rolls out along the ground.
static func dust_ring(at: Vector3, color: Color, reach: float, amount := 18) -> CPUParticles3D:
	var dust := smoke(at, color, amount, reach * 0.45, reach * 1.5, 1.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_height = 0.05
	dust.emission_ring_radius = reach * 0.35
	dust.emission_ring_inner_radius = reach * 0.25
	dust.direction = Vector3.UP
	dust.spread = 90.0
	dust.flatness = 0.0
	dust.initial_velocity_min = 0.0
	dust.initial_velocity_max = 0.2
	dust.radial_accel_min = reach * 3.0
	dust.radial_accel_max = reach * 5.0
	dust.damping_min = reach * 1.5
	dust.damping_max = reach * 2.5
	dust.explosiveness = 0.95
	return dust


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


## Square sparks thrown out in every direction from a blow.
static func sparks(at: Vector3, color: Color, amount: int, speed: float, life: float, size := 0.03, gravity := 6.0) -> CPUParticles3D:
	var bits := _scatter(at, amount, 0.04, speed, life, 1.0)
	bits.spread = 180.0
	bits.mesh = _square_mesh()
	bits.material_override = _glint(color)
	bits.scale_amount_min = size * 0.5
	bits.scale_amount_max = size * 1.2
	bits.scale_amount_curve = _curve([Vector2(0, 1), Vector2(0.6, 0.8), Vector2(1, 0)])
	bits.gravity = Vector3(0, -gravity, 0)
	bits.damping_min = speed * 0.3
	bits.damping_max = speed * 0.9
	return bits


## Motes that are drawn in to one point, before a spell goes off.
static func gathering(at: Vector3, color: Color, amount: int, reach: float, life: float) -> CPUParticles3D:
	var motes := _scatter(at, amount, reach, 0.1, life, 1.0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	motes.explosiveness = 0.35
	motes.mesh = _square_mesh()
	motes.material_override = _glint(color)
	motes.scale_amount_min = 0.014
	motes.scale_amount_max = 0.034
	motes.radial_accel_min = -3.0 * reach / (life * life)
	motes.radial_accel_max = -2.0 * reach / (life * life)
	motes.tangential_accel_min = reach * 2.0
	motes.tangential_accel_max = reach * 4.0
	motes.scale_amount_curve = _curve([Vector2(0, 0), Vector2(0.3, 1), Vector2(1, 0.5)])
	return motes


## A burst of light that is gone in a moment.
static func flash(at: Vector3, color: Color, strength: float, reach: float, life: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = strength
	light.omni_range = reach
	light.ready.connect(func() -> void:
		var fade := light.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fade.tween_property(light, "light_energy", 0.0, life)
		fade.tween_callback(light.queue_free))
	return light


## Bits of the ground thrown up, which tumble and fall back.
static func clods(at: Vector3, color: Color, amount: int, size: float, speed: float) -> CPUParticles3D:
	if _chip == null:
		_chip = BoxMesh.new()
		_chip.size = Vector3(1.0, 0.7, 0.85)
	var bits := _scatter(at, amount, 0.25, speed, 0.95, 0.7)
	bits.mesh = _chip
	bits.material_override = flat(color, 1.0, true)
	bits.particle_flag_rotate_y = true
	bits.angle_min = -180.0
	bits.angle_max = 180.0
	bits.angular_velocity_min = -400.0
	bits.angular_velocity_max = 400.0
	bits.scale_amount_min = size * 0.4
	bits.scale_amount_max = size * 1.2
	bits.scale_amount_curve = _curve([Vector2(0, 1), Vector2(0.8, 1), Vector2(1, 0)])
	bits.gravity = Vector3(0, -9.8, 0)
	return bits


## A line that stays in the air behind whatever it is added to. The first colour
## is the newest end.
static func line(colors: Array[Color], wide: float, seconds: float) -> Trail3D:
	var behind := Trail3D.new()
	behind.width = wide
	behind.lifetime = seconds
	behind.min_section_length = 0.04
	var at: Array[float] = []
	for n in colors.size():
		at.append(n / float(colors.size() - 1))
	behind.color_gradient = _ramp(colors, at)
	behind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return behind


## A tail for something that flies: tongues of four flat colours, the newest
## first, that tear and wear away.
static func trail(colors: Array[Color], wide: float, seconds: float) -> Trail3D:
	var tail := line([Color.WHITE, Color(Color.WHITE, 0.0)], wide, seconds)
	var skin := ShaderMaterial.new()
	skin.shader = load("res://matter/trail.gdshader")
	var tones := PackedVector3Array()
	for color in colors:
		tones.append(Vector3(color.r, color.g, color.b))
	skin.set_shader_parameter("tones", tones)
	# Its big pixels are as large as a flame's.
	skin.set_shader_parameter("grain", Vector2(64.0, maxf(roundf(wide * 64.0), 3.0)))
	tail.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
	tail.material = skin
	tail.pin_uv = true
	return tail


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


## A line of wind or water between two edges. Its shader shows as much of it as `head`
## and `tail` say.
static func ribbon(lefts: PackedVector3Array, rights: PackedVector3Array, color: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip(lefts, rights, tool)
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/ribbon.gdshader")
	skin.set_shader_parameter("color", color)
	skin.set_shader_parameter("head", 0.0)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## Draws a ribbon from one end to the other. It leaves the same way, and frees itself.
static func draw_along(band: MeshInstance3D, seconds: float, after := 0.0, long := 0.4) -> void:
	var skin: ShaderMaterial = band.material_override
	var draw := band.create_tween()
	draw.tween_method(func(t: float) -> void:
		skin.set_shader_parameter("head", t)
		skin.set_shader_parameter("tail", t - long), 0.0, 1.0 + long, seconds).set_delay(after)
	draw.tween_callback(band.queue_free)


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

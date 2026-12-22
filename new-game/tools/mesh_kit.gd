@tool
class_name MeshKit
extends RefCounted
## Builds simple smooth, vertex-coloured shapes: rounded blobs, tubes and lofted rings.

var vertices := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var card_normals := PackedVector3Array()
var indices := PackedInt32Array()


## Stacks oval rings from bottom to top, fading from `low` to `color`.
## Each ring is [centre, x radius, front radius, back radius]; -Z is the front.
func loft(rings: Array, sides: int, color: Color, cap := true, low := color) -> void:
	var first := vertices.size()
	for r in rings.size():
		for n in sides:
			vertices.append(_ring_point(rings[r], TAU * n / sides))
			colors.append(low.lerp(color, float(r) / maxi(rings.size() - 1, 1)))
	_join_rings(first, rings.size(), sides)
	if cap:
		_cap(first, sides, rings[0][0], color, false)
		_cap(first + (rings.size() - 1) * sides, sides, rings[-1][0], color, true)


## Like loft, but open at the front, for coats and capes. Each ring has a fifth
## value: half the width of its opening, as an angle.
func open_loft(rings: Array, sides: int, color: Color, low := color) -> void:
	var first := vertices.size()
	for r in rings.size():
		var gap: float = rings[r][4]
		for n in sides:
			vertices.append(_ring_point(rings[r], -PI / 2.0 + lerpf(gap, TAU - gap, float(n) / (sides - 1))))
			colors.append(low.lerp(color, float(r) / maxi(rings.size() - 1, 1)))
	for r in rings.size() - 1:
		for n in sides - 1:
			var a := first + r * sides + n
			indices.append_array([a, a + 1, a + sides, a + 1, a + sides + 1, a + sides])


## A flat, pointed ribbon with a raised middle: a lock of hair, a lapel, a tie.
func strand(points: Array, widths: Array, out: Vector3, color: Color, low := color) -> void:
	var first := vertices.size()
	for n in points.size():
		var ahead: Vector3 = (points[mini(n + 1, points.size() - 1)] - points[maxi(n - 1, 0)]).normalized()
		var side: Vector3 = ahead.cross(out).normalized()
		var lift: Vector3 = side.cross(ahead).normalized() * widths[n] * 0.45
		for corner: Vector3 in [-side * widths[n], lift, side * widths[n], -lift * 0.4]:
			vertices.append(points[n] + corner)
			colors.append(color.lerp(low, float(n) / (points.size() - 1)))
	for r in points.size() - 1:
		for n in 4:
			var a := first + r * 4 + n
			var b := first + r * 4 + (n + 1) % 4
			indices.append_array([a, a + 4, b, b, a + 4, b + 4])


func tube(points: Array, radii: Array, sides: int, color: Color) -> void:
	var first := vertices.size()
	for n in points.size():
		var ahead: Vector3 = (points[mini(n + 1, points.size() - 1)] - points[maxi(n - 1, 0)]).normalized()
		var right := ahead.cross(Vector3.FORWARD).normalized()
		var front := right.cross(ahead).normalized()
		for side in sides:
			var angle := TAU * side / sides
			vertices.append(points[n] + (right * cos(angle) + front * sin(angle)) * radii[n])
			colors.append(color)
	_join_rings(first, points.size(), sides)
	_cap(first + (points.size() - 1) * sides, sides, points[-1], color, true)


## A lumpy ball, darker underneath. `chunky` squares it off, for rocks.
func blob(centre: Vector3, size: Vector3, lumps: float, noise: FastNoiseLite, dark: Color, light: Color, chunky := false) -> void:
	const SIDES := 12
	const RINGS := 7
	var first := vertices.size()
	for ring in RINGS + 1:
		var tilt := PI * ring / RINGS
		for side in SIDES:
			var angle := TAU * side / SIDES
			var out := Vector3(sin(tilt) * cos(angle), -cos(tilt), sin(tilt) * sin(angle))
			var sample := (out + centre) * 32.0
			var push := 1.0 + noise.get_noise_3dv(sample) * lumps
			if chunky:
				push *= 0.85 / maxf(maxf(absf(out.x), absf(out.y)), absf(out.z)) * 0.5 + 0.5
			vertices.append(centre + out * size * push)
			colors.append(dark.lerp(light, clampf(out.y * 0.5 + 0.5 + (push - 1.0), 0.0, 1.0)))
	_join_rings(first, RINGS + 1, SIDES)


## Scatters leaf cards over a ball, lit as if they were part of its surface.
func leaf_cards(centre: Vector3, size: Vector3, count: int, card: float, rng: RandomNumberGenerator, dark: Color, light: Color) -> void:
	for n in count:
		# Evenly spread directions, with the underside left thinner.
		var y := lerpf(-0.55, 1.0, (n + 0.5) / count)
		var angle := n * 2.39996
		var flat := sqrt(1.0 - y * y)
		var out := Vector3(cos(angle) * flat, y, sin(angle) * flat)
		var at := centre + out * size * rng.randf_range(0.72, 1.0)
		var facing := (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		var right := facing.cross(Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := right.cross(facing).rotated(facing, rng.randf() * TAU)
		right = up.cross(facing)
		var half := card * rng.randf_range(0.8, 1.2) / 2.0
		var first := vertices.size()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			vertices.append(at + (right * corner.x + up * corner.y) * half)
			uvs.append(corner * 0.5 + Vector2(0.5, 0.5))
			card_normals.append((out + Vector3.UP * 0.35).normalized())
			colors.append(dark.lerp(light, clampf(y * 0.55 + 0.4 + rng.randf_range(-0.15, 0.15), 0.0, 1.0)))
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func commit(mesh: ArrayMesh, material: Material) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for n in range(0, indices.size(), 3):
		var a := vertices[indices[n]]
		var face := (vertices[indices[n + 2]] - a).cross(vertices[indices[n + 1]] - a)
		for corner in 3:
			normals[indices[n + corner]] += face
	for n in normals.size():
		normals[n] = normals[n].normalized() if normals[n].length_squared() > 0.0 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = card_normals if not card_normals.is_empty() else normals
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if mesh == null:
		mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func _ring_point(ring: Array, angle: float) -> Vector3:
	var depth: float = ring[2] if sin(angle) < 0.0 or ring.size() < 4 else ring[3]
	return ring[0] + Vector3(cos(angle) * ring[1], 0, sin(angle) * depth)


func _join_rings(first: int, count: int, sides: int) -> void:
	for ring in count - 1:
		for n in sides:
			var a := first + ring * sides + n
			var b := first + ring * sides + (n + 1) % sides
			indices.append_array([a, b, a + sides, b, b + sides, a + sides])


func _cap(first: int, sides: int, centre: Vector3, color: Color, top: bool) -> void:
	# The rim is copied so the cap gets its own flat shading.
	var rim := vertices.size()
	for n in sides:
		vertices.append(vertices[first + n])
		colors.append(color)
	vertices.append(centre)
	colors.append(color)
	for n in sides:
		var next := rim + (n + 1) % sides
		if top:
			indices.append_array([rim + n, next, rim + sides])
		else:
			indices.append_array([next, rim + n, rim + sides])

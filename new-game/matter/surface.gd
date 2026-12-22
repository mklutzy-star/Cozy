class_name Surface
## Finds what a wall or floor looks like at a spot, so that something new can
## be made to match it.

## Parts that don't make a wall or a floor.
const TRIM := ["win", "door", "castle_door", "timber", "iron", "gold", "bronze", "dial", "lantern", "banner", "target", "dark"]


## A material that matches most of these spots, for a shape with no UVs of its
## own. Null if nothing is found. The spots can be up to 0.3 m off the surface.
static func matching(buildings: Array[Node], spots: PackedVector3Array, normal: Vector3) -> StandardMaterial3D:
	var found := _at(buildings, spots, normal)
	if found.is_empty():
		return null
	var best := found[0]
	var most := 0
	for one in found:
		var same := found.filter(func(other: Dictionary) -> bool: return other.material == one.material)
		# Trim is only copied when there is nothing else.
		var votes := same.size() + (0 if one.material.resource_name in TRIM or one.material.resource_name.begins_with("win") else 100)
		if votes > most:
			most = votes
			best = one
	return _whole(best)


## The visible triangle nearest each spot: its material, tint, and how many times
## its picture repeats in a metre. Spots with nothing there are left out.
static func _at(buildings: Array[Node], spots: PackedVector3Array, normal: Vector3) -> Array[Dictionary]:
	var nearest: Dictionary[int, Dictionary] = {}
	for building in buildings:
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if part.get_parent() is Furnishings:
				continue
			var into := part.global_transform.affine_inverse()
			var way := into.basis * -normal * 0.6
			var starts: Dictionary[int, Vector3] = {}
			var near := AABB()
			for k in spots.size():
				var from := into * (spots[k] + normal * 0.3)
				if part.mesh.get_aabb().grow(0.05).intersects_segment(from, from + way):
					var path := AABB(from, Vector3.ZERO).expand(from + way)
					near = near.merge(path) if starts else path
					starts[k] = from
			if starts.is_empty():
				continue
			for surface in part.mesh.get_surface_count():
				var material := part.get_active_material(surface) as StandardMaterial3D
				if material == null:
					continue
				var arrays := part.mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
				for n in reaching(points, order, near.grow(0.01)):
					var a := points[order[n]]
					var b := points[order[n + 1]]
					var c := points[order[n + 2]]
					# Front faces wind clockwise.
					if (c - a).cross(b - a).dot(way) > 0.0:
						continue
					for k in starts:
						var hit: Variant = Geometry3D.segment_intersects_triangle(starts[k], starts[k] + way, a, b, c)
						if hit == null or (nearest.has(k) and starts[k].distance_to(hit) >= nearest[k].gap):
							continue
						var found := {"gap": starts[k].distance_to(hit), "material": material, "tint": Color.WHITE, "repeats": 1.0}
						if arrays[Mesh.ARRAY_COLOR]:
							var share := Geometry3D.get_triangle_barycentric_coords(hit, a, b, c)
							var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
							found.tint = colors[order[n]] * share.x + colors[order[n + 1]] * share.y + colors[order[n + 2]] * share.z
						if arrays[Mesh.ARRAY_TEX_UV]:
							var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
							var painted := absf((uvs[order[n + 1]] - uvs[order[n]]).cross(uvs[order[n + 2]] - uvs[order[n]]))
							found.repeats = sqrt(painted / maxf((b - a).cross(c - a).length(), 0.0001))
						nearest[k] = found
	return nearest.values()


## Where the triangles start that may reach into a box. Nearly all of a building's
## don't, and this passes over those quickly.
static func reaching(points: PackedVector3Array, order: PackedInt32Array, box: AABB) -> PackedInt32Array:
	var found := PackedInt32Array()
	var low := box.position
	var high := box.end
	for n in range(0, order.size(), 3):
		var a := points[order[n]]
		var b := points[order[n + 1]]
		var c := points[order[n + 2]]
		if (a.x <= low.x and b.x <= low.x and c.x <= low.x) or (a.x >= high.x and b.x >= high.x and c.x >= high.x) \
				or (a.z <= low.z and b.z <= low.z and c.z <= low.z) or (a.z >= high.z and b.z >= high.z and c.z >= high.z) \
				or (a.y <= low.y and b.y <= low.y and c.y <= low.y) or (a.y >= high.y and b.y >= high.y and c.y >= high.y):
			continue
		found.append(n)
	return found


static func _whole(found: Dictionary) -> StandardMaterial3D:
	var like: StandardMaterial3D = found.material
	var tint: Color = found.tint
	var made: StandardMaterial3D = like.duplicate()
	made.vertex_color_use_as_albedo = false
	made.albedo_color = tint if like.vertex_color_is_srgb else tint.linear_to_srgb()
	made.albedo_color.a = 1.0
	made.uv1_triplanar = true
	made.uv1_scale = Vector3.ONE * float(found.repeats)
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made

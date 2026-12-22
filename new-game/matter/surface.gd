class_name Surface
## Finds what a wall or floor looks like at a spot, so that something new can
## be made to match it.

## Parts that don't make a wall or a floor.
const TRIM := ["win", "door", "castle_door", "timber", "iron", "gold", "bronze", "dial", "lantern", "banner", "target", "dark"]


## A material that matches most of these spots, for a shape with no UVs of its
## own. Null if nothing is found. The spots can be up to 0.3 m off the surface.
static func matching(buildings: Array[Node], spots: PackedVector3Array, normal: Vector3) -> StandardMaterial3D:
	var found: Array[Dictionary] = []
	for spot in spots:
		var here := _at(buildings, spot, normal)
		if here:
			found.append(here)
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


## The visible triangle nearest a spot: its material, tint, and how many times
## its picture repeats in a metre.
static func _at(buildings: Array[Node], spot: Vector3, normal: Vector3) -> Dictionary:
	var nearest := INF
	var found := {}
	for building in buildings:
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			var into := part.global_transform.affine_inverse()
			var from := into * (spot + normal * 0.3)
			var way := into.basis * -normal
			if not part.mesh.get_aabb().grow(0.05).intersects_segment(from, from + way * 0.6):
				continue
			for surface in part.mesh.get_surface_count():
				var material := part.get_active_material(surface) as StandardMaterial3D
				if material == null:
					continue
				var arrays := part.mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
				for n in range(0, order.size(), 3):
					var a := points[order[n]]
					var b := points[order[n + 1]]
					var c := points[order[n + 2]]
					var hit: Variant = Geometry3D.segment_intersects_triangle(from, from + way * 0.6, a, b, c)
					# Front faces wind clockwise.
					if hit == null or from.distance_to(hit) >= nearest or (c - a).cross(b - a).dot(way) > 0.0:
						continue
					nearest = from.distance_to(hit)
					found = {"material": material, "tint": Color.WHITE, "repeats": 1.0}
					if arrays[Mesh.ARRAY_COLOR]:
						var share := Geometry3D.get_triangle_barycentric_coords(hit, a, b, c)
						var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
						found.tint = colors[order[n]] * share.x + colors[order[n + 1]] * share.y + colors[order[n + 2]] * share.z
					if arrays[Mesh.ARRAY_TEX_UV]:
						var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
						var painted := absf((uvs[order[n + 1]] - uvs[order[n]]).cross(uvs[order[n + 2]] - uvs[order[n]]))
						found.repeats = sqrt(painted / maxf((b - a).cross(c - a).length(), 0.0001))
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

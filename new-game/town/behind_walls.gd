class_name BehindWalls
extends OccluderInstance3D
## What stands behind a wall, a floor or a roof isn't drawn, to save work for the tablet. Glass,
## doors and whatever melts away right in front of the camera hide nothing.

## A face hides what is behind it if it is at least this big, in square metres.
const HIDES_FROM := 0.2

static var all: Array[BehindWalls] = []

## The same faces where they are in the town, to find out which side of them the camera is on.
var _faces := TriangleMesh.new()
var _around: AABB


## Lets a finished building hide what is behind it. `thin` are the paints that hide nothing.
static func fit(building: Node3D, thin: Array) -> void:
	for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if String(part.name).contains("_glass") or String(part.name).contains("_leaves"):
			continue
		var faces := _big_faces(part.mesh, thin)
		if faces.is_empty():
			continue
		var walls := BehindWalls.new()
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(faces, PackedInt32Array(range(faces.size())))
		walls.occluder = shape
		walls._faces.create_from_faces(part.global_transform * faces)
		walls._around = part.global_transform * part.get_aabb()
		part.add_child(walls)


## Is one of these walls between two places?
static func between(one: Vector3, other: Vector3) -> bool:
	for walls in all:
		if walls._around.intersects_segment(one, other) and walls._faces.intersect_segment(one, other):
			return true
	return false


static func _big_faces(mesh: Mesh, thin: Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var paint := mesh.surface_get_material(surface) as BaseMaterial3D
		if paint == null or paint.resource_name in thin or paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for n in range(0, order.size(), 3):
			var a := corners[order[n]]
			var b := corners[order[n + 1]]
			var c := corners[order[n + 2]]
			if (b - a).cross(c - a).length() >= HIDES_FROM * 2.0:
				faces.append_array([a, b, c])
	return faces


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)

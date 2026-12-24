extends SceneTree
## Gives every wall, floor and roof of the finished buildings its tags, and every door and
## window, by the paint that is on it, and saves them as town/building_tags.json. After a
## building has changed, run:
##
## godot --headless --path . -s res://tools/tag_buildings.gd
##
## A building is seen as a few meshes, each paint a surface of its own, and is solid as another
## one that nobody sees. So every solid face is asked at some spots which paint is seen there.
## It gets the tags of each paint that covers enough of it, those of the biggest first. The
## doors and windows are known by the number that is written on each corner of their meshes.
## What the paints mean is in matter/tags.json.

const FILE := "res://town/building_tags.json"
## Paint this far in front of a solid face, or behind it, is what is seen of it.
const NEAR := 0.4
## Paint counts if it covers this much of a face.
const COUNTS := 0.12
## Spots for each square metre of a face, and the most that one face gets.
const SPOTS := 4.0
const MOST_SPOTS := 24
## The meshes are sorted into boxes this wide, so that only what is near a spot is looked at.
const BOX := 1.0
## The parts of a building that open.
const LEAVES: Array[String] = ["glass", "leaves", "leaves_inside"]

var _a := PackedVector3Array()
var _b := PackedVector3Array()
var _c := PackedVector3Array()
var _faces := PackedVector3Array()
var _paints: Array[String] = []
var _boxes: Dictionary[Vector3i, PackedInt32Array] = {}


func _initialize() -> void:
	var all := {}
	var world := (load("res://main.tscn") as PackedScene).instantiate()
	for building in BuildingTags.BUILDINGS:
		var model := world.get_node(building) as Node3D
		for body: StaticBody3D in model.find_children("*_solid", "StaticBody3D", true, false):
			all[String(body.name)] = _tag(model, body)
	world.free()
	var lines: Array[String] = []
	for body: String in all:
		lines.append("\t%s: %s" % [JSON.stringify(body), JSON.stringify(all[body])])
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("{\n%s\n}\n" % ",\n".join(lines))
	file.close()
	quit()


func _tag(model: Node3D, body: StaticBody3D) -> Dictionary:
	var building := String(body.name).trim_suffix("_solid")
	_read_paint(model, building)
	var holder := body.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var faces := (holder.shape as ConcavePolygonShape3D).get_faces()
	var into := _in(model, holder)
	var tags: Array = []
	var letters := PackedByteArray()
	var unseen := 0
	var by_first := {}
	for n in range(0, faces.size(), 3):
		var its := _of_face(into * faces[n], into * faces[n + 1], into * faces[n + 2])
		if its.is_empty():
			unseen += 1
			its = _of_nearest(into * ((faces[n] + faces[n + 1] + faces[n + 2]) / 3.0))
		if not tags.has(its):
			tags.append(its)
		letters.append(BuildingTags.FIRST_LETTER + tags.find(its))
		by_first[its[0]] = by_first.get(its[0], 0) + 1
	var leaves := _tag_leaves(model, building)
	print("%s: %d faces, %d of them with no paint near, %s. %d doors and windows: %s" % [building, letters.size(), unseen, by_first, leaves.size(), leaves])
	return {"is": BuildingTags.stamp(faces), "tags": tags, "of": letters.get_string_from_ascii(), "leaves": leaves}


## The tags of every door and window, in the order of the building's own list of them.
func _tag_leaves(model: Node3D, building: String) -> Array:
	var covers: Array[Dictionary] = []
	for part in LEAVES:
		var drawn := model.find_child("%s_%s" % [building, part], true, false) as MeshInstance3D
		if drawn == null:
			continue
		for surface in drawn.mesh.get_surface_count():
			var paint := drawn.mesh.surface_get_material(surface).resource_name
			var arrays := drawn.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var numbers: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			for n in range(0, order.size(), 3):
				# The shaders count them from 1, and 0 stands still.
				var leaf := int(numbers[order[n]].x + 0.5) - 1
				if leaf < 0:
					continue
				while covers.size() <= leaf:
					covers.append({})
				var big := (points[order[n + 1]] - points[order[n]]).cross(points[order[n + 2]] - points[order[n]]).length()
				covers[leaf][paint] = covers[leaf].get(paint, 0.0) + big
	return covers.map(_words_of)


## The words of every paint that covers enough, those of the biggest first.
func _words_of(covers: Dictionary) -> Array:
	var most := covers.keys()
	most.sort_custom(func(one: String, other: String) -> bool: return covers[one] > covers[other])
	var sum := 0.0
	for paint: String in most:
		sum += covers[paint]
	var tags: Array = []
	for paint: String in most:
		if covers[paint] < sum * COUNTS:
			continue
		if Tags.of_paint(paint).is_empty():
			push_error("No tags for the paint \"%s\" in matter/tags.json" % paint)
		for word: String in Tags.of_paint(paint):
			if not tags.has(word):
				tags.append(word)
	return tags


## Every triangle that is seen of a building, with its paint, sorted into boxes.
func _read_paint(model: Node3D, building: String) -> void:
	_a.clear()
	_b.clear()
	_c.clear()
	_faces.clear()
	_paints.clear()
	_boxes.clear()
	for part: MeshInstance3D in model.find_children(building + "_*", "MeshInstance3D", true, false):
		var opens := LEAVES.has(String(part.name).trim_prefix(building + "_"))
		var into := _in(model, part)
		for surface in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(surface).resource_name
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			var numbers: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if opens and arrays[Mesh.ARRAY_TEX_UV2] else PackedVector2Array()
			for n in range(0, order.size(), 3):
				# What opens is tagged by itself. A pane that stands still is a part of the wall.
				if not numbers.is_empty() and numbers[order[n]].x > 0.5:
					continue
				_add(into * points[order[n]], into * points[order[n + 1]], into * points[order[n + 2]], paint)


func _add(a: Vector3, b: Vector3, c: Vector3, paint: String) -> void:
	var way := (b - a).cross(c - a)
	if way.length() < 0.000001:
		return
	var nth := _a.size()
	_a.append(a)
	_b.append(b)
	_c.append(c)
	_faces.append(way.normalized())
	_paints.append(paint)
	var low := Vector3i(((a.min(b).min(c) - Vector3.ONE * 0.05) / BOX).floor())
	var high := Vector3i(((a.max(b).max(c) + Vector3.ONE * 0.05) / BOX).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				var box := Vector3i(x, y, z)
				if not _boxes.has(box):
					_boxes[box] = PackedInt32Array()
				_boxes[box].append(nth)


## The tags of one solid face. Empty if no paint is near it.
func _of_face(a: Vector3, b: Vector3, c: Vector3) -> Array:
	var way := (b - a).cross(c - a)
	if way.length() < 0.000001:
		return []
	var facing := way.normalized()
	var many := clampi(ceili(way.length() * 0.5 * SPOTS), 1, MOST_SPOTS)
	var covers := {}
	for n in many:
		# Spread evenly, the first in the middle.
		var u := fmod(1.0 / 3.0 + n * 0.7548777, 1.0)
		var v := fmod(1.0 / 3.0 + n * 0.5698403, 1.0)
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var paint := _paint_at(a + (b - a) * u + (c - a) * v, facing)
		if paint != "":
			covers[paint] = covers.get(paint, 0.0) + 1.0
	return _words_of(covers)


## The tags of a solid face with no paint in front of it, like the one that keeps people behind
## a railing: those of the nearest paint round its middle.
func _of_nearest(at: Vector3) -> Array:
	var best := ""
	var least := INF
	var here := Vector3i((at / BOX).floor())
	for x in range(here.x - 1, here.x + 2):
		for y in range(here.y - 1, here.y + 2):
			for z in range(here.z - 1, here.z + 2):
				for nth in _boxes.get(Vector3i(x, y, z), PackedInt32Array()) as PackedInt32Array:
					var far := at.distance_to(_nearest_on(nth, at))
					if far < least:
						least = far
						best = _paints[nth]
	return ["stone"] if best == "" else Array(Tags.of_paint(best))


func _nearest_on(nth: int, at: Vector3) -> Vector3:
	var on := at - _faces[nth] * _faces[nth].dot(at - _a[nth])
	var part := Geometry3D.get_triangle_barycentric_coords(on, _a[nth], _b[nth], _c[nth])
	if part.x >= 0.0 and part.y >= 0.0 and part.z >= 0.0:
		return on
	var best := Geometry3D.get_closest_point_to_segment(at, _a[nth], _b[nth])
	for other: Vector3 in [Geometry3D.get_closest_point_to_segment(at, _b[nth], _c[nth]), Geometry3D.get_closest_point_to_segment(at, _c[nth], _a[nth])]:
		if at.distance_to(other) < at.distance_to(best):
			best = other
	return best


## The paint that is seen nearest to a spot on a solid face.
func _paint_at(at: Vector3, facing: Vector3) -> String:
	var from := at + facing * NEAR
	var to := at - facing * NEAR
	var best := ""
	var least := INF
	var looked: Dictionary[int, bool] = {}
	for step: float in [0.0, 1.0, -1.0]:
		for nth in _boxes.get(Vector3i(((at + facing * NEAR * step) / BOX).floor()), PackedInt32Array()) as PackedInt32Array:
			if looked.has(nth) or absf(_faces[nth].dot(facing)) < 0.7:
				continue
			looked[nth] = true
			var met: Variant = Geometry3D.segment_intersects_triangle(from, to, _a[nth], _b[nth], _c[nth])
			if met != null and at.distance_to(met as Vector3) < least:
				least = at.distance_to(met as Vector3)
				best = _paints[nth]
	return best


## Where a part is in its model.
func _in(model: Node3D, part: Node3D) -> Transform3D:
	var at := part.transform
	var over := part.get_parent()
	while over != model:
		at = (over as Node3D).transform * at
		over = over.get_parent()
	return at

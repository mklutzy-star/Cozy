class_name Opening
extends StaticBody3D
## A way through a wall. The stone parts like a curtain, and closes again later.
## The wall's own mesh and collision are swapped for copies with a hole cut in
## them, so it works on any building.

const STAYS := 30.0
const TALL := 2.15
const DEEPEST := 14.0
## The hole starts this far in front of the wall, to clear ledges and plinths.
const BEFORE := 0.9
## The steepest the floor can be.
const SLOPE := 0.65

static var current: Opening

## The solid parts of the world that can be opened.
var buildings: Array[Node] = []
var player: Player
var wide := 1.3

var _deep := 0.6
var _far_floor := 0.0
## How far the sloping floor runs out past the wall on each side, so that it can
## be walked.
var _apron := 0.05
var _swapped: Array = []
var _shapes: Array[CollisionShape3D] = []
var _leaves: Array[MeshInstance3D] = []
var _time := 0.0
var _skin: StandardMaterial3D
var _closing := false


## Cuts the hole. Place the opening first: its origin at the foot of the wall,
## z pointing in. False if there is no other side within reach.
func open() -> bool:
	var meshes := _meshes_near()
	_deep = _find_depth(meshes)
	if _deep < 0.0:
		return false
	_find_far_floor()
	_skin = _find_skin()
	current = self
	collision_layer = Matter.GROUND
	collision_mask = 0
	var low := minf(_far_floor, 0.0) + 0.02
	var hole := AABB(Vector3(-wide / 2.0, low, -BEFORE), Vector3(wide, _top() - low, _deep + BEFORE + 0.15))
	for part in meshes:
		var cut := _cut_mesh(part, hole)
		if cut:
			_swapped.append([part, part.mesh])
			part.mesh = cut
	for shape in _shapes_near():
		_cut_shape(shape, hole)
	_line()
	_part_curtain()
	Matter.current.water.recheck()
	return true


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _closing:
		return
	_time += delta
	if _time > STAYS and not _is_someone_inside():
		close()


func close() -> void:
	_closing = true
	var shut := create_tween().set_parallel()
	for n in 2:
		var side := -1.0 if n == 0 else 1.0
		_leaves[n].visible = true
		shut.tween_property(_leaves[n], "scale:x", 1.0, 0.8)
		shut.tween_property(_leaves[n], "position:x", side * wide / 4.0, 0.8)
	await shut.finished
	_restore()
	queue_free()


## True if the detective or something of theirs would be shut in.
func is_inside(spot: Vector3) -> bool:
	var at := global_transform.affine_inverse() * spot
	return absf(at.x) < wide / 2.0 + 0.35 and at.z > -0.7 and at.z < _deep + 0.7 and at.y > -2.0 and at.y < _top()


func _is_someone_inside() -> bool:
	return is_inside(player.global_position) or Matter.current.things.any(func(t: Thing) -> bool:
		return t.is_inside_tree() and not t.freeze and is_inside(t.global_position))


func _exit_tree() -> void:
	_restore()


func _restore() -> void:
	for pair: Array in _swapped:
		if is_instance_valid(pair[0]):
			pair[0].mesh = pair[1]
	_swapped.clear()
	for shape in _shapes:
		if is_instance_valid(shape):
			shape.disabled = false
	_shapes.clear()
	if current == self:
		current = null
		if Matter.current and Matter.current.is_inside_tree():
			Matter.current.water.recheck()


# --- Finding the wall ------------------------------------------------------------

func _meshes_near() -> Array[MeshInstance3D]:
	var reach := AABB(Vector3(-wide / 2.0, 0.0, -BEFORE), Vector3(wide, TALL, DEEPEST))
	var found: Array[MeshInstance3D] = []
	for building in buildings:
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			var here := global_transform.affine_inverse() * part.global_transform
			if (here * part.mesh.get_aabb()).intersects(reach):
				found.append(part)
	return found


## How far in the stone goes: the first face that looks the other way, unless
## another wall stands right against it.
func _find_depth(meshes: Array[MeshInstance3D]) -> float:
	var crossings: Array[Vector2] = []
	for part in meshes:
		var here := global_transform.affine_inverse() * part.global_transform
		var faces := here * part.mesh.get_faces()
		for n in range(0, faces.size(), 3):
			var a := faces[n]
			var b := faces[n + 1]
			var c := faces[n + 2]
			if maxf(a.x, maxf(b.x, c.x)) < 0.0 or minf(a.x, minf(b.x, c.x)) > 0.0:
				continue
			var at: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.013, 1.1, -0.5), Vector3.BACK, a, b, c)
			if at != null:
				# Godot winds front faces clockwise.
				crossings.append(Vector2(at.z, signf((c - a).cross(b - a).z)))
	crossings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for n in crossings.size():
		if crossings[n].x < 0.12 or crossings[n].y < 0.0:
			continue
		if n + 1 < crossings.size() and crossings[n + 1].x - crossings[n].x < 0.35:
			continue
		return crossings[n].x if crossings[n].x < DEEPEST - 0.6 else -1.0
	return -1.0


func _find_far_floor() -> void:
	var beyond := global_transform * Vector3(0, 1.7, _deep + 0.5)
	var hit := Matter.current.ray(beyond, beyond + Vector3.DOWN * 3.0, Matter.GROUND)
	_far_floor = hit.position.y - global_position.y if hit else 0.0
	if absf(_far_floor) > 1.7:
		_far_floor = 0.0
	_apron = maxf(0.05, absf(_far_floor) / SLOPE - _deep)


func _top() -> float:
	return TALL + maxf(_far_floor, 0.0)


func _shapes_near() -> Array[CollisionShape3D]:
	var middle := global_transform * Vector3(0, TALL / 2.0, _deep / 2.0)
	var reach := Vector3(wide, TALL, _deep + 1.0).length() / 2.0
	var found: Array[CollisionShape3D] = []
	for building in buildings:
		for shape: CollisionShape3D in building.find_children("*", "CollisionShape3D", true, false):
			var size := INF
			if shape.shape is BoxShape3D:
				size = shape.shape.size.length() / 2.0
			elif shape.shape is CylinderShape3D:
				size = Vector2(shape.shape.radius, shape.shape.height / 2.0).length()
			if not shape.disabled and shape.global_position.distance_to(middle) < reach + size:
				found.append(shape)
	return found


# --- Cutting ---------------------------------------------------------------------

## A copy of the mesh with the hole cut out, or null if the hole misses it.
func _cut_mesh(part: MeshInstance3D, hole: AABB) -> ArrayMesh:
	var here := global_transform.affine_inverse() * part.global_transform
	var made := ArrayMesh.new()
	var touched := false
	for surface in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = here * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
		var kept := PackedInt32Array()
		for n in range(0, indices.size(), 3):
			var three := [indices[n], indices[n + 1], indices[n + 2]]
			var pieces: Variant = _cut_triangle(points[three[0]], points[three[1]], points[three[2]], hole)
			if pieces == null:
				kept.append_array(three)
				continue
			touched = true
			for piece: Array in pieces:
				var first := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				for corner: Array in piece:
					_add_corner(arrays, three, corner[1])
				for k in range(1, piece.size() - 1):
					kept.append_array([first, first + k, first + k + 1])
		if kept.is_empty():
			# Materials go by surface number, so an empty surface keeps its place.
			kept = PackedInt32Array([0, 0, 0])
		arrays[Mesh.ARRAY_INDEX] = kept
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, part.get_active_material(surface))
	return made if touched else null


## Mixes the three corners' colours, texture places and so on by weight.
func _add_corner(arrays: Array, three: Array, weights: Vector3) -> void:
	for kind in Mesh.ARRAY_INDEX:
		if arrays[kind] == null:
			continue
		if kind == Mesh.ARRAY_TANGENT:
			for n in 4:
				arrays[kind].append(arrays[kind][three[0] * 4 + n])
		elif arrays[kind].size() > maxi(three[0], maxi(three[1], three[2])):
			arrays[kind].append(arrays[kind][three[0]] * weights.x + arrays[kind][three[1]] * weights.y + arrays[kind][three[2]] * weights.z)


## What is left of a triangle outside the hole, as pieces of [point, weights].
## Null if the hole misses it.
func _cut_triangle(a: Vector3, b: Vector3, c: Vector3, hole: AABB) -> Variant:
	var low := a.min(b).min(c)
	var high := a.max(b).max(c)
	if high.x <= hole.position.x or high.y <= hole.position.y or high.z <= hole.position.z \
			or low.x >= hole.end.x or low.y >= hole.end.y or low.z >= hole.end.z:
		return null
	var pieces := []
	var inside := [[a, Vector3(1, 0, 0)], [b, Vector3(0, 1, 0)], [c, Vector3(0, 0, 1)]]
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var limit := hole.position[axis] if side < 0.0 else hole.end[axis]
			var within := []
			var without := []
			for n in inside.size():
				var here: Array = inside[n]
				var next: Array = inside[(n + 1) % inside.size()]
				var over := (float(here[0][axis]) - limit) * side
				var then := (float(next[0][axis]) - limit) * side
				(without if over > 0.0 else within).append(here)
				if (over > 0.0) != (then > 0.0):
					var t := over / (over - then)
					var edge := [(here[0] as Vector3).lerp(next[0], t), (here[1] as Vector3).lerp(next[1], t)]
					within.append(edge)
					without.append(edge)
			if without.size() > 2:
				pieces.append(without)
			inside = within
			if inside.size() < 3:
				# It only passed by a corner, so nothing was cut.
				return null
	return pieces


func _cut_shape(from: CollisionShape3D, hole: AABB) -> void:
	var faces: PackedVector3Array
	if from.shape is ConcavePolygonShape3D:
		faces = from.shape.get_faces()
	elif from.shape is BoxShape3D:
		var box := BoxMesh.new()
		box.size = from.shape.size
		faces = box.get_faces()
	elif from.shape is CylinderShape3D:
		var drum := CylinderMesh.new()
		drum.top_radius = from.shape.radius
		drum.bottom_radius = from.shape.radius
		drum.height = from.shape.height
		drum.radial_segments = 16
		faces = drum.get_faces()
	else:
		return
	var here := global_transform.affine_inverse() * from.global_transform
	var points := here * faces
	var kept := PackedVector3Array()
	var touched := false
	for n in range(0, points.size(), 3):
		var pieces: Variant = _cut_triangle(points[n], points[n + 1], points[n + 2], hole)
		if pieces == null:
			kept.append_array([points[n], points[n + 1], points[n + 2]])
			continue
		touched = true
		for piece: Array in pieces:
			for k in range(1, piece.size() - 1):
				kept.append_array([piece[0][0], piece[k][0], piece[k + 1][0]])
	if not touched:
		return
	from.disabled = true
	_shapes.append(from)
	if from.get_parent() is DoorsAndWindows:
		# A door in the way is gone until the wall closes.
		return
	_solid(kept)


func _solid(faces: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)


# --- The way through -------------------------------------------------------------

## Paint that matches the wall around the hole.
func _find_skin() -> StandardMaterial3D:
	var spots := PackedVector3Array()
	for side: float in [-0.6, 0.0, 0.6]:
		for high: float in [0.5, 1.2, 1.9]:
			spots.append(global_transform * Vector3(side, high, 0.0))
	var skin := Surface.matching(buildings, spots, -global_basis.z.normalized())
	return skin if skin else StandardMaterial3D.new()


## Sides, a top and a floor, which slopes if one side is higher.
func _line() -> void:
	var half := wide / 2.0
	# Uphill the slope starts outside the wall. Downhill it ends past it.
	# Either way it carries on into the ground, which may fall away there.
	var start := -_apron
	var end := _deep + 0.05
	var bottom := 0.015
	var top := _far_floor + 0.015
	if _far_floor < 0.0:
		start = -0.05
		end = _deep + _apron
	var slope := _far_floor / (end - start)
	if _far_floor > 0.2:
		start -= 1.0
		bottom -= slope
	elif _far_floor < -0.2:
		end += 1.0
		top += slope
	var high := _top()
	var floor_corners := [Vector3(-half, bottom, start), Vector3(half, bottom, start), Vector3(half, top, end), Vector3(-half, top, end)]
	var low := minf(_far_floor, 0.0)
	var near := [Vector3(half, low, -0.05), Vector3(half, high, -0.05), Vector3(-half, high, -0.05), Vector3(-half, low, -0.05)]
	var walls: Array = [floor_corners]
	for n in 3:
		walls.append([near[n], near[n + 1], near[n + 1] + Vector3.BACK * (_deep + 0.1), near[n] + Vector3.BACK * (_deep + 0.1)])
	var faces := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for wall: Array in walls:
		for n: int in [0, 1, 2, 0, 2, 3]:
			faces.append(wall[n])
			tool.add_vertex(wall[n])
	tool.generate_normals()
	var lining := MeshInstance3D.new()
	lining.mesh = tool.commit()
	lining.material_override = _skin
	add_child(lining)
	_solid(faces)


func _part_curtain() -> void:
	var part := create_tween().set_parallel()
	for n in 2:
		var side := -1.0 if n == 0 else 1.0
		var slab := BoxMesh.new()
		slab.size = Vector3(wide / 2.0, _top(), 0.1)
		var leaf := MeshInstance3D.new()
		leaf.mesh = slab
		leaf.material_override = _skin
		leaf.position = Vector3(side * wide / 4.0, _top() / 2.0, 0.03)
		leaf.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(leaf)
		_leaves.append(leaf)
		part.tween_property(leaf, "scale:x", 0.02, 1.0).set_trans(Tween.TRANS_SINE)
		part.tween_property(leaf, "position:x", side * wide / 2.0, 1.0).set_trans(Tween.TRANS_SINE)
	part.finished.connect(func() -> void:
		for leaf in _leaves:
			leaf.visible = false)

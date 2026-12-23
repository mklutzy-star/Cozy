class_name WallHole
extends RefCounted
## A way through the wall of a building: a box that is cut out of whatever is seen and solid
## there. The building's own meshes and shapes have copies with the hole in them for as long
## as it is there. When it is mended they are made again from what they were at first, with
## the holes that are left, so it makes no difference which of them came first.

const TALL := 2.15
## No wall is thicker than this, in metres.
const DEEPEST := 14.0
## It starts this far in front of the wall, to clear ledges and plinths.
const BEFORE := 0.9
## The way in may be this much higher or lower on the other side.
const STEP := 1.1
## The steepest that its floor can be.
const SLOPE := 0.65
## From the place that was hit down to the ground.
const DOWN := 3.4
## Where one can't be, there may be room so far to the side.
const ASIDE: Array[float] = [0.0, 0.2, -0.2, 0.4, -0.4, 0.6, -0.6, 0.8, -0.8, 1.0, -1.0, 1.2, -1.2, 1.4, -1.4]
## Air this deep between two walls is a room, and less is a crack.
const CRACK := 0.35
## Of the things one behind the other in a wall, so many are looked at.
const MOST_WALLS := 24
const BODY := Vector2(0.29, 1.6)

static var all: Array[WallHole] = []
## What each mesh and each shape was before anybody cut it.
static var _meshes: Dictionary[MeshInstance3D, Mesh] = {}
static var _shapes: Dictionary[CollisionShape3D, Shape3D] = {}
static var _bounds: Dictionary[Node, AABB] = {}

## At the foot of the wall on the outside. Its z goes in.
var place := Transform3D.IDENTITY
var wide := 1.2
var deep := 0.5
## How much higher the floor is on the other side.
var far_floor := 0.0
var is_through := false
## Why there can be none here.
var why := ""

var _parts: Array[MeshInstance3D] = []
var _solids: Array[CollisionShape3D] = []


## The nearest place to this one on a wall where a way through leads somewhere, with nothing in
## front of it on either side. Where there is none, `why` says so and `deep` is 0.
static func find(at: Vector3, normal: Vector3, across: float) -> WallHole:
	var first: WallHole = null
	for aside in ASIDE:
		var hole := WallHole.new()
		hole.wide = across
		if hole._try(at, normal, aside):
			return hole
		hole.deep = 0.0
		if first == null:
			first = hole
	return first


func _try(at: Vector3, normal: Vector3, aside: float) -> bool:
	var out := Vector3(normal.x, 0.0, normal.z).normalized()
	var on := at + Vector3.UP.cross(out) * aside
	var under := Matter.current.ray(on + out * 0.5, on + out * 0.5 + Vector3.DOWN * DOWN, Matter.GROUND)
	if under.is_empty() or under.normal.y < 0.7:
		why = "There is no ground to walk on in front of it."
		return false
	place = Transform3D(Basis.looking_at(out, Vector3.UP), Vector3(on.x, (under.position as Vector3).y, on.z))
	if not _is_flat():
		why = "The wall is not flat enough there."
		return false
	deep = _find_depth()
	if deep <= 0.0:
		why = "There is nothing behind this wall."
		return false
	var beyond := place * Vector3(0.0, 1.7, deep + 0.55)
	var floor_there := Matter.current.ray(beyond, beyond + Vector3.DOWN * (1.7 + STEP), Matter.GROUND)
	if floor_there.is_empty():
		why = "There is no floor on the other side."
		return false
	far_floor = (floor_there.position as Vector3).y - place.origin.y
	if far_floor > STEP or not _has_room(far_floor, deep + 0.55) or not _has_room(0.0, -0.6):
		why = "Something stands in the way there."
		return false
	if _is_taken():
		why = "There is a door or a window there already, or something hangs on the wall."
		return false
	return true


## The hole itself, seen from its place.
func box() -> AABB:
	var low := minf(far_floor, 0.0) + 0.02
	return AABB(Vector3(-wide / 2.0, low, -BEFORE), Vector3(wide, top() - low, deep + BEFORE + 0.15))


func top() -> float:
	return TALL + maxf(far_floor, 0.0)


## Whether a place is in it, or within arm's reach of either end.
func holds(at: Vector3, near := 0.7) -> bool:
	var there := place.affine_inverse() * at
	return absf(there.x) < wide / 2.0 + 0.35 and there.z > -near and there.z < deep + near and there.y > -1.0 and there.y < top()


# --- Is there a place for it -------------------------------------------------------------

## The wall is there over the whole of it, and level with itself.
func _is_flat() -> bool:
	var hits := 0
	for side: float in [-0.42, 0.0, 0.42]:
		for high: float in [0.5, 1.2, 1.9]:
			var hit := Matter.current.ray(place * Vector3(side * wide, high, -0.45), place * Vector3(side * wide, high, 0.3), Matter.GROUND)
			if hit and absf(hit.normal.y) < 0.3 and place.basis.z.dot(hit.normal) < -0.8:
				hits += 1
	return hits >= 8


## How far in the stone goes: whatever is entered has to be left again, and then there has to
## be air. Rays from the front find where things are entered, and rays from the back where
## they are left.
func _find_depth() -> float:
	var crossings: Array[Vector2] = []
	for way: float in [1.0, -1.0]:
		var from := -0.5 if way > 0.0 else DEEPEST
		for n in MOST_WALLS:
			var hit := _front_ahead(from, -0.5 if way < 0.0 else DEEPEST)
			if is_inf(hit):
				break
			crossings.append(Vector2(hit, way))
			from = hit + way * 0.004
	crossings.sort_custom(func(one: Vector2, other: Vector2) -> bool: return one.x < other.x)
	var into := 0
	for n in crossings.size():
		into += int(crossings[n].y)
		if into > 0 or crossings[n].x < 0.05:
			continue
		if n + 1 < crossings.size() and crossings[n + 1].x - crossings[n].x < CRACK:
			continue
		return crossings[n].x if crossings[n].x < DEEPEST - 0.6 else -1.0
	return -1.0


## Where the first front of something solid is on the way from one depth to another, or INF.
## Doors and furniture don't count.
func _front_ahead(from: float, to: float) -> float:
	var ask := PhysicsRayQueryParameters3D.create(place * Vector3(0.013, 1.1, from), place * Vector3(0.013, 1.1, to), Matter.GROUND, _movables())
	ask.hit_back_faces = false
	ask.hit_from_inside = false
	var hit := Matter.current.get_world_3d().direct_space_state.intersect_ray(ask)
	return (place.affine_inverse() * (hit.position as Vector3)).z if hit else INF


static func _movables() -> Array[RID]:
	var them: Array[RID] = []
	for house in DoorsAndWindows.all:
		them.append(house.get_rid())
	for room in Furnishings.all:
		them.append(room.get_rid())
	return them


## Whether somebody can stand at this depth, in the middle of the way or a little to one side.
func _has_room(up: float, into: float) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = BODY.x
	body.height = BODY.y
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = Matter.GROUND | Matter.BIG
	for side: float in [0.0, 0.16, -0.16, 0.3, -0.3]:
		ask.transform = Transform3D(Basis.IDENTITY, place * Vector3(side, up, into) + Vector3.UP * (BODY.y / 2.0 + 0.12))
		if Matter.current.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return true
	return false


## Whether a door, a window or something on the wall is where it would be.
func _is_taken() -> bool:
	var hole := box().grow(0.08)
	hole.position.z = -0.25
	hole.size.z = deep + 0.5
	var into := place.affine_inverse()
	for house in DoorsAndWindows.all:
		if not house.reaches(place.origin, 1.0):
			continue
		for leaf in house.leaves:
			var one := into * house.global_transform * leaf.hinge
			var other := into * house.global_transform * (leaf.hinge + leaf.across)
			if hole.intersects(AABB(one, Vector3.ZERO).expand(other).expand(other + Vector3.UP * leaf.tall).grow(0.05)):
				return true
	for room in Furnishings.all:
		for piece in room.pieces:
			if not piece.gone and piece.place.origin.distance_to(place.origin) < DEEPEST and hole.intersects((into * piece.place) * piece.box):
				return true
	return all.any(func(hole_there: WallHole) -> bool: return hole_there.place.origin.distance_to(place.origin) < (hole_there.wide + wide) / 2.0 + 0.3)


# --- Cutting --------------------------------------------------------------------------------

## Makes the hole. The work is done beside the game, so it takes a few frames. `before` is
## waited for, and then all of it is there in one moment.
func cut(before := Callable()) -> void:
	_parts = _parts_near()
	_solids = _solids_near()
	all.append(self)
	await _make(before)
	is_through = true


## The wall is whole again.
func mend() -> void:
	is_through = false
	all.erase(self)
	await _make(Callable())


## Every mesh and shape that this one goes through, with all the holes that are in it now.
func _make(before: Callable) -> void:
	var meshes: Dictionary[MeshInstance3D, Mesh] = {}
	for part in _parts:
		if is_instance_valid(part):
			meshes[part] = await _cut_mesh(part)
	var shapes: Dictionary[CollisionShape3D, Array] = {}
	for solid in _solids:
		if is_instance_valid(solid):
			shapes[solid] = await _cut_shape(solid)
	if before.is_valid():
		await before.call()
	for part in meshes:
		if not is_instance_valid(part):
			continue
		if not _meshes.has(part):
			_meshes[part] = part.mesh
		if meshes[part] == _meshes[part]:
			_meshes.erase(part)
		part.mesh = meshes[part]
	for solid in shapes:
		if not is_instance_valid(solid):
			continue
		if not _shapes.has(solid):
			_shapes[solid] = solid.shape
		if shapes[solid][0] == _shapes[solid]:
			_shapes.erase(solid)
			solid.remove_meta("faces")
		else:
			# The tags of a building go by the number that each face had at first.
			solid.set_meta("faces", shapes[solid][1])
		solid.shape = shapes[solid][0]
	for lost: Variant in _meshes.keys():
		if not is_instance_valid(lost):
			_meshes.erase(lost)
	for lost: Variant in _shapes.keys():
		if not is_instance_valid(lost):
			_shapes.erase(lost)
	for lost: Variant in _bounds.keys():
		if not is_instance_valid(lost):
			_bounds.erase(lost)
	if Matter.current and Matter.current.is_inside_tree():
		Matter.current.water.recheck.call_deferred(AABB(place.origin, Vector3.ZERO).grow(deep + 2.0))


func _parts_near() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for building in _buildings_near():
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if part.get_parent() is Furnishings or part.mesh == null:
				continue
			if ((place.affine_inverse() * part.global_transform) * part.mesh.get_aabb()).intersects(box()):
				found.append(part)
	return found


## The buildings that it goes through.
func _buildings_near() -> Array[Node]:
	var into := place.affine_inverse()
	return Matter.current.buildings().filter(func(building: Node) -> bool: return (into * _bounds_of(building)).intersects(box()))


## All that is seen of a building. It doesn't change, so it is looked at once.
static func _bounds_of(building: Node) -> AABB:
	if not _bounds.has(building):
		var bounds := AABB()
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if part.mesh:
				var one := part.global_transform * part.mesh.get_aabb()
				bounds = bounds.merge(one) if bounds.has_surface() else one
		_bounds[building] = bounds
	return _bounds[building]


## What is solid there of the walls themselves. Doors and furniture aren't cut.
func _solids_near() -> Array[CollisionShape3D]:
	var found: Array[CollisionShape3D] = []
	for building in _buildings_near():
		for solid: CollisionShape3D in building.find_children("*", "CollisionShape3D", true, false):
			var body := solid.get_parent() as CollisionObject3D
			if body == null or body is DoorsAndWindows or body is Furnishings or body.collision_layer & Matter.GROUND == 0 or solid.shape == null or solid.disabled:
				continue
			var bounds := _room_of(solid.shape)
			if not bounds.has_volume() or ((place.affine_inverse() * solid.global_transform) * bounds).intersects(box()):
				found.append(solid)
	return found


## The box that a shape is in. A whole building has none: it is there if the building is.
static func _room_of(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		return AABB((shape as BoxShape3D).size / -2.0, (shape as BoxShape3D).size)
	if shape is CylinderShape3D:
		var wide_and_tall := Vector3((shape as CylinderShape3D).radius * 2.0, (shape as CylinderShape3D).height, (shape as CylinderShape3D).radius * 2.0)
		return AABB(wide_and_tall / -2.0, wide_and_tall)
	var bounds := AABB()
	if shape is ConvexPolygonShape3D:
		var corners := (shape as ConvexPolygonShape3D).points
		bounds.position = corners[0]
		for corner in corners:
			bounds = bounds.expand(corner)
	return bounds


## The holes that go through something, seen from where it is.
func _holes_in(it: Node3D, bounds: AABB) -> Array[WallHole]:
	return all.filter(func(hole: WallHole) -> bool: return ((hole.place.affine_inverse() * it.global_transform) * bounds).intersects(hole.box()))


func _cut_mesh(part: MeshInstance3D) -> Mesh:
	var whole: Mesh = _meshes.get(part, part.mesh)
	var made: Mesh = whole
	for hole in _holes_in(part, whole.get_aabb()):
		made = await cut_out(made, hole.place.affine_inverse() * part.global_transform, hole.box())
	return made


## A mesh without what is in a box. `here` takes its points to where the box is. It is the
## same mesh if the box misses it.
static func cut_out(mesh: Mesh, here: Transform3D, hole: AABB) -> Mesh:
	var made := ArrayMesh.new()
	var touched := false
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var cut_up: Array = await _beside(_cut_arrays.bind(arrays, here, hole))
		touched = touched or cut_up[1] as bool
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cut_up[0] as Array)
		made.surface_set_material(surface, mesh.surface_get_material(surface))
	return made if touched else mesh


## [the shape, the first number of each of its faces]
func _cut_shape(solid: CollisionShape3D) -> Array:
	var whole: Shape3D = _shapes.get(solid, solid.shape)
	var faces := faces_of(whole)
	var bounds := AABB(faces[0], Vector3.ZERO)
	for point in faces:
		bounds = bounds.expand(point)
	@warning_ignore("integer_division")
	var numbers := PackedInt32Array(range(faces.size() / 3))
	var touched := false
	for hole in _holes_in(solid, bounds):
		var cut_up: Array = await _beside(_cut_faces.bind(faces, numbers, hole.place.affine_inverse() * solid.global_transform, hole.box()))
		touched = touched or cut_up[2] as bool
		faces = cut_up[0]
		numbers = cut_up[1]
	if not touched:
		return [whole, numbers]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = not whole is ConcavePolygonShape3D or (whole as ConcavePolygonShape3D).backface_collision
	return [shape, numbers]


## Does something beside the game, and waits for it frame by frame.
static func _beside(work: Callable) -> Variant:
	var done := []
	var task := WorkerThreadPool.add_task(func() -> void: done.append(work.call()))
	while not WorkerThreadPool.is_task_completed(task):
		await (Engine.get_main_loop() as SceneTree).process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return done[0]


## [the arrays with the hole cut out, whether anything was cut]
static func _cut_arrays(arrays: Array, here: Transform3D, hole: AABB) -> Array:
	var points: PackedVector3Array = here * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var kept := PackedInt32Array()
	var done := 0
	for n in Surface.reaching(points, indices, hole):
		var three := [indices[n], indices[n + 1], indices[n + 2]]
		var pieces: Variant = _cut_triangle(points[three[0]], points[three[1]], points[three[2]], hole)
		if pieces == null:
			continue
		kept.append_array(indices.slice(done, n))
		done = n + 3
		for piece: Array in pieces:
			var first := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for corner: Array in piece:
				_add_corner(arrays, three, corner[1])
			for k in range(1, piece.size() - 1):
				kept.append_array([first, first + k, first + k + 1])
	if done > 0:
		kept.append_array(indices.slice(done))
		# Materials go by surface number, so an empty surface keeps its place.
		arrays[Mesh.ARRAY_INDEX] = kept if kept else PackedInt32Array([0, 0, 0])
	return [arrays, done > 0]


## [the faces without the hole, the number that each had, whether anything was cut]
static func _cut_faces(faces: PackedVector3Array, numbers: PackedInt32Array, here: Transform3D, hole: AABB) -> Array:
	var points := here * faces
	var back := here.affine_inverse()
	var kept := PackedVector3Array()
	var their := PackedInt32Array()
	var done := 0
	for n in Surface.reaching(points, PackedInt32Array(range(points.size())), hole):
		var pieces: Variant = _cut_triangle(points[n], points[n + 1], points[n + 2], hole)
		if pieces == null:
			continue
		kept.append_array(faces.slice(done, n))
		@warning_ignore("integer_division")
		their.append_array(numbers.slice(done / 3, n / 3))
		done = n + 3
		for piece: Array in pieces:
			for k in range(1, piece.size() - 1):
				kept.append_array([back * (piece[0][0] as Vector3), back * (piece[k][0] as Vector3), back * (piece[k + 1][0] as Vector3)])
				@warning_ignore("integer_division")
				their.append(numbers[n / 3])
	if done == 0:
		return [faces, numbers, false]
	kept.append_array(faces.slice(done))
	@warning_ignore("integer_division")
	their.append_array(numbers.slice(done / 3))
	return [kept, their, true]


## Mixes the three corners' colours, places in the picture and so on by weight.
static func _add_corner(arrays: Array, three: Array, weights: Vector3) -> void:
	for kind in Mesh.ARRAY_INDEX:
		if arrays[kind] == null:
			continue
		if kind == Mesh.ARRAY_TANGENT:
			for n in 4:
				arrays[kind].append(arrays[kind][three[0] * 4 + n])
		elif arrays[kind].size() > maxi(three[0], maxi(three[1], three[2])):
			arrays[kind].append(arrays[kind][three[0]] * weights.x + arrays[kind][three[1]] * weights.y + arrays[kind][three[2]] * weights.z)


## What is left of a triangle outside a box, as pieces of [point, weights]. Null if the box
## misses it after all.
static func _cut_triangle(a: Vector3, b: Vector3, c: Vector3, hole: AABB) -> Variant:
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


# --- What a shape is made of ---------------------------------------------------------------

## The faces of any solid shape, three points each.
static func faces_of(shape: Shape3D) -> PackedVector3Array:
	if shape is ConcavePolygonShape3D:
		return (shape as ConcavePolygonShape3D).get_faces()
	if shape is BoxShape3D:
		var box_there := BoxMesh.new()
		box_there.size = (shape as BoxShape3D).size
		return box_there.get_faces()
	if shape is CylinderShape3D:
		var drum := CylinderMesh.new()
		drum.top_radius = (shape as CylinderShape3D).radius
		drum.bottom_radius = drum.top_radius
		drum.height = (shape as CylinderShape3D).height
		drum.radial_segments = 16
		return drum.get_faces()
	if shape is ConvexPolygonShape3D:
		return _hull((shape as ConvexPolygonShape3D).points)
	return PackedVector3Array()


## Every side of the body that these points are the corners of.
static func _hull(points: PackedVector3Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var found: Array[Plane] = []
	for i in points.size():
		for j in points.size():
			for k in points.size():
				if i == j or j == k or i == k:
					continue
				var side := Plane(points[i], points[j], points[k])
				if side.normal == Vector3.ZERO or found.any(func(other: Plane) -> bool: return other.normal.dot(side.normal) > 0.9999 and absf(other.d - side.d) < 0.001):
					continue
				var on := PackedVector3Array()
				var is_side := true
				for point in points:
					var off := side.distance_to(point)
					if off > 0.001:
						is_side = false
						break
					if off > -0.001:
						on.append(point)
				if not is_side:
					continue
				found.append(side)
				faces.append_array(_fan(on, side.normal))
	return faces


## A flat side of any number of corners as triangles that face this way.
static func _fan(corners: PackedVector3Array, normal: Vector3) -> PackedVector3Array:
	var middle := Vector3.ZERO
	for corner in corners:
		middle += corner / corners.size()
	var across := (corners[0] - middle).normalized()
	var up := normal.cross(across)
	var order: Array[Vector3] = []
	order.assign(corners)
	# Front faces wind clockwise.
	order.sort_custom(func(one: Vector3, other: Vector3) -> bool: return atan2((one - middle).dot(up), (one - middle).dot(across)) > atan2((other - middle).dot(up), (other - middle).dot(across)))
	var faces := PackedVector3Array()
	for n in range(1, order.size() - 1):
		faces.append_array([order[0], order[n], order[n + 1]])
	return faces

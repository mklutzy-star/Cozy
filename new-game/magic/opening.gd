class_name Opening
extends StaticBody3D
## A way through a wall. Its stones move aside, and come back later.
## The wall's own mesh and collision are swapped for copies with a hole cut in
## them, so it works on any building.

const STAYS := 30.0
const TALL := 2.15
const DEEPEST := 14.0
## The hole starts this far in front of the wall, to clear ledges and plinths.
const BEFORE := 0.9
## The steepest the floor can be.
const SLOPE := 0.65
## Stones across and up that the wall comes apart into.
const COLUMNS := 4
const ROWS := 6
## Seconds they shiver before they move.
const SHIVERS := 0.42
## Grit falls this many seconds before it closes.
const WARNS := 5.0
const DUST := Color("c2b59c")

## All that are open, the oldest first. Each holds a copy of its wall from before
## it was cut, so they have to close in turn, the last one first.
static var all: Array[Opening] = []

## The solid parts of the world that can be opened.
var buildings: Array[Node] = []
var player: Player
var spell: LastingSpell
var wide := 1.3
## The stone has been cut, and there is a way to the other side.
var is_through := false

var _deep := 0.6
var _far_floor := 0.0
## How far the sloping floor runs out past the wall on each side, so that it can
## be walked.
var _apron := 0.05
var _swapped: Array = []
var _shapes: Array[CollisionShape3D] = []
## The stones that move aside: {part, middle, side, wait}.
var _blocks: Array[Dictionary] = []
var _since_dust := 0.0
var _skin: StandardMaterial3D
var _closing := false


## Place the opening first: its origin at the foot of the wall, z pointing in.
## False if there is no other side within reach.
func open() -> bool:
	var meshes := _meshes_near()
	_deep = _find_depth(meshes)
	if _deep < 0.0:
		return false
	_find_far_floor()
	all.append(self)
	collision_layer = Matter.GROUND
	collision_mask = 0
	_cut(meshes)
	return true


## Cuts the hole. It is done over several frames, so that the game doesn't stop.
func _cut(meshes: Array[MeshInstance3D]) -> void:
	set_physics_process(false)
	var low := minf(_far_floor, 0.0) + 0.02
	var hole := AABB(Vector3(-wide / 2.0, low, -BEFORE), Vector3(wide, _top() - low, _deep + BEFORE + 0.15))
	_skin = _find_skin()
	await get_tree().physics_frame
	var cuts: Dictionary[MeshInstance3D, ArrayMesh] = {}
	for part in meshes:
		var cut := _cut_mesh(part, hole)
		if cut:
			cuts[part] = cut
			await get_tree().physics_frame
	for shape in _shapes_near():
		if _cut_shape(shape, hole):
			await get_tree().physics_frame
	for part in cuts:
		_swapped.append([part, part.mesh])
		part.mesh = cuts[part]
	_line()
	_add_blocks()
	_part_stones()
	Matter.current.water.recheck()
	is_through = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _closing:
		return
	_since_dust += delta
	if (not is_instance_valid(spell) or spell.left() < WARNS) and _since_dust > 0.5:
		# Grit runs down from the top: it is about to close.
		_since_dust = 0.0
		add_child(Shapes.clods(Vector3(randf_range(-0.4, 0.4) * wide, _top() - 0.05, randf_range(0.0, _deep)), DUST.darkened(0.2), 6, 0.035, 0.3))
	if not is_instance_valid(spell) and all.back() == self and not _is_someone_inside():
		close()


## The floor just past the other side.
func far_side() -> Vector3:
	return global_transform * Vector3(0, _far_floor, _deep + 0.4)


## The stones come back, last out first in, and land with a thud.
func close() -> void:
	_closing = true
	var shut := create_tween().set_parallel()
	for block in _blocks:
		block.part.visible = true
		_place_block(block, 1.0)
		shut.tween_method(func(t: float) -> void: _place_block(block, t), 1.0, 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.42 - block.wait * 0.8 + randf() * 0.06)
	await shut.finished
	for n in 5:
		get_parent().add_child(Shapes.smoke(global_transform * Vector3(randf_range(-0.5, 0.5) * wide, _top() * n / 5.0, -0.12), DUST, 3, 0.5, 0.5, 0.9))
	if player.global_position.distance_to(global_position) < 12.0:
		player.arm().shake(0.09)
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
	if all.has(self):
		all.erase(self)
		if Matter.current and Matter.current.is_inside_tree():
			Matter.current.water.recheck()


# --- Finding the wall ------------------------------------------------------------

func _meshes_near() -> Array[MeshInstance3D]:
	var reach := AABB(Vector3(-wide / 2.0, 0.0, -BEFORE), Vector3(wide, TALL, DEEPEST))
	var found: Array[MeshInstance3D] = []
	for building in buildings:
		for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if part.get_parent() is Furnishings:
				continue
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
			if not (shape.get_parent() as CollisionObject3D).get_collision_layer_value(1):
				continue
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
		var done := 0
		for n in Surface.reaching(points, indices, hole):
			var three := [indices[n], indices[n + 1], indices[n + 2]]
			var pieces: Variant = _cut_triangle(points[three[0]], points[three[1]], points[three[2]], hole)
			if pieces == null:
				continue
			touched = true
			kept.append_array(indices.slice(done, n))
			done = n + 3
			for piece: Array in pieces:
				var first := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				for corner: Array in piece:
					_add_corner(arrays, three, corner[1])
				for k in range(1, piece.size() - 1):
					kept.append_array([first, first + k, first + k + 1])
		kept.append_array(indices.slice(done))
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
## Null if the hole misses it after all.
func _cut_triangle(a: Vector3, b: Vector3, c: Vector3, hole: AABB) -> Variant:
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


## False if the hole misses it.
func _cut_shape(from: CollisionShape3D, hole: AABB) -> bool:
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
		return false
	var here := global_transform.affine_inverse() * from.global_transform
	var points := here * faces
	var kept := PackedVector3Array()
	var done := 0
	for n in Surface.reaching(points, PackedInt32Array(range(points.size())), hole):
		var pieces: Variant = _cut_triangle(points[n], points[n + 1], points[n + 2], hole)
		if pieces == null:
			continue
		kept.append_array(points.slice(done, n))
		done = n + 3
		for piece: Array in pieces:
			for k in range(1, piece.size() - 1):
				kept.append_array([piece[0][0], piece[k][0], piece[k + 1][0]])
	if done == 0:
		return false
	from.disabled = true
	_shapes.append(from)
	# A door in the way is just gone until the wall closes.
	if not from.get_parent() is DoorsAndWindows:
		kept.append_array(points.slice(done))
		_solid(kept)
	return true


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


## The stones that fill the hole. Before they move, they look like the wall.
func _add_blocks() -> void:
	var tall := _top() / ROWS
	var across := wide / COLUMNS
	for row in ROWS:
		var edges: Array[float] = [-wide / 2.0]
		# Every other row is shifted by half a stone.
		var edge := -wide / 2.0 + across * (1.0 if row % 2 == 0 else 0.5)
		while edge < wide / 2.0 - 0.01:
			edges.append(edge)
			edge += across
		edges.append(wide / 2.0)
		for n in edges.size() - 1:
			var low := Vector3(edges[n] + 0.003, row * tall + 0.003, -0.01)
			var size := Vector3(edges[n + 1] - 0.003, (row + 1) * tall - 0.003, 0.17) - low
			var middle := low + size / 2.0
			var part := MeshInstance3D.new()
			part.mesh = _block(low, size)
			part.material_override = _skin
			part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(part)
			var side := signf(middle.x) if absf(middle.x) > 0.04 else (1.0 if row % 4 == 0 else -1.0)
			_blocks.append({part = part, middle = middle, side = side, wait = absf(middle.x) * 0.22 + row * 0.03 + randf() * 0.09})


## A box whose points are where it stands in the wall, so that the wall's
## picture runs on across it, and goes with it when it moves.
static func _block(low: Vector3, size: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	var box := BoxMesh.new()
	box.size = size
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, low + size / 2.0))
	return tool.commit()


## Where a stone is on its way from its place (0) into the side of the hole (1).
func _place_block(block: Dictionary, t: float) -> void:
	var middle: Vector3 = block.middle
	var slide := smoothstep(0.2, 1.0, t)
	var at := Vector3(lerpf(middle.x, block.side * (wide / 2.0 + 0.02), slide), middle.y, middle.z - 0.16 * sin(PI * clampf(t * 1.25, 0.0, 1.0)))
	var turn := Basis(Vector3.UP, block.side * slide * 1.2).scaled_local(Vector3(1.0 - 0.94 * pow(slide, 3.0), 1.0, 1.0))
	block.part.transform = Transform3D(turn, at) * Transform3D(Basis.IDENTITY, -middle)


func _part_stones() -> void:
	_glow_in_joints()
	var part := create_tween().set_parallel()
	for block in _blocks:
		part.tween_method(func(_t: float) -> void:
			block.part.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1.5, 0)) * 0.007, 0.0, 1.0, SHIVERS)
		part.tween_method(func(t: float) -> void: _place_block(block, t), 0.0, 1.0, 0.55).set_delay(SHIVERS + block.wait)
		part.tween_callback(_shed_dust.bind(block)).set_delay(SHIVERS + block.wait + 0.1)
	part.finished.connect(func() -> void:
		for block in _blocks:
			block.part.visible = false)


func _shed_dust(block: Dictionary) -> void:
	if randf() < 0.45:
		add_child(Shapes.clods(block.middle + Vector3(0, 0, -0.15), DUST.darkened(0.25), 3, 0.05, 0.9))
	if randf() < 0.4:
		add_child(Shapes.smoke(block.middle + Vector3(0, 0, -0.2), DUST, 2, 0.4, 0.25, 0.9))


## Light runs out along the joints from where the seal lay.
func _glow_in_joints() -> void:
	var words: Dictionary = SpellBook.SPELLS.earth
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/cracks.gdshader")
	skin.set_shader_parameter("color", words.color)
	skin.set_shader_parameter("pale", words.pale)
	skin.set_shader_parameter("stones", Vector2(COLUMNS, ROWS))
	skin.set_shader_parameter("across", Vector2(wide, _top()))
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, _top())
	sheet.mesh = quad
	sheet.material_override = skin
	sheet.position = Vector3(0, _top() / 2.0, -0.035)
	sheet.rotation.y = PI
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	var glow := create_tween()
	glow.tween_method(func(grown: float) -> void: skin.set_shader_parameter("grown", grown), 0.0, 1.0, SHIVERS)
	glow.tween_method(func(fade: float) -> void: skin.set_shader_parameter("fade", fade), 1.0, 0.0, 0.25)
	glow.tween_callback(sheet.queue_free)

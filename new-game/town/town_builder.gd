@tool
class_name TownBuilder
extends RefCounted
## Builds the town from town-plan.json as plain blocks, and saves it as town.scn.
## After changing the plan, run tools/rebuild_town.gd. Every solid block has its tags: what
## the real thing will be made of.

const SQUARE := 64.0
const FLOOR := 2.9
const ROOF := 3.1
const WALL_HEIGHT := 6.5
const WALL_THICKNESS := 2.4
const PLASTER: Array[Color] = [Color(0.68, 0.62, 0.52), Color(0.62, 0.55, 0.43), Color(0.58, 0.56, 0.52), Color(0.66, 0.57, 0.47)]
const TILES: Array[Color] = [Color(0.45, 0.22, 0.18), Color(0.51, 0.29, 0.20), Color(0.38, 0.20, 0.18), Color(0.31, 0.25, 0.26)]
const LANDMARK := Color(0.38, 0.46, 0.55)
const LANDMARK_ROOF := Color(0.18, 0.28, 0.38)
const ARCH := Color(0.60, 0.47, 0.32)
const STONE := Color(0.45, 0.44, 0.42)
const TIMBER := Color(0.33, 0.27, 0.21)
const OPENING := Color(0.16, 0.13, 0.13)
## A wall is stone or plaster, and a roof has tiles.
const WALLS: Array[String] = ["stone"]
const ROOFS: Array[String] = ["clay"]
const PLANKS: Array[String] = ["wood"]

var plan := TownPlan.new()
var ground := TownPlan.heights()
var rng := RandomNumberGenerator.new()
var root := Node3D.new()
var body := StaticBody3D.new()
var paint := StandardMaterial3D.new()
var kits: Dictionary[Vector2i, BlockKit] = {}


static func build() -> Error:
	return TownBuilder.new()._build()


func _build() -> Error:
	rng.seed = 1284
	root.name = "Town"
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.1
	body.name = "TownBody"
	_add(root, body)

	for building: Dictionary in plan.data.buildings:
		if building.has("model"):
			# It has a finished model of its own, in town/church-grounds or town/castle.
			_name_board(building.name, Vector3(building.x, building.ground_y + building.height + 1.5, building.z))
		else:
			_building(building)
	for arch: Dictionary in plan.data.archways:
		_archway(arch)
	_town_wall()
	for gate: Dictionary in plan.data.gates:
		_gate(gate)
	_harbour()
	_market_cross(Vector2(290, -25))

	for square: Vector2i in kits:
		var part := MeshInstance3D.new()
		part.name = "Blocks_%d_%d" % [square.x, square.y]
		part.mesh = kits[square].commit(paint)
		_add(root, part)
	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	if error == OK:
		error = ResourceSaver.save(scene, "res://town/town.scn", ResourceSaver.FLAG_COMPRESS)
	return error


func _building(item: Dictionary) -> void:
	var house: bool = item.kind == "house"
	var turn := TownPlan.turn(item)
	var centre := Vector3(item.x, 0, item.z)
	var width: float = item.width
	var depth: float = item.depth
	var top: float = item.ground_y + item.height
	var foot: float = item.ground_y
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := centre + turn * Vector3(corner.x * width / 2.0, 0, corner.y * depth / 2.0)
		foot = minf(foot, height(at.x, at.z))
	foot -= 0.5

	var walls := PLASTER[rng.randi() % PLASTER.size()].darkened(rng.randf() * 0.12) if house else LANDMARK
	var roof := TILES[rng.randi() % TILES.size()] if house else LANDMARK_ROOF
	var kit := _kit(centre)
	# Tall landmarks are a normal building with a tower on it.
	var body_top := minf(top, item.ground_y + item.floors * 4.2 + ROOF)
	var has_tower := not house and top - body_top > 4.0
	if width < 10.0 and has_tower:
		body_top = top
		has_tower = false
	if not has_tower:
		body_top = top
	var eaves := body_top - minf(ROOF, (body_top - item.ground_y) * 0.35)
	_solid(kit, centre, turn, Vector3(width, 0, depth), foot, eaves, walls)
	if absf(width - depth) < 1.0 and not house:
		_pyramid(kit, centre + Vector3.UP * eaves, turn, Vector3(width + 0.6, body_top - eaves, depth + 0.6), roof)
	else:
		_gable(kit, centre + Vector3.UP * eaves, turn, Vector3(width + 0.3, body_top - eaves, depth + 0.7), roof, walls)
	if has_tower:
		var size := clampf(minf(width, depth) * 0.6, 4.0, 8.0)
		var at := centre
		if width > depth * 1.3:
			at -= turn * Vector3(width / 2.0 - size / 2.0, 0, 0)
		_solid(kit, at, turn, Vector3(size, 0, size), eaves, top - 3.0, walls.lightened(0.12))
		_pyramid(kit, at + Vector3.UP * (top - 3.0), turn, Vector3(size + 0.6, 3.0, size + 0.6), roof)
	_openings(kit, item, centre, turn, eaves)
	if not house:
		_name_board(item.name, Vector3(item.x, top + 1.5, item.z))


## A door and rows of windows on the front, to give the blocks a sense of scale.
func _openings(kit: BlockKit, item: Dictionary, centre: Vector3, turn: Basis, eaves: float) -> void:
	var front: float = item.depth / 2.0 + 0.04
	var step := turn * Vector3(0, 0, front)
	var doorstep := height(centre.x + step.x, centre.z + step.z)
	kit.panel(centre + step + Vector3.UP * (doorstep + 0.95), turn, Vector2(1.1, 2.2), OPENING)
	var count := maxi(int(item.width / 2.6), 1)
	for level in range(1, int(item.floors)):
		var y: float = item.ground_y + level * FLOOR + 1.4
		if y + 0.7 > eaves:
			break
		for n in count:
			var along: float = (n + 0.5) / count * item.width - item.width / 2.0
			kit.panel(centre + turn * Vector3(along, 0, front) + Vector3.UP * y, turn, Vector2(0.9, 1.2), OPENING)


## A room over a lane, with 3.2 m of headroom.
func _archway(item: Dictionary) -> void:
	var turn := TownPlan.turn(item)
	var centre := Vector3(item.x, 0, item.z)
	var kit := _kit(centre)
	var highest := -INF
	var lowest := INF
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var at := centre + turn * Vector3(x * item.width, 0, z * item.depth)
			highest = maxf(highest, height(at.x, at.z))
			lowest = minf(lowest, height(at.x, at.z))
	var under := highest + 3.2
	var eaves: float = under + (item.floors - 1) * FLOOR
	_solid(kit, centre, turn, Vector3(item.width, 0, item.depth), under, eaves, ARCH)
	_gable(kit, centre + Vector3.UP * eaves, turn * Basis(Vector3.UP, PI / 2.0), Vector3(item.depth + 0.2, 2.0, item.width + 0.4), TILES[0], ARCH)
	for side: float in [-1.0, 1.0]:
		var pier := centre + turn * Vector3(side * (item.width / 2.0 - 0.15), 0, 0)
		_solid(kit, pier, turn, Vector3(0.3, 0, item.depth), lowest - 0.5, under, ARCH.darkened(0.15))


func _town_wall() -> void:
	var points: Array = plan.data.wall
	for n in points.size() - 1:
		var from := Vector2(points[n][0], points[n][1])
		var to := Vector2(points[n + 1][0], points[n + 1][1])
		var pieces := maxi(int(from.distance_to(to) / 6.0), 1)
		for piece in pieces:
			var a := from.lerp(to, float(piece) / pieces)
			var b := from.lerp(to, float(piece + 1) / pieces)
			if not _in_gate((a + b) / 2.0):
				_run(a, b, WALL_THICKNESS, WALL_HEIGHT, 1.0, STONE)
	for tower: Array in plan.data.wall_towers:
		var at := Vector3(tower[0], 0, tower[1])
		var y := maxf(height(at.x, at.z), -1.5)
		var kit := _kit(at)
		kit.drum(at + Vector3.UP * (y - 6.0), 3.4, 16.0, STONE.lightened(0.08))
		var shape := CylinderShape3D.new()
		shape.radius = 3.4
		shape.height = 16.0
		_collide(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * (y + 2.0)), WALLS)


func _in_gate(p: Vector2) -> bool:
	for gate: Dictionary in plan.data.gates:
		if p.distance_to(Vector2(gate.x, gate.z)) < gate.width / 2.0 + 0.5:
			return true
	# A gap onto the east harbour arm, which the wall would otherwise cut off.
	var arm: Array = plan.data.harbour_arms[0][0]
	return p.distance_to(Vector2(arm[0], arm[1])) < 6.0


## Two blocks with a room across the top. The way through follows the street.
func _gate(item: Dictionary) -> void:
	var small: bool = item.width < 10.0
	var turn := TownPlan.turn(item)
	if not small: # the main street runs east to west
		turn = turn * Basis(Vector3.UP, PI / 2.0)
	var centre := Vector3(item.x, 0, item.z)
	var kit := _kit(centre)
	var way := 3.0 if small else 6.0
	var y := height(centre.x, centre.z)
	var under := y + (3.6 if small else 5.5)
	var top := y + (9.0 if small else 13.0)
	var pier: float = (item.width - way) / 2.0
	for side: float in [-1.0, 1.0]:
		var at := centre + turn * Vector3(side * (way + pier) / 2.0, 0, 0)
		_solid(kit, at, turn, Vector3(pier, 0, item.depth), y - 3.0, top + (0.0 if small else 2.0), ARCH)
	_solid(kit, centre, turn, Vector3(way, 0, item.depth), under, top, ARCH.lightened(0.08))
	_name_board(item.name, centre + Vector3.UP * (top + 3.5))


func _harbour() -> void:
	var quay: Array = plan.data.quay_wall
	for n in quay.size() - 1:
		var from := Vector2(quay[n][0], quay[n][1])
		var to := Vector2(quay[n + 1][0], quay[n + 1][1])
		_level_run(from, to, 4.0, 2.3, 2.3, STONE)
	for arm: Array in plan.data.harbour_arms:
		for n in arm.size() - 1:
			var from := Vector2(arm[n][0], arm[n][1])
			var to := Vector2(arm[n + 1][0], arm[n + 1][1])
			if from.distance_to(to) > 0.5:
				# Rises gently from the quay, because the detective cannot climb steps.
				var top := minf(arm[n][2], 2.3 + n * 0.04)
				_level_run(from, to, 8.0, top, top, STONE.lightened(0.05))
	for jetty: Array in plan.data.jetties:
		var from := Vector2(jetty[0][0], jetty[0][1])
		var to := Vector2(jetty[1][0], jetty[1][1])
		_level_run(from, to, 3.2, 2.32, 2.32, TIMBER, PLANKS)


func _market_cross(at: Vector2) -> void:
	var centre := Vector3(at.x, 0, at.y)
	var y := height(at.x, at.y)
	var kit := _kit(centre)
	for step in 3:
		_solid(kit, centre, Basis.IDENTITY, Vector3(4.2 - step * 1.1, 0, 4.2 - step * 1.1), y - 0.5, y + 0.25 * (step + 1), STONE.lightened(0.1 + step * 0.05))
	_solid(kit, centre, Basis.IDENTITY, Vector3(0.5, 0, 0.5), y, y + 5.5, STONE.lightened(0.2))
	kit.box(centre + Vector3.UP * (y + 4.6), Basis.IDENTITY, Vector3(1.8, 0.4, 0.4), STONE.lightened(0.2))


## A length of town wall that stands on the ground beneath it.
func _run(a: Vector2, b: Vector2, thickness: float, tall: float, extra: float, color: Color) -> void:
	var middle := (a + b) / 2.0
	var low := minf(height(a.x, a.y), height(b.x, b.y))
	var high := maxf(height(a.x, a.y), height(b.x, b.y))
	var turn := Basis(Vector3.UP, -(b - a).angle())
	var centre := Vector3(middle.x, 0, middle.y)
	_solid(_kit(centre), centre, turn, Vector3(a.distance_to(b) + extra, 0, thickness), low - 1.5, high + tall, color)


## A length of quay or jetty with a smooth top, reaching down into the sea.
func _level_run(a: Vector2, b: Vector2, wide: float, top_a: float, top_b: float, color: Color, tags := WALLS) -> void:
	var middle := (a + b) / 2.0
	var turn := Basis(Vector3.UP, -(b - a).angle())
	var centre := Vector3(middle.x, 0, middle.y)
	_solid(_kit(centre), centre, turn, Vector3(a.distance_to(b) + 0.4, 0, wide), -9.0, (top_a + top_b) / 2.0, color, tags)


## Draws a box between two heights and makes it solid.
func _solid(kit: BlockKit, at: Vector3, turn: Basis, size: Vector3, bottom: float, top: float, color: Color, tags := WALLS) -> void:
	size.y = top - bottom
	var centre := Vector3(at.x, (top + bottom) / 2.0, at.z)
	kit.box(centre, turn, size, color)
	var shape := BoxShape3D.new()
	shape.size = size
	_collide(shape, Transform3D(turn, centre), tags)


## Draws a pitched roof that can be walked on.
func _gable(kit: BlockKit, base: Vector3, turn: Basis, size: Vector3, color: Color, ends: Color) -> void:
	kit.gable(base, turn, size, color, ends)
	_roof(base, turn, size, [Vector3(-size.x / 2.0, size.y, 0), Vector3(size.x / 2.0, size.y, 0)])


func _pyramid(kit: BlockKit, base: Vector3, turn: Basis, size: Vector3, color: Color) -> void:
	kit.pyramid(base, turn, size, color)
	_roof(base, turn, size, [Vector3(0, size.y, 0)])


func _roof(base: Vector3, turn: Basis, size: Vector3, top: Array[Vector3]) -> void:
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array(top)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			points.append(Vector3(x * size.x, 0, z * size.z))
	shape.points = points
	_collide(shape, Transform3D(turn, base), ROOFS)


func _collide(shape: Shape3D, at: Transform3D, tags: Array[String]) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	collision.set_meta("tags", Array(tags))
	_add(body, collision)


func _name_board(text: String, at: Vector3) -> void:
	var board := Label3D.new()
	board.name = "Name_" + text.replace(" ", "")
	board.text = text
	board.position = at
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.pixel_size = 0.03
	board.font_size = 48
	board.outline_size = 16
	board.visibility_range_end = 130.0
	_add(root, board)


## One mesh for each 64 m square, so squares out of view are skipped.
func _kit(at: Vector3) -> BlockKit:
	var square := Vector2i((Vector2(at.x, at.z) / SQUARE).floor())
	if not kits.has(square):
		kits[square] = BlockKit.new()
	return kits[square]


func height(x: float, z: float) -> float:
	var gx := clampf((x + 256.0) / 2.0, 0.0, 511.999)
	var gz := clampf((z + 256.0) / 2.0, 0.0, 255.999)
	var k := int(gz) * 513 + int(gx)
	return lerpf(lerpf(ground[k], ground[k + 1], fmod(gx, 1.0)), lerpf(ground[k + 513], ground[k + 514], fmod(gx, 1.0)), fmod(gz, 1.0))


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child, true)
	child.owner = root

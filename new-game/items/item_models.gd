class_name ItemModels
extends RefCounted
## Loads the item models and gives them the game's colours and small textures.

const SHADER := preload("res://items/item.gdshader")
const SURFACES := preload("res://items/surfaces.png")
## Texture repeats per metre.
const DENSITY := 4.0
const PLAIN := 0
const WOOD := 1
const CLAY := 2
const METAL := 3
const SURFACE_OF := {
	"8a6a4c": WOOD, "6f543c": WOOD, "b98d4a": WOOD, "94703c": WOOD,
	"b0603f": CLAY, "94492f": CLAY, "7d7466": CLAY, "d9c99c": CLAY,
	"3b3d45": METAL, "c7a357": METAL,
}
const HORN := "d9a95a"
## The curve of an open book's leaves: metres from the spine, and how high.
const OPEN_LEAVES: Array[Vector2] = [Vector2(0, 0.012), Vector2(0.05, 0.03), Vector2(0.106, 0.03), Vector2(0.159, 0.026), Vector2(0.212, 0.021)]
const CALF := Color("5a3626")
const LEAVES := Color("d9c99c")
const PAGE := Color("e6d9b2")
const PRINT := Color("8a7757")
const BRASS := Color("c7a357")
const SILK := Color("b0333b")

static var _meshes: Dictionary[String, ArrayMesh] = {}


static func material() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("surfaces", SURFACES)
	return made


static func mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		var arrays: Array
		if id == "candle":
			arrays = _candle().surface_get_arrays(0)
		elif id == "book":
			arrays = _book().surface_get_arrays(0)
		elif id == "book_open":
			arrays = _open_book().surface_get_arrays(0)
		else:
			var scene: Node = (load("res://items/models/%s.glb" % id) as PackedScene).instantiate()
			var part: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
			arrays = part.mesh.surface_get_arrays(0)
			scene.free()
			# The files store light values; the game's shaders want screen colours.
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for n in colors.size():
				colors[n] = colors[n].linear_to_srgb()
			arrays[Mesh.ARRAY_COLOR] = colors
		_meshes[id] = _with_surfaces(arrays)
	return _meshes[id]


## Wraps the texture round each triangle from whichever side it faces.
static func _with_surfaces(arrays: Array) -> ArrayMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		order = arrays[Mesh.ARRAY_INDEX]
	if order.is_empty():
		order = PackedInt32Array(range(points.size()))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(0, order.size(), 3):
		var a := points[order[n]]
		var face := (points[order[n + 1]] - a).cross(points[order[n + 2]] - a).abs()
		for corner in 3:
			var k := order[n + corner]
			var p := points[k] * DENSITY
			var uv := Vector2(p.x, p.y)
			if face.y > face.x and face.y > face.z:
				uv = Vector2(p.z, p.x)
			elif face.x > face.z:
				uv = Vector2(p.z, p.y)
			tool.set_uv(uv)
			tool.set_uv2(Vector2(_surface(colors[k]), 1.0 if _near(colors[k], Color(HORN)) else 0.0))
			tool.set_color(colors[k])
			tool.set_normal(normals[k])
			tool.add_vertex(points[k])
	tool.index()
	return tool.commit()


static func _surface(color: Color) -> int:
	for hex: String in SURFACE_OF:
		if _near(color, Color(hex)):
			return SURFACE_OF[hex]
	return PLAIN


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03


static func _candle() -> ArrayMesh:
	var kit := MeshKit.new()
	var iron := Color("3b3d45")
	var tallow := Color("efe6cf")
	kit.loft([[Vector3.ZERO, 0.035, 0.035], [Vector3(0, 0.008, 0), 0.05, 0.05], [Vector3(0, 0.014, 0), 0.05, 0.05]], 10, iron)
	kit.loft([[Vector3(0, 0.012, 0), 0.017, 0.017], [Vector3(0, 0.12, 0), 0.015, 0.015]], 8, tallow)
	kit.loft([[Vector3(0, 0.118, 0), 0.002, 0.002], [Vector3(0, 0.132, 0), 0.0015, 0.0015]], 4, Color("1b2236"))
	return kit.commit(null, null)


## The book of marks, shut: calf over boards, with brass corners and a ribbon.
static func _book() -> ArrayMesh:
	var kit := MeshKit.new()
	_box(kit, Vector3(-0.104, 0, -0.14), Vector3(0.11, 0.005, 0.14), CALF)
	_box(kit, Vector3(-0.1, 0.005, -0.133), Vector3(0.103, 0.041, 0.133), LEAVES)
	_box(kit, Vector3(-0.104, 0.041, -0.14), Vector3(0.11, 0.046, 0.14), CALF)
	# A round back, with the cords it is sewn on standing out.
	_box(kit, Vector3(-0.109, 0.003, -0.14), Vector3(-0.1, 0.043, 0.14), CALF)
	_box(kit, Vector3(-0.112, 0.01, -0.139), Vector3(-0.108, 0.036, 0.139), CALF)
	for n in 4:
		var z := -0.09 + 0.06 * n
		_box(kit, Vector3(-0.116, 0.006, z - 0.005), Vector3(-0.108, 0.044, z + 0.005), Color("2f1b12"))
	for x: float in [0.082, -0.1]:
		for z: float in [-0.142, 0.114]:
			_box(kit, Vector3(x, 0.0445, z), Vector3(x + 0.03, 0.048, z + 0.028), BRASS)
	# A mark in its ring, in brass, on the front.
	for n in 16:
		_bar(kit, Vector2.from_angle(TAU * n / 16) * 0.056, Vector2.from_angle(TAU * (n + 1) / 16) * 0.056)
	var tip := Vector2(0, -0.034)
	for n in 3:
		_bar(kit, tip.rotated(TAU * n / 3), tip.rotated(TAU * (n + 1) / 3))
	for piece: Array in [[Vector3(-0.012, 0.022, 0.13), Vector3(0.004, 0.024, 0.162)], [Vector3(-0.01, 0.017, 0.16), Vector3(0.006, 0.019, 0.186)]]:
		_box(kit, piece[0], piece[1], SILK)
	return kit.commit(null, null)


## The same book lying open. Its leaves swell beside the spine and thin towards
## the edge, and the left page is printed.
static func _open_book() -> ArrayMesh:
	var kit := MeshKit.new()
	_box(kit, Vector3(-0.224, 0, -0.142), Vector3(0.224, 0.005, 0.142), CALF)
	for way: float in [-1.0, 1.0]:
		for n in OPEN_LEAVES.size() - 1:
			_across(kit, way, n, Vector2(-0.134, 0.134), 0.005, 0.0, LEAVES, PAGE)
	for line in 9:
		var high := -0.108 + 0.026 * line
		for n in range(1, 4):
			_across(kit, -1.0, n, Vector2(high, high + (0.007 if line == 0 else 0.004)), 0.02, 0.0007, PRINT, PRINT)
	_box(kit, Vector3(-0.2, 0.024, 0.1), Vector3(-0.184, 0.027, 0.176), SILK)
	return kit.commit(null, null)


## One of the bands that the leaves of an open book are made of, from the spine
## out. `down` is where it starts and ends along the spine.
static func _across(kit: MeshKit, way: float, band: int, down: Vector2, low: float, lift: float, color: Color, top: Color) -> void:
	var near: Vector2 = OPEN_LEAVES[band]
	var far: Vector2 = OPEN_LEAVES[band + 1]
	if way < 0.0:
		near = OPEN_LEAVES[band + 1]
		far = OPEN_LEAVES[band]
	var corners := []
	for high: Vector2 in [Vector2(low, low), Vector2(near.y, far.y) + Vector2.ONE * lift]:
		corners.append_array([Vector3(near.x * way, high.x, down.x), Vector3(far.x * way, high.y, down.x), Vector3(far.x * way, high.y, down.y), Vector3(near.x * way, high.x, down.y)])
	_six_sides(kit, corners, color, top)


## A thin brass line lying on the front cover.
static func _bar(kit: MeshKit, from: Vector2, to: Vector2) -> void:
	var side := (to - from).orthogonal().normalized() * 0.0024
	var ends := [from - side, to - side, to + side, from + side]
	var corners := []
	for high: float in [0.0455, 0.0478]:
		for end: Vector2 in ends:
			corners.append(Vector3(end.x + 0.003, high, end.y))
	_six_sides(kit, corners, BRASS)


static func _box(kit: MeshKit, low: Vector3, high: Vector3, color: Color) -> void:
	_six_sides(kit, [low, Vector3(high.x, low.y, low.z), Vector3(high.x, low.y, high.z), Vector3(low.x, low.y, high.z),
		Vector3(low.x, high.y, low.z), Vector3(high.x, high.y, low.z), high, Vector3(low.x, high.y, high.z)], color)


## Six flat faces from the four corners underneath and the four on top.
static func _six_sides(kit: MeshKit, corners: Array, color: Color, top := color) -> void:
	for face: Array in [[0, 1, 2, 3], [7, 6, 5, 4], [4, 5, 1, 0], [5, 6, 2, 1], [6, 7, 3, 2], [7, 4, 0, 3]]:
		var first := kit.vertices.size()
		for n: int in face:
			kit.vertices.append(corners[n])
			kit.colors.append(top if face[0] == 7 else color)
		kit.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## A plain square wooden post.
static func post(tall: float) -> ArrayMesh:
	var kit := MeshKit.new()
	var wood := Color("6f543c")
	kit.loft([[Vector3(0, -0.1, 0), 0.07, 0.07], [Vector3(0, tall, 0), 0.068, 0.068]], 4, wood)
	return _with_surfaces(kit.commit(null, null).surface_get_arrays(0))

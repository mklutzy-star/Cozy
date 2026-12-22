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
	"b0603f": CLAY, "94492f": CLAY, "7d7466": CLAY,
	"3b3d45": METAL, "c7a357": METAL,
}
const HORN := "d9a95a"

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


## A plain square wooden post.
static func post(tall: float) -> ArrayMesh:
	var kit := MeshKit.new()
	var wood := Color("6f543c")
	kit.loft([[Vector3(0, -0.1, 0), 0.07, 0.07], [Vector3(0, tall, 0), 0.068, 0.068]], 4, wood)
	return _with_surfaces(kit.commit(null, null).surface_get_arrays(0))

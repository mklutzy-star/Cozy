@tool
class_name DetectiveBuilder
extends RefCounted
## Makes detective.scn out of source/detective.glb, which source/detective.py models
## in Blender from a drawing by Jullien's friend. It names the joints as
## DetectiveModel knows them and lights every surface with character.gdshader.
## After changing the .glb, run tools/rebuild_detective.gd.

const SOURCE := "res://character/source/detective.glb"
const RESULT := "res://character/detective.scn"
const NAMES := {"LeftShin": "Shin", "RightShin": "Shin", "LeftForearm": "Forearm", "RightForearm": "Forearm"}
## Where a hand turns, from its elbow, and a foot from its knee. Whatever reaches below the
## cuff is hand, and below the top of the foot is foot.
const WRIST := Vector3(0, -0.2, 0)
const CUFF := -0.219
const ANKLE := Vector3(0, -0.31, 0)
const INSTEP := -0.306
## From the wrist down to the knuckles, and round what the fingers of a closed hand curl.
const KNUCKLES := 0.066
const CURL := 0.021


static func build() -> Error:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(SOURCE, state)
	if error != OK:
		return error
	var scene := document.generate_scene(state)
	var root: Node3D = scene.find_child("Detective", true, false)
	if root != scene:
		root.owner = null
		root.get_parent().remove_child(root)
		scene.free()
	root.name = "Detective"
	root.set_script(load("res://character/detective_model.gd"))
	var materials: Dictionary[String, ShaderMaterial] = {}
	for node: Node in root.find_children("*", "", true, false):
		node.owner = root
		node.name = NAMES.get(String(node.name), node.name)
		if node is MeshInstance3D:
			_light(node, materials)
	for side: String in ["Left", "Right"]:
		var out := -1.0 if side == "Left" else 1.0
		var as_it_is := func(at: Vector3) -> Vector3: return at
		_cut(root, "Body/%sArm/Forearm" % side, CUFF, WRIST, "Hand", {"Open": as_it_is, "Fist": _curled.bind(out)})
		_cut(root, "Body/%sLeg/Shin" % side, INSTEP, ANKLE, "Foot", {"Boot": as_it_is})
	var packed := PackedScene.new()
	error = packed.pack(root)
	root.free()
	return ResourceSaver.save(packed, RESULT, ResourceSaver.FLAG_COMPRESS) if error == OK else error


## Surfaces of the same kind share a material. The coat has its own, for its swing.
static func _light(part: MeshInstance3D, materials: Dictionary[String, ShaderMaterial]) -> void:
	for n in part.mesh.get_surface_count():
		var plain: BaseMaterial3D = part.mesh.surface_get_material(n)
		var kind := "coat" if part.name == &"Coat" else plain.resource_name
		if not materials.has(kind):
			var made := ShaderMaterial.new()
			made.shader = load("res://character/character.gdshader")
			made.set_shader_parameter("albedo", plain.albedo_texture)
			made.set_shader_parameter("brightness", 0.6 if kind == "face" else 0.7)
			made.set_shader_parameter("shaded", 0.3 if kind in ["face", "hair"] else 1.0)
			if kind == "coat":
				made.set_shader_parameter("hem_start", 0.02)
			materials[kind] = made
		part.mesh.surface_set_material(n, materials[kind])


## Cuts a limb in two, so that what is below a height can turn about a joint of its own.
## That end hangs there in one or more shapes, each of which moves its points in a way.
static func _cut(root: Node, limb: String, height: float, joint: Vector3, called: String, shapes: Dictionary) -> void:
	var whole: MeshInstance3D = root.get_node(limb)
	var end := Node3D.new()
	end.name = called
	end.position = joint
	var upper := _half(whole.mesh, func(lowest: float) -> bool: return lowest >= height, func(at: Vector3) -> Vector3: return at)
	for shape: String in shapes:
		var moved: Callable = shapes[shape]
		var part := MeshInstance3D.new()
		part.name = shape
		part.mesh = _half(whole.mesh, func(lowest: float) -> bool: return lowest < height, func(at: Vector3) -> Vector3: return moved.call(at - joint))
		part.visible = end.get_child_count() == 0
		end.add_child(part)
	whole.mesh = upper
	whole.add_child(end)
	end.owner = root
	for part in end.get_children():
		part.owner = root


## The triangles of a mesh whose lowest corner is where it is wanted.
static func _half(whole: Mesh, wanted: Callable, moved: Callable) -> ArrayMesh:
	var half := ArrayMesh.new()
	for n in whole.get_surface_count():
		var read := MeshDataTool.new()
		read.create_from_surface(whole as ArrayMesh, n)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for face in read.get_face_count():
			var corners := [read.get_face_vertex(face, 0), read.get_face_vertex(face, 1), read.get_face_vertex(face, 2)]
			var lowest := INF
			for corner: int in corners:
				lowest = minf(lowest, read.get_vertex(corner).y)
			if not wanted.call(lowest):
				continue
			for corner: int in corners:
				tool.set_color(read.get_vertex_color(corner))
				tool.set_uv(read.get_vertex_uv(corner))
				tool.set_normal(read.get_vertex_normal(corner))
				tool.add_vertex(moved.call(read.get_vertex(corner)))
		tool.index()
		tool.set_material(whole.surface_get_material(n))
		tool.commit(half)
	return half


## Where a place on the open hand is once the fingers are closed. They bend at the knuckles
## and go round a handle that lies across the palm. `out` is -1 for the left hand.
static func _curled(at: Vector3, out: float) -> Vector3:
	var past := -at.y - KNUCKLES
	if past <= 0.0 or at.z < -0.036:
		return at
	var turn := past / CURL
	var from_middle := CURL + at.x * out
	return Vector3(out * (from_middle * cos(turn) - CURL + 0.001), -KNUCKLES - from_middle * sin(turn), at.z * 0.94)

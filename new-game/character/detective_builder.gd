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

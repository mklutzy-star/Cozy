class_name WarmUp
extends Node3D
## Draws every effect once while the game starts, too small to be seen or far off under
## the ground. The graphics chip only gets a shader ready when it is first drawn, and this
## way the first blow or the first splash doesn't stutter.

const FOLDERS: Array[String] = ["res://matter/", "res://flecks/", "res://weapons/"]
## These are also drawn as many at once, which counts as another shader.
const AS_MANY: Array[String] = ["mud_prints"]
## In front of the camera and under the ground.
const PLACE := Vector3(0, -1.2, -5.0)
## One of each way that the squares of an effect are drawn: cubes and flat ones. They are
## played this far off from the camera, deep under whatever is there, where they are
## drawn and never seen.
const BOTH_WAYS: Array[String] = ["clods", "splash"]
const FAR_OFF := Vector3(0, -30.0, -150.0)

## How far it has come, from 0 to 1. The loading screen stays until it has done.
var share := 0.0

## Holding on to these keeps them ready.
var _kept: Array[Resource] = []


func _ready() -> void:
	add_to_group(Menu.GETTING_READY)
	position = PLACE
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() in ["gdshader", "png"]:
				_kept.append(load(folder + file))
	var shaders := _kept.filter(func(thing: Resource) -> bool: return thing is Shader).size()
	var drawn := 0
	# Everything lit is drawn in another way once a lamp shines on it.
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.001
	lamp.omni_range = 9.0
	add_child(lamp)
	for thing in _kept:
		if thing is Shader and thing != Flecks.SHADER:
			var skin := ShaderMaterial.new()
			skin.shader = thing
			_add_dot(MeshInstance3D.new(), skin)
			if thing.resource_path.get_file().get_basename() in AS_MANY:
				_add_dot(MultiMeshInstance3D.new(), skin)
			await get_tree().process_frame
			drawn += 1
			share = 0.5 * drawn / shaders
	await _ready_the_squares()
	await get_tree().create_timer(0.5).timeout
	share = 1.0
	for child in get_children():
		child.queue_free()


## The squares of every effect are worked out ahead, one effect a frame. Then one of each
## way of drawing them is played, so that both of their shaders are ready too.
func _ready_the_squares() -> void:
	var names := FleckRecipes.names()
	for n in names.size():
		Flecks.prepare(names[n], 1.0)
		share = 0.5 + 0.45 * (n + 1) / names.size()
		await get_tree().process_frame
	for what in BOTH_WAYS:
		var squares := Flecks.burst(what, (get_parent() as Node3D).to_global(FAR_OFF))
		add_child(squares)
		# What stands behind a wall isn't drawn, but these have to be.
		for part: GeometryInstance3D in squares.find_children("*", "GeometryInstance3D", true, false):
			part.ignore_occlusion_culling = true
	for n in 3:
		await get_tree().process_frame


func _add_dot(part: GeometryInstance3D, skin: ShaderMaterial) -> void:
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.0001
	if part is MultiMeshInstance3D:
		part.multimesh = MultiMesh.new()
		part.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		part.multimesh.use_custom_data = true
		part.multimesh.mesh = dot
		part.multimesh.instance_count = 1
		part.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	else:
		part.mesh = dot
	part.material_override = skin
	part.ignore_occlusion_culling = true
	part.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	add_child(part)

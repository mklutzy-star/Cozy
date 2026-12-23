class_name WarmUp
extends Node3D
## Draws every effect once while the game starts, too small to be seen. The
## graphics chip only gets a shader ready when it is first drawn, and this way
## the first cast of a spell doesn't stutter.

const FOLDERS := ["res://magic/", "res://magic/look/", "res://matter/"]
## These are also drawn as many at once, which counts as another shader.
const AS_MANY := ["smoke", "petal", "plant", "vine_leaf", "flecks", "ice", "traces", "mud_prints", "ball", "leaves", "tree", "flames", "cloud", "ray"]
## In front of the camera and under the ground.
const PLACE := Vector3(0, -1.2, -5.0)

## How far it has come, from 0 to 1. The loading screen stays until it has done.
var share := 0.0

## Holding on to these keeps them ready.
var _kept: Array[Resource] = []


func _ready() -> void:
	add_to_group(Menu.GETTING_READY)
	position = PLACE
	for folder: String in FOLDERS:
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
		if thing is Shader:
			var skin := ShaderMaterial.new()
			skin.shader = thing
			_add_dot(MeshInstance3D.new(), skin)
			if thing.resource_path.get_file().get_basename() in AS_MANY:
				_add_dot(MultiMeshInstance3D.new(), skin)
			await get_tree().process_frame
			drawn += 1
			share = 0.9 * drawn / shaders
	for bits: GeometryInstance3D in [Shapes.sparks(Vector3.ZERO, Color.WHITE, 1, 0.0, 0.1, 0.0001), Shapes.clods(Vector3.ZERO, Color.WHITE, 1, 0.0001, 0.0), Shapes.line([Color.WHITE, Color.WHITE], 0.0001, 0.5)]:
		# One burst would be over, and freed, within a single slow frame.
		if bits is CPUParticles3D:
			bits.one_shot = false
		add_child(bits)
		await get_tree().process_frame
		# There is no line behind something that hasn't moved.
		bits.position.x += 0.5
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	share = 1.0
	for child in get_children():
		child.queue_free()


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
	part.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	add_child(part)

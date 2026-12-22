class_name Island
extends Node3D
## Answers questions about the ground.

@onready var _west: CollisionShape3D = $GroundBody/West
@onready var _east: CollisionShape3D = $GroundBody/East


var _paving: Image


## What the ground is made of here: "stone" where it is paved, "water" under the
## sea, "soil" anywhere else.
func stuff_at(at: Vector3) -> String:
	if at.y < 0.02 and height_at(at.x, at.z) < 0.0:
		return "water"
	if _paving == null:
		var chunk: MeshInstance3D = $Ground.get_child(0)
		_paving = (chunk.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("paving").get_image()
	var size := _paving.get_size()
	var x := clampi(int((at.x + 256.0) * 2.0), 0, size.x - 1)
	var y := clampi(int((at.z + 256.0) * 2.0), 0, size.y - 1)
	return "stone" if _paving.get_pixel(x, y).r > 0.5 else "soil"


## Sunlight plays on the ground while it is seen from under water.
func light_the_bed(strength: float) -> void:
	($Ground.get_child(0).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("caustics", strength)


## The ground's own paint, for something raised out of it.
func raised_ground() -> ShaderMaterial:
	var chunk: MeshInstance3D = $Ground.get_child(0)
	var paint: ShaderMaterial = chunk.mesh.surface_get_material(0).duplicate()
	paint.set_shader_parameter("raised", true)
	return paint


## The height of the sea or the tarn over a spot, or -1000 where it is dry.
func water_level(x: float, z: float) -> float:
	var ground := height_at(x, z)
	var from_tarn := (Vector2(x, z) - IslandBuilder.TARN_CENTRE).abs()
	if ground < IslandBuilder.TARN_LEVEL and maxf(from_tarn.x, from_tarn.y) < 38.0:
		return IslandBuilder.TARN_LEVEL
	return 0.0 if ground < 0.0 else -1000.0


## No water shows inside this ball of air. A width of 0 lets it back.
func keep_dry(middle: Vector3, wide: float) -> void:
	for surface: MeshInstance3D in $Water.get_children():
		(surface.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("dry", Vector4(middle.x, middle.y, middle.z, wide))


## Ground height in metres at a world position. Sea level is 0.
func height_at(x: float, z: float) -> float:
	var half := _west if x < (_west.position.x + _east.position.x) / 2.0 else _east
	var shape: HeightMapShape3D = half.shape
	var width := shape.map_width
	var cell := half.scale.x
	var gx := clampf((x - half.position.x) / cell + (width - 1) / 2.0, 0.0, width - 1.001)
	var gz := clampf(z / cell + (width - 1) / 2.0, 0.0, width - 1.001)
	var k := int(gz) * width + int(gx)
	var data := shape.map_data
	var u := fmod(gx, 1.0)
	var v := fmod(gz, 1.0)
	# Each square of ground is two triangles, split the same way as the mesh.
	if u + v <= 1.0:
		return (data[k] + (data[k + 1] - data[k]) * u + (data[k + width] - data[k]) * v) * cell
	var far := data[k + width + 1]
	return (far + (data[k + width] - far) * (1.0 - u) + (data[k + 1] - far) * (1.0 - v)) * cell

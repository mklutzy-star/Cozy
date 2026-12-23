class_name Island
extends Node3D
## Answers questions about the ground.

@onready var _west: CollisionShape3D = $GroundBody/West
@onready var _east: CollisionShape3D = $GroundBody/East


## The pictures that the ground is painted by: where it is paved, and in green where it is
## rock.
var _painted: Dictionary[String, Image] = {}


## The trees and boulders are shapes on one body. A tree has a trunk to stand it on.
func _ready() -> void:
	for obstacle: CollisionShape3D in $ObstacleBody.get_children():
		obstacle.set_meta("tags", ["wood", "plant"] if obstacle.shape is CylinderShape3D else ["stone"])


## What the ground is made of here: stone where it is paved or bare rock, water under the
## sea, and soil anywhere else.
func tags_at(at: Vector3) -> Array:
	if at.y < 0.02 and height_at(at.x, at.z) < 0.0:
		return ["water"]
	return ["stone"] if _paint_at("paving", at).r > 0.5 or _paint_at("mask", at).g > 0.5 else ["soil"]


func _paint_at(which: String, at: Vector3) -> Color:
	if not _painted.has(which):
		_painted[which] = (($Ground.get_child(0) as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(which).get_image()
	var size := _painted[which].get_size()
	return _painted[which].get_pixel(clampi(int((at.x + 256.0) / 1024.0 * size.x), 0, size.x - 1), clampi(int((at.z + 256.0) / 512.0 * size.y), 0, size.y - 1))


## Sunlight plays on the ground while it is seen from under water.
func light_the_bed(strength: float) -> void:
	($Ground.get_child(0).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("caustics", strength)
	for chunk: MeshInstance3D in $Ground.get_children():
		if chunk.material_override:
			(chunk.material_override as ShaderMaterial).set_shader_parameter("caustics", strength)


## The ground's own paint, for something raised out of it.
func raised_ground() -> ShaderMaterial:
	var chunk: MeshInstance3D = $Ground.get_child(0)
	var paint: ShaderMaterial = chunk.mesh.surface_get_material(0).duplicate()
	paint.set_shader_parameter("raised", true)
	return paint


## Leaves the ground open inside these circles, {x, z, how wide}, and no grass grows there.
## Only the pieces of ground and grass that have a hole in them are drawn that way.
func leave_open(holes: PackedVector3Array) -> void:
	for group: Node in [$Ground, $Plants]:
		for piece in group.get_children():
			var drawn := piece as GeometryInstance3D
			if drawn == null or group == $Plants and not drawn.name.begins_with("Grass_"):
				continue
			var box := drawn.get_aabb().grow(1.0)
			var its := PackedVector3Array()
			for hole in holes:
				if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(hole.z).has_point(Vector2(hole.x, hole.y)):
					its.append(hole)
			drawn.material_override = _open_paint(drawn, its) if not its.is_empty() else null


func _open_paint(drawn: GeometryInstance3D, holes: PackedVector3Array) -> ShaderMaterial:
	var paint := drawn.material_override as ShaderMaterial
	if paint == null:
		var mesh := (drawn as MultiMeshInstance3D).multimesh.mesh if drawn is MultiMeshInstance3D else (drawn as MeshInstance3D).mesh
		paint = mesh.surface_get_material(0).duplicate()
		paint.shader = load("res://island/grass_open.gdshader" if drawn is MultiMeshInstance3D else "res://island/ground_open.gdshader")
	paint.set_shader_parameter("hole_count", holes.size())
	paint.set_shader_parameter("holes", holes)
	return paint


## The height of the sea or the tarn over a spot, or -1000 where it is dry.
func water_level(x: float, z: float) -> float:
	var ground := height_at(x, z)
	var from_tarn := (Vector2(x, z) - IslandBuilder.TARN_CENTRE).abs()
	if ground < IslandBuilder.TARN_LEVEL and maxf(from_tarn.x, from_tarn.y) < 38.0:
		return IslandBuilder.TARN_LEVEL
	return 0.0 if ground < 0.0 else -1000.0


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

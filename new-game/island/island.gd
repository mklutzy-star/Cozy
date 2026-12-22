class_name Island
extends Node3D
## Answers questions about the ground.

@onready var _west: CollisionShape3D = $GroundBody/West
@onready var _east: CollisionShape3D = $GroundBody/East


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

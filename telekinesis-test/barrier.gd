extends StaticBody3D
## A force field that stops shots and lets everything else through:
## a wall along a drawn line, or a bubble around someone or something.

@export var lasts := 20.0 ## seconds until it fades
@export var wall_height := 2.6

var around: Node3D # what a bubble stays around, null for a wall
var up := 0.0 # how far above its feet
var strength := 0.0
# Where the last shots hit, from the middle of the barrier, and how many seconds ago.
var hits: PackedVector4Array = [Vector4(0, 0, 0, 99), Vector4(0, 0, 0, 99), Vector4(0, 0, 0, 99), Vector4(0, 0, 0, 99)]

@onready var mesh: MeshInstance3D = $Mesh
@onready var material: ShaderMaterial = mesh.material_override


## Raises a wall along these points on the floor.
func raise_wall(line: PackedVector3Array) -> void:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array() # metres along the wall, metres up
	var along := 0.0
	for i in line.size():
		if i > 0:
			along += line[i].distance_to(line[i - 1])
		points.append_array([line[i], line[i] + Vector3.UP * wall_height])
		uvs.append_array([Vector2(along, 0), Vector2(along, wall_height)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	material.set_shader_parameter("wall_size", Vector2(along, wall_height))
	_appear(ribbon, Vector3(1, 0.01, 1))


## Puts a bubble around `who` that moves along with them.
func surround(who: Node3D, middle: float, radius: float) -> void:
	around = who
	up = middle
	who.tree_exited.connect(end)
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 40
	ball.rings = 20
	_appear(ball, Vector3.ONE * 0.01)


func _appear(shape: Mesh, from: Vector3) -> void:
	mesh.mesh = shape
	# Hollow, so it also stops shots fired inside it, and from both sides.
	var hollow := shape.create_trimesh_shape()
	hollow.backface_collision = true
	($Shape as CollisionShape3D).shape = hollow
	mesh.scale = from
	create_tween().tween_property(mesh, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func end() -> void:
	lasts = 0.0


## Called by shot.gd: a ripple runs out from there.
func shot_hit(at: Vector3) -> void:
	var here := to_local(at)
	hits.remove_at(0)
	hits.append(Vector4(here.x, here.y, here.z, 0.0))


func _physics_process(_delta: float) -> void:
	if is_instance_valid(around) and around.is_inside_tree():
		global_position = around.global_position + Vector3.UP * up


func _process(delta: float) -> void:
	lasts -= delta
	strength = move_toward(strength, 1.0 if lasts > 0.0 else 0.0, delta * 2.5)
	if strength == 0.0:
		queue_free()
	for i in hits.size():
		hits[i].w += delta
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("hits", hits)

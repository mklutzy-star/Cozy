class_name StoneGrip
extends Node3D
## Stones that close round the foot of a thing, for as long as Mend holds it.

const COUNT := 8

var thing: Thing

var _stones: Array[MeshInstance3D] = []
var _loose := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := thing.look.global_transform * thing.mesh.mesh.get_aabb()
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var wide := Vector2(box.size.x, box.size.z).length() * 0.36
	# Out of the ground it stands on, or loose stones on a table.
	var below := Matter.current.ray(foot + Vector3.UP * 0.1, foot + Vector3.DOWN * 0.3, Matter.GROUND | Matter.BIG, [thing.get_rid()])
	var skin: Material = ItemModels.material()
	if below and not below.collider is Thing:
		skin = SpellEffects.floor_skin(foot, get_parent())
	for n in COUNT:
		var out := Vector3(cos(TAU * n / COUNT), 0, sin(TAU * n / COUNT))
		var size := clampf(wide * randf_range(1.5, 2.2), 0.1, 0.8)
		var stone := MeshInstance3D.new()
		stone.mesh = Shapes.stone()
		stone.material_override = skin
		add_child(stone)
		_stones.append(stone)
		var turn := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)).scaled(Vector3.ONE * size)
		var to := foot + out * (wide + size * 0.1) + Vector3.UP * size * 0.1
		var from := foot + out * (wide + 0.9) - Vector3.UP * 0.3
		stone.global_transform = Transform3D(turn, from)
		var fly := create_tween()
		fly.tween_interval(0.05 * n + 0.01)
		fly.tween_method(func(t: float) -> void:
			stone.global_transform = Transform3D(turn.rotated(out.cross(Vector3.UP), (1.0 - t) * 5.0), from.lerp(to, t) + Vector3.UP * 0.55 * sin(t * PI)), 0.0, 1.0, 0.34)
		fly.tween_callback(func() -> void: get_parent().add_child(Shapes.smoke(to, Opening.DUST, 2, 0.16, 0.3, 0.5)))


func _physics_process(_delta: float) -> void:
	if not _loose and (not is_instance_valid(thing) or not thing.is_inside_tree() or thing.stuck <= 0.0):
		_fall_apart()


func _fall_apart() -> void:
	_loose = true
	for stone in _stones:
		var from := stone.global_position
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.18
		var fall := create_tween().set_parallel()
		fall.tween_property(stone, "global_position", from + out - Vector3.UP * 0.03, 0.25)
		fall.tween_property(stone, "scale", Vector3.ONE * 0.001, 0.5).set_delay(0.3)
	await get_tree().create_timer(0.9).timeout
	queue_free()

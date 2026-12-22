class_name BarrierSpells
extends RefCounted
## Threshold and Bubble.

const BARRIER_STAYS := 60.0


static func cast(sign_name: String, _power: int, target: Dictionary, _thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	var words: Dictionary = SpellBook.SPELLS.barrier
	match sign_name:
		"":
			_threshold(target.gap, words, caster, sheet)


## White lines draw themselves corner to corner across the gap.
static func _threshold(gap: Dictionary, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = Matter.BARRIER
	wall.collision_mask = 0
	caster.add_child(wall)
	wall.global_transform = Transform3D(gap.turn, gap.at)
	var half: float = gap.wide / 2.0
	var tall: float = gap.tall
	var box := BoxShape3D.new()
	box.size = Vector3(gap.wide, tall + 0.6, 0.08)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = tall / 2.0 - 0.2
	wall.add_child(shape)

	var corners: Array[Vector2] = [Vector2(-half, 0), Vector2(half, 0), Vector2(half, tall), Vector2(-half, tall)]
	var mids: Array[Vector2] = [Vector2(0, 0), Vector2(half, tall / 2.0), Vector2(0, tall), Vector2(-half, tall / 2.0)]
	var lines: Array = [[corners[0], corners[2]], [corners[1], corners[3]]]
	for n in 4:
		lines.append([mids[n], mids[(n + 1) % 4]])
		lines.append([corners[n], corners[(n + 1) % 4]])
		lines.append([corners[n], mids[(n + 1) % 4]])
		lines.append([corners[n], mids[(n + 2) % 4]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in lines.size():
		var from: Vector2 = lines[n][0]
		var to: Vector2 = lines[n][1]
		var side := (to - from).orthogonal().normalized() * 0.011
		var start := 0.6 * n / lines.size()
		Shapes.strip(PackedVector3Array([_flat(from - side), _flat(to - side)]), PackedVector3Array([_flat(from + side), _flat(to + side)]), tool, start, start + 0.4)
	var lattice := SpellEffects.drawn(tool.commit(), words.pale)
	wall.add_child(lattice)
	var pane := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(gap.wide, tall)
	pane.mesh = glass
	pane.position.y = tall / 2.0
	pane.material_override = Shapes.flat(words.color, 0.16)
	wall.add_child(pane)

	var skin: ShaderMaterial = lattice.material_override
	var life := caster.create_tween()
	life.tween_method(func(t: float) -> void: skin.set_shader_parameter("head", t), 0.0, 1.05, 1.3)
	Matter.current.water.recheck.call_deferred()
	# The paper is pinned in the middle, facing whoever cast it.
	var side := signf((caster.player.global_position - (gap.at as Vector3)).dot((gap.turn as Basis).z))
	var facing := (gap.turn as Basis) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	SpellEffects.float_to(sheet, Transform3D(facing, (gap.at as Vector3) + Vector3.UP * minf(tall * 0.55, 1.4) + facing.z * 0.05), caster)
	var spell := SpellEffects.last("barrier", "", BARRIER_STAYS, caster, sheet, 3.0)
	await spell.ended
	life.kill()
	shape.disabled = true
	pane.visible = false
	var fade := caster.create_tween()
	fade.tween_method(func(t: float) -> void: skin.set_shader_parameter("tail", t), 0.0, 1.05, 0.9)
	fade.tween_callback(wall.queue_free)
	await caster.get_tree().physics_frame
	Matter.current.water.recheck()


static func _flat(point: Vector2) -> Vector3:
	return Vector3(point.x, point.y, 0)

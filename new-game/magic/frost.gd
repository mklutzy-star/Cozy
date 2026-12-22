class_name Frost
extends Node3D
## A patch of frost. Fires in it go out, puddles set hard, water in pails and
## jugs freezes, wet things stick where they are, and it is slippery to walk on.

const STAYS := 30.0

static var all: Array[Frost] = []

var normal := Vector3.UP
var reach := 1.3
var spell: LastingSpell

var _skin := ShaderMaterial.new()
var _spikes := MeshInstance3D.new()
var _going := false


static func slippery(at: Vector3) -> bool:
	return all.any(func(frost: Frost) -> bool:
		return frost.normal.y > 0.7 and not frost._going and frost.global_position.distance_to(at) < frost.reach * 0.9)


func _ready() -> void:
	all.append(self)
	var sheet := MeshInstance3D.new()
	sheet.mesh = Shapes.drape(global_position, normal, reach, 10)
	_skin.shader = load("res://matter/frost.gdshader")
	_skin.set_shader_parameter("seed", randf() * 20.0)
	_skin.set_shader_parameter("grown", 0.0)
	sheet.material_override = _skin
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	_spikes.mesh = _crystals()
	var skin := Shapes.flat(Color.WHITE, 1.0, true)
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	_spikes.material_override = skin
	_spikes.scale = Vector3.ONE * 0.01
	add_child(_spikes)
	var grow := create_tween().set_parallel()
	grow.tween_method(func(grown: float) -> void: _skin.set_shader_parameter("grown", grown), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	grow.tween_property(_spikes, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	spell.join(self)
	spell.ended.connect(melt)
	Matter.current.heated.connect(func(at: Vector3) -> void:
		if at.distance_to(global_position) < reach + 0.3:
			melt())


func _exit_tree() -> void:
	all.erase(self)


func melt() -> void:
	if _going:
		return
	_going = true
	if is_instance_valid(spell):
		spell.part(self)
	if spell == null or spell.lasts > Matter.STAYS_FROZEN:
		Matter.current.water.melt(global_position, reach)
	var melting := create_tween().set_parallel()
	melting.tween_method(func(fade: float) -> void: _skin.set_shader_parameter("fade", fade), 1.0, 0.0, 2.5)
	melting.tween_property(_spikes, "scale", Vector3(0.6, 0.01, 0.6), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	melting.chain().tween_callback(queue_free)


## Leaning spikes of ice, mostly round the rim.
func _crystals() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var lie := Shapes.upright_on(normal)
	for n in 15:
		var turn := TAU * n / 15.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0, sin(turn))
		var tall := randf_range(0.1, 0.3) * minf(reach, 1.3)
		var at := lie * out * reach * randf_range(0.45, 0.88)
		var hit := Matter.current.ray(global_position + at + normal * 0.4, global_position + at - normal * 0.5, Matter.GROUND | Matter.BIG)
		if hit.is_empty():
			continue
		at = hit.position - global_position - normal * 0.02
		var up := lie * Vector3(out.x * 0.5, 1.0, out.z * 0.5).normalized()
		var side := up.cross(lie * out).normalized()
		var front := side.cross(up)
		var wide := tall * 0.17
		var base: Array[Vector3] = []
		var neck: Array[Vector3] = []
		for k in 5:
			var ring := side * cos(TAU * k / 5.0) + front * sin(TAU * k / 5.0)
			base.append(at + ring * wide)
			neck.append(at + ring * wide * 0.85 + up * tall * 0.68)
		for k in 5:
			var next := (k + 1) % 5
			for corner: Array in [[base[k], 0], [neck[k], 1], [base[next], 0], [base[next], 0], [neck[k], 1], [neck[next], 1], [neck[k], 1], [at + up * tall, 2], [neck[next], 1]]:
				tool.set_color([Color("7fb4d2"), Color("c3e4f3"), Color("ffffff")][corner[1]])
				tool.add_vertex(corner[0])
	tool.generate_normals()
	return tool.commit()

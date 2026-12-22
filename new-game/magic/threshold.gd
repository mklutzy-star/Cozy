class_name Threshold
extends Ward
## A wall of light across a gap. People, things, water and wind all stop at it,
## and whatever is thrown at it flies back.

## Half the width of a line and the light round it, in metres.
const LINE := 0.055

var wide := 2.0
var tall := 2.0
## How many times as fast as it came something flies back. Below 1.1 it only stops.
var throws_back := 1.0

var _lines := ShaderMaterial.new()
var _veil := ShaderMaterial.new()
var _shape := CollisionShape3D.new()
var _shiver := 0.0
var _life: Tween
## How fast each thing near it was coming, to see when one has hit it.
var _coming: Dictionary[Thing, float] = {}


func _init(across := 2.0, up := 2.0) -> void:
	super()
	wide = across
	tall = up


func _ready() -> void:
	collision_layer = Matter.BARRIER
	var words: Dictionary = SpellBook.SPELLS.barrier
	var box := BoxShape3D.new()
	box.size = Vector3(wide, tall + 0.6, 0.08)
	_shape.shape = box
	_shape.position.y = tall / 2.0 - 0.2
	add_child(_shape)
	_lines.shader = load("res://magic/ward_lines.gdshader")
	_veil.shader = load("res://magic/ward_veil.gdshader")
	_veil.set_shader_parameter("size", Vector2(wide, tall))
	for skin in [_lines, _veil]:
		skin.set_shader_parameter("color", words.color)
		skin.set_shader_parameter("pale", words.pale)
		skins.append(skin)
	_show(_star(), _lines)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(wide, tall)
	sheet.center_offset = Vector3(0, tall / 2.0, 0)
	_show(sheet, _veil)
	_life = create_tween().set_parallel()
	_life.tween_method(func(t: float) -> void: _lines.set_shader_parameter("head", t), 0.0, 1.05, 1.1)
	_life.tween_method(func(t: float) -> void: _veil.set_shader_parameter("grown", t), 0.0, 1.0, 0.8).set_delay(0.5)
	Matter.current.blown.connect(_on_blown)
	Matter.current.water.recheck.call_deferred()


## The lines undo themselves, and the light falls out of it as dust.
func come_down() -> void:
	_life.kill()
	_shape.disabled = true
	var dust := Shapes.sparks(Vector3(0, tall / 2.0, 0), SpellBook.SPELLS.barrier.pale, 46, 0.5, 1.3, 0.036, 1.6)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(wide / 2.0, tall / 2.0, 0.02)
	dust.explosiveness = 0.55
	add_child(dust)
	var fade := create_tween().set_parallel()
	fade.tween_method(func(t: float) -> void: _lines.set_shader_parameter("tail", t), 0.0, 1.05, 0.9)
	fade.tween_method(func(t: float) -> void: _veil.set_shader_parameter("grown", t), 1.0, 0.0, 0.45)
	fade.chain().tween_interval(0.8)
	fade.chain().tween_callback(queue_free)
	await get_tree().physics_frame
	Matter.current.water.recheck()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_shiver = move_toward(_shiver, 0.0, delta * 1.6)
	_veil.set_shader_parameter("shiver", _shiver)
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.sleeping or thing.freeze:
			continue
		var at := global_transform.affine_inverse() * thing.middle()
		if absf(at.z) > 0.2 + thing.half_size() or absf(at.x) > wide / 2.0 or at.y < 0.0 or at.y > tall:
			_coming.erase(thing)
			continue
		var speed := absf(thing.linear_velocity.dot(global_basis.z))
		if _coming.get(thing, 0.0) - speed > 0.5:
			touched(global_transform * Vector3(at.x, at.y, 0.0), clampf(_coming[thing] * 0.25, 0.25, 1.0))
			if throws_back > 1.1:
				thing.linear_velocity = global_basis.z * signf(at.z) * _coming[thing] * throws_back + Vector3.UP * 1.2
		_coming[thing] = speed


func _on_blown(centre: Vector3, reach: float, _wind: Vector3) -> void:
	if centre.distance_to(global_position + Vector3.UP * tall / 2.0) < reach + wide / 2.0:
		_shiver = 1.0


## Lines from corner to corner and from middle to middle.
func _star() -> ArrayMesh:
	var half := wide / 2.0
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
		var side := (to - from).orthogonal().normalized() * LINE
		var start := 0.6 * n / lines.size()
		for corner: Array in [[from, -1.0], [from, 1.0], [to, 1.0], [from, -1.0], [to, 1.0], [to, -1.0]]:
			var spot: Vector2 = corner[0] + side * corner[1]
			tool.set_uv(Vector2(start if corner[0] == from else start + 0.4, corner[1]))
			tool.add_vertex(Vector3(spot.x, spot.y, 0))
	return tool.commit()


func _show(mesh: Mesh, skin: ShaderMaterial) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)

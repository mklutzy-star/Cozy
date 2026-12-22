class_name Whirl
extends Node3D
## How spinning air looks: two torn skins of dust, one in the other, and bits
## that ride round in them. The shaders do the moving.

## Pale, middle and dark for each thing it can be made of.
const TONES := {
	"air": [Color("f7f4e8"), Color("dcd9c6"), Color("b3b29c")],
	"stone": [Color("fbf0d3"), Color("d9c598"), Color("a08c66")],
	"soil": [Color("f4f2cd"), Color("c4c08a"), Color("7f8557")],
	"fire": [Color("fff3b0"), Color("ff9f33"), Color("c23a1a")],
	"water": [Color("f4fcff"), Color("a6daf0"), Color("5b9cc3")],
	"ice": [Color("ffffff"), Color("d8ecfb"), Color("9dbfe0")],
}

var tall := 2.5
var wide := 0.95
var flecks := 46
## Higher is thinner air.
var torn := 0.6
var tones: Array[Color] = []

var _skins: Array[ShaderMaterial] = []


func _init(made_of := "stone") -> void:
	tones.assign(TONES.get(made_of, TONES.stone))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_skin(1.0, 1.3, torn)
	_add_skin(0.6, 2.1, torn - 0.12)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = QuadMesh.new()
	many.instance_count = flecks
	for n in flecks:
		many.set_instance_transform(n, Transform3D.IDENTITY)
	var bits := MultiMeshInstance3D.new()
	bits.multimesh = many
	_show(bits, _new_skin("flecks", 1.0, 1.1))
	paint()


## Slides its colours towards something else, a little at a time.
func turn_into(made_of: String, share: float) -> void:
	var to: Array = TONES.get(made_of, TONES.stone)
	for n in 3:
		tones[n] = tones[n].lerp(to[n], share)
	paint()


func paint() -> void:
	for skin in _skins:
		skin.set_shader_parameter("pale", tones[0])
		skin.set_shader_parameter("tone", tones[1])
		skin.set_shader_parameter("dark", tones[2])


## Bends its top back from the way it is going.
func bend(speed: Vector3) -> void:
	for skin in _skins:
		skin.set_shader_parameter("lean", Vector2(speed.x, speed.z) * 0.09)


## From nothing (0) to its full size (1).
func grow(share: float) -> void:
	var grown := smoothstep(0.0, 1.0, share)
	visible = share > 0.0
	scale = Vector3(lerpf(0.25, 1.0, grown), maxf(grown, 0.05), lerpf(0.25, 1.0, grown))


## Rises, stays a moment and sinks again, then frees itself.
func pass_by(seconds: float) -> void:
	grow(0.0)
	var life := create_tween()
	life.tween_method(grow, 0.0, 1.0, 0.3)
	life.tween_interval(seconds)
	life.tween_method(grow, 1.0, 0.0, 0.45)
	life.tween_callback(queue_free)


func _add_skin(share: float, spin: float, how_torn: float) -> void:
	var skin := _new_skin("whirl", share, spin)
	skin.set_shader_parameter("seed", share * 3.0)
	skin.set_shader_parameter("torn", how_torn)
	var part := MeshInstance3D.new()
	part.mesh = _tube()
	_show(part, skin)


func _new_skin(shader: String, share: float, spin: float) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/%s.gdshader" % shader)
	skin.set_shader_parameter("tall", tall)
	skin.set_shader_parameter("wide", share * wide)
	skin.set_shader_parameter("spin", spin)
	# A big one has more pixels, not bigger ones.
	skin.set_shader_parameter("cells", Vector2(maxf(52.0, roundf(TAU * wide * share / 0.09)), maxf(34.0, roundf(tall / 0.075))))
	_skins.append(skin)
	return skin


func _show(part: GeometryInstance3D, skin: ShaderMaterial) -> void:
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, tall + 1.0, 4))
	add_child(part)


## A tube whose UV says where each point is. The shader shapes it.
static func _tube() -> ArrayMesh:
	const ROUND := 18
	const UP := 12
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in UP + 1:
		for n in ROUND + 1:
			tool.set_uv(Vector2(n / float(ROUND), row / float(UP)))
			tool.add_vertex(Vector3(0, row / float(UP), 0))
	for row in UP:
		for n in ROUND:
			var k := row * (ROUND + 1) + n
			for corner: int in [k, k + 1, k + ROUND + 1, k + 1, k + ROUND + 2, k + ROUND + 1]:
				tool.add_index(corner)
	return tool.commit()

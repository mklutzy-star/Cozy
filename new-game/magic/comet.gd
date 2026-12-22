class_name Comet
extends Node3D
## A spell on its way through the air: a small bright body of its element, with a
## tail of four colours behind it.

const TONES := {
	"fire": [Color("fff0b8"), Color("ffb03a"), Color("ee5a1c"), Color("8a2414")],
	"water": [Color("f0fbff"), Color("b6e6f7"), Color("6cbfe4"), Color("3f7fc0")],
	"earth": [Color("ffe9b8"), Color("e0b06c"), Color("a87347"), Color("5f4030")],
	"wind": [Color("ffffff"), Color("f3efdc"), Color("d6d2ba"), Color("a9ab92")],
	"spirit": [Color("ffffff"), Color("d5e4ff"), Color("a9c6f5"), Color("7fa3e0")],
	"barrier": [Color("ffffff"), Color("e2ecff"), Color("b4c9fb"), Color("7690cf")],
	"nature": [Color("f7ffd9"), Color("cdee8e"), Color("8fc957"), Color("4d8436")],
}

## How far from its middle to its rim, in metres.
var wide := 0.1

var _spell := ""
var _body := MeshInstance3D.new()
var _spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))


func _init(spell: String, its_wide := 0.1) -> void:
	_spell = spell
	wide = its_wide


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = wide
	ball.height = wide * 2.0
	ball.radial_segments = 10
	ball.rings = 6
	_body.mesh = ball
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	var tail := 2.6
	match _spell:
		"fire":
			_body.material_override = Shapes.flat(TONES.fire[0])
			_body.scale = Vector3.ONE * 0.6
			var flame := Flame.new()
			flame.tall = wide * 3.3
			flame.warms = false
			flame.position.y = -wide * 1.3
			add_child(flame)
			tail = 3.2
		"water":
			var skin := ShaderMaterial.new()
			skin.shader = load("res://matter/blob.gdshader")
			skin.set_shader_parameter("wobble", 0.2)
			_body.material_override = skin
			tail = 2.2
		"earth":
			_body.mesh = Shapes.stone()
			_body.scale = Vector3.ONE * wide * 4.0
			_body.material_override = ItemModels.material()
		"barrier":
			# Eight sides, like a cut stone.
			ball.radial_segments = 4
			ball.rings = 1
			_body.material_override = Shapes.flat(TONES.barrier[1])
		"wind", "nature":
			# Three leaves that whirl round each other.
			_body.mesh = null
			for n in 3:
				var leaf := MeshInstance3D.new()
				leaf.mesh = Shapes.leaf()
				leaf.material_override = Shapes.flat(TONES[_spell][mini(n, 2)])
				leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf.transform = Transform3D(Basis.from_euler(Vector3(0.5, TAU * n / 3.0, 0.6)).scaled(Vector3.ONE * wide * 2.4), Vector3.ZERO)
				_body.add_child(leaf)
		_:
			_body.material_override = Shapes.flat(TONES[_spell][0])
	var tones: Array[Color] = []
	tones.assign(TONES[_spell])
	add_child(Shapes.trail(tones, wide * tail, 0.24))
	reset_physics_interpolation()


func _process(delta: float) -> void:
	if _spell in ["earth", "wind", "barrier", "nature"]:
		_body.rotation += _spin * delta


## A few bits of it come off on the way.
func shed() -> void:
	get_parent().get_parent().add_child(Shapes.sparks(global_position, TONES[_spell][1], 3, 0.9, 0.5, 0.03, -0.5 if _spell in ["fire", "spirit"] else 3.0))

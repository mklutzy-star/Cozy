class_name SpellLook
extends Node3D
## What one ball of a spell looks like. For now it is a plain ball in the colours of what
## is in it.

static var _round: SphereMesh
static var _skins: Dictionary[String, ShaderMaterial] = {}

var ball: Ball: set = _set_ball
var radius: float: set = _set_radius
## Its speed, in metres a second, for whatever trails behind it.
var going := Vector3.ZERO
## It flies like an arrow.
var arrow := false
## How much light it gives. The game lights the few nearest ones.
var glow := 0.0

var _part := MeshInstance3D.new()


func _init(of: Ball, wide: float) -> void:
	if _round == null:
		_round = SphereMesh.new()
		_round.radius = 1.0
		_round.height = 2.0
		_round.radial_segments = 14
		_round.rings = 8
	_part.mesh = _round
	add_child(_part)
	ball = of
	radius = wide


## Goes out, and frees itself.
func leave(seconds: float) -> void:
	var go := create_tween()
	go.tween_property(_part, "scale", Vector3.ONE * 0.01, maxf(seconds, 0.02)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	go.tween_callback(queue_free)


## Where a ball breaks on something. It frees itself.
static func burst(of: Ball, wide: float, at: Vector3, normal: Vector3) -> Node3D:
	var all := Node3D.new()
	all.position = at
	for element in of.parts:
		var bits := Shapes.sparks(normal * 0.05, PageMarks.color(element), 10 + 6 * of.parts[element], 2.4 + 2.0 * wide, 0.6, 0.05 + 0.05 * wide, 7.0)
		bits.direction = normal
		bits.spread = 75.0
		all.add_child(bits)
	all.ready.connect(func() -> void: all.get_tree().create_timer(2.0).timeout.connect(all.queue_free))
	return all


func _set_ball(value: Ball) -> void:
	ball = value
	glow = float(ball.much("fire") + ball.much("light")) / ball.count()
	_part.material_override = _skin_of(ball)


func _set_radius(value: float) -> void:
	radius = value
	_part.scale = Vector3.ONE * radius


static func _skin_of(of: Ball) -> ShaderMaterial:
	var shares := PackedFloat32Array()
	var inks := PackedColorArray()
	var pale := PackedColorArray()
	for element in Ball.ELEMENTS:
		shares.append(float(of.much(element)) / of.count())
		inks.append(PageMarks.color(element, "wash"))
		pale.append(PageMarks.color(element))
	var key := str(shares)
	if not _skins.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = load("res://magic/spell_look.gdshader")
		skin.set_shader_parameter("shares", shares)
		skin.set_shader_parameter("inks", inks)
		skin.set_shader_parameter("pale", pale)
		skin.set_shader_parameter("shines", 0.06 + 0.8 * float(of.much("fire") + of.much("light") + of.much("space") * 0.5) / of.count())
		_skins[key] = skin
	return _skins[key]

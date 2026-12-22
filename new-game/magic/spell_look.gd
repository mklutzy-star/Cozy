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


## A long line of it. `thick` is for what is solid, and makes it a flat bar to walk on
## with its top at the origin.
static func beam(of: Ball, wide: float, thick := 0.0) -> Beam:
	return Beam.new(of, wide, thick)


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


class Beam:
	extends Node3D
	## How far it runs from its origin along -z.
	var length := 0.0: set = _set_length

	var _part := MeshInstance3D.new()
	var _wide := 0.0
	var _thick := 0.0

	func _init(of: Ball, wide: float, thick: float) -> void:
		_wide = wide
		_thick = thick
		if thick > 0.0:
			_part.mesh = BoxMesh.new()
		else:
			var rod := CylinderMesh.new()
			rod.top_radius = 0.5
			rod.bottom_radius = 0.5
			rod.height = 1.0
			rod.radial_segments = 8
			rod.rings = 1
			_part.mesh = rod
			_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_part.material_override = SpellLook._skin_of(of)
		add_child(_part)
		length = 0.01

	## Goes out, and frees itself.
	func leave(seconds: float) -> void:
		var go := create_tween()
		go.tween_method(func(left: float) -> void: _part.scale = Vector3(_wide * left, _part.scale.y, _wide * left) if _thick <= 0.0 else Vector3(_wide * left, _thick, length), 1.0, 0.02, maxf(seconds, 0.02))
		go.tween_callback(queue_free)

	func _set_length(value: float) -> void:
		length = maxf(value, 0.01)
		if _thick > 0.0:
			_part.scale = Vector3(_wide, _thick, length)
			_part.position = Vector3(0, -_thick / 2.0, -length / 2.0)
		else:
			_part.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(_wide, length, _wide))
			_part.position = Vector3(0, 0, -length / 2.0)

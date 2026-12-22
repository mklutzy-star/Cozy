class_name Anchor
extends Node3D
## An anchor of ink on a thread. It hangs from a paper that Keep has pinned, and
## swings a little. When the paper goes, it drops and runs like wet ink.

const THREAD := 0.1
const SIZE := 0.085
const INK := Color("1b2236")

var _sheet: Thing
var _swing := 0.9
var _time := 0.0
var _rim: MeshInstance3D


func _init(sheet: Thing, color: Color) -> void:
	_sheet = sheet
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var lines: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, -0.95 - THREAD / SIZE), Vector2(0, -0.95)])]
	lines.append_array(Symbols.strokes("keep", false))
	# A pale rim keeps it clear of whatever is dark behind it.
	_rim = _glyph(lines, 0.021, color.lightened(0.25), -0.001)
	_glyph(lines, 0.0095, INK, 0.0)


func _glyph(lines: Array[PackedVector2Array], wide: float, color: Color, back: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = Shapes.glyph(lines, SIZE, wide)
	part.material_override = Shapes.flat(color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = Vector3(0, -THREAD - SIZE * 0.95, back)
	add_child(part)
	return part


func _process(delta: float) -> void:
	_time += delta
	_swing = move_toward(_swing, 0.16, delta * 0.35)
	if not is_instance_valid(_sheet):
		return
	# It hangs straight down, however the paper lies.
	var paper := _sheet.look.global_transform
	var face := paper.basis.z.normalized()
	if absf(face.y) > 0.8:
		face = paper.basis.y.normalized()
	face = (face * Vector3(1, 0, 1)).normalized()
	var foot := paper * Vector3(0, -0.122, 0)
	global_transform = Transform3D(Basis.looking_at(-face) * Basis(Vector3.BACK, _swing * sin(_time * 2.3)), foot)
	if not _sheet.spell_on:
		_drop()


func _drop() -> void:
	set_process(false)
	var tones := (_rim.material_override as StandardMaterial3D).albedo_color
	var fall := create_tween().set_parallel()
	fall.tween_property(self, "global_position:y", global_position.y - 0.5, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(self, "scale", Vector3(0.7, 1.7, 1.0), 0.4)
	fall.chain().tween_callback(func() -> void:
		get_parent().add_child(Shapes.sparks(global_position + Vector3.DOWN * 0.2, tones, 9, 1.2, 0.5, 0.024, 6.0))
		queue_free())

class_name Seal
extends MeshInstance3D
## The player's own drawing as lines of light. It lifts off the paper, hangs in
## the air for a moment, and goes to where the spell lands.

## Across, in metres, while it hangs before the detective.
const HANGS := 1.25

## How far out the ring lies, as a share of the sheet's width.
const RING := 0.5 / SpellPaper.EDGE

## Set on the ink of a drawing that has symbols in the corners of its sheet.
const CORNERS := "corners"

var paint := ShaderMaterial.new()

var _turn := 0.0
## How it lies, and how wide its sheet is, once it has come down.
var _lie := Basis.IDENTITY
var _wide := 1.0
## The end that burns, while its ring is a fuse.
var _end: Flame


func _init(ink: Texture2D, words: Dictionary) -> void:
	mesh = QuadMesh.new()
	paint.shader = load("res://magic/seal.gdshader")
	paint.set_shader_parameter("ink", ink)
	paint.set_shader_parameter("color", words.color)
	paint.set_shader_parameter("pale", words.color.lerp(words.pale, 0.5))
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Gives each part of the drawing a colour of its own, from PageInk.for_colors.
func tint(colors: Texture2D) -> void:
	paint.set_shader_parameter("tints", colors)
	paint.set_shader_parameter("tinted", true)


## The lines light up one after another, as they were drawn.
func wake(seconds: float) -> void:
	_show("drawn", 0.0, 1.0, seconds)


## Moves, turns and grows to a new place. `spin` is extra turns on the way.
func go(to: Transform3D, seconds: float, ease_type := Tween.EASE_OUT, trans := Tween.TRANS_BACK, spin := 0.0) -> Tween:
	var from := global_transform
	var fly := create_tween().set_trans(trans).set_ease(ease_type)
	fly.tween_method(func(t: float) -> void:
		var size := lerpf(from.basis.get_scale().x, to.basis.get_scale().x, t)
		var turn := from.basis.orthonormalized().slerp(to.basis.orthonormalized(), clampf(t, 0.0, 1.0)) * Basis(Vector3.BACK, spin * TAU * t)
		global_transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size, 0.01)), from.origin.lerp(to.origin, t)), 0.0, 1.0, seconds)
	return fly


## Lies down over whatever is there, `reach` metres from the middle to the ring.
## The top of the drawing points along `top`. On water it floats. It lies under
## the bodies in `past`, not over them.
func lie_down(at: Vector3, normal: Vector3, reach: float, top: Vector3, floats := false, past: Array[RID] = []) -> void:
	var room := sqrt(2.0) if paint.get_shader_parameter("ink").has_meta(CORNERS) else 1.0
	paint.set_shader_parameter("room", room)
	if floats:
		mesh = PlaneMesh.new()
		(mesh as PlaneMesh).size = Vector2.ONE * reach * 2.0 * SpellPaper.EDGE * room
		at += Vector3.UP * 0.09
	else:
		mesh = Shapes.drape(at, normal, reach * SpellPaper.EDGE * room, clampi(int(reach * 7.0 * room), 4, 14), past)
	global_transform = Transform3D(Basis.IDENTITY, at)
	var along := Shapes.upright_on(normal).inverse() * top
	_turn = atan2(-along.x, -along.z)
	_lie = Shapes.upright_on(normal)
	_wide = reach * 2.0 * SpellPaper.EDGE
	paint.set_shader_parameter("turn", _turn)


## Its ring burns down as a fuse does. `left` is the share that is still to go.
func burn_down(left: float) -> void:
	paint.set_shader_parameter("fuse", left)
	paint.set_shader_parameter("shade", 0.12)
	if _end == null:
		_end = Flame.new()
		_end.tall = 0.17
		_end.shines = false
		_end.warms = false
		add_child(_end)
		var sparks := Shapes.sparks(Vector3.UP * 0.05, Color("ffe08a"), 12, 1.3, 0.5, 0.03, 4.0)
		sparks.one_shot = false
		sparks.explosiveness = 0.0
		sparks.emission_sphere_radius = 0.01
		_end.add_child(sparks)
	# Where on the sheet the flame has got to. The sheet's y goes down.
	var end := Vector2.from_angle(TAU * (1.0 - left) - PI / 2.0).rotated(-_turn) * RING
	if mesh is QuadMesh:
		_end.position = Vector3(end.x, -end.y, 0.02)
		_end.scale = Vector3.ONE / maxf(global_basis.get_scale().x, 0.01)
	else:
		_end.position = _lie * Vector3(end.x, 0.02, end.y) * _wide


func leave(seconds: float, after := 0.0) -> void:
	if _end:
		_end.die_down()
		_end = null
	var fade := create_tween()
	fade.tween_interval(maxf(after, 0.01))
	fade.tween_method(func(value: float) -> void: paint.set_shader_parameter("fade", value), 1.0, 0.0, seconds)
	fade.tween_callback(queue_free)


func _show(what: String, from: float, to: float, seconds: float) -> void:
	create_tween().tween_method(func(value: float) -> void: paint.set_shader_parameter(what, value), from, to, seconds)

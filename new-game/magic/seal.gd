class_name Seal
extends MeshInstance3D
## What is on a page, as lines of light. It lifts off the book, hangs in the air for a
## moment, and goes to where the spell begins.

## Across, in metres, while it hangs before the detective.
const HANGS := 1.25
## How much larger than the page the mesh on the ground is, so that symbols in the corners
## still fit on it when the drawing is turned.
const ROOM := sqrt(2.0)

var paint := ShaderMaterial.new()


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
## The top of the drawing points along `top`.
func lie_down(at: Vector3, normal: Vector3, reach: float, top: Vector3) -> void:
	paint.set_shader_parameter("room", ROOM)
	mesh = Shapes.drape(at, normal, reach * PagePlan.EDGE * ROOM, clampi(int(reach * 7.0 * ROOM), 4, 14))
	global_transform = Transform3D(Basis.IDENTITY, at)
	var along := Shapes.upright_on(normal).inverse() * top
	paint.set_shader_parameter("turn", atan2(-along.x, -along.z))


func leave(seconds: float, after := 0.0) -> void:
	var fade := create_tween()
	fade.tween_interval(maxf(after, 0.01))
	fade.tween_method(func(value: float) -> void: paint.set_shader_parameter("fade", value), 1.0, 0.0, seconds)
	fade.tween_callback(queue_free)


func _show(what: String, from: float, to: float, seconds: float) -> void:
	create_tween().tween_method(func(value: float) -> void: paint.set_shader_parameter(what, value), from, to, seconds)

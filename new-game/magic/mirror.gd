class_name Mirror
extends Node3D
## A flat piece that shows what is in front of it, as a mirror does. It looks through its own
## frame from where the eye would be behind it, so that what is behind the glass is never in
## the way. The picture is small and is made anew only so many times a second, and only by the
## one that is nearest to the camera, while somebody is near enough to look into it.

## Squares of the picture for each metre, and pictures a second.
const SHARP := 88.0
const PICTURES := 14.0
## Nobody sees anything in it from further off than this, and it shows nothing further than
## that from it, in metres.
const SEEN_FROM := 11.0
const SHOWS := 45.0
## Nearer than this to its plane the eye sees nothing in it.
const FLAT := 0.08

static var all: Array[Mirror] = []

## How wide and tall it is, in metres. Its middle is here, and it faces +Z.
var size := Vector2(1.0, 1.5)
## How well somebody sees in it now, from 0 to 1.
var clear := 0.0

var _view := SubViewport.new()
var _eye := Camera3D.new()
var _since := 1.0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	_view.size = Vector2i((size * SHARP).round())
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_view.positional_shadow_atlas_size = 0
	_view.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_view)
	_view.add_child(_eye)
	_eye.current = true


func picture() -> ViewportTexture:
	return _view.get_texture()


func _process(delta: float) -> void:
	_since += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := global_transform.affine_inverse() * camera.global_position
	var away := eye.length()
	clear = clampf((SEEN_FROM - away) / 2.0, 0.0, 1.0) if eye.z > FLAT else 0.0
	if clear <= 0.0 or _since < 1.0 / PICTURES or not _is_nearest(camera.global_position) or not _is_in_sight(camera):
		return
	_since = 0.0
	_look_from(eye)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## The eye behind the glass, as far behind it as the camera is in front, looks out through the
## frame. The frame is where its picture begins, so nothing behind the glass is in it.
func _look_from(eye: Vector3) -> void:
	var lies := global_transform.orthonormalized()
	_eye.global_transform = Transform3D(Basis(-lies.basis.x, lies.basis.y, -lies.basis.z), lies * Vector3(eye.x, eye.y, -eye.z))
	_eye.set_frustum(size.y, Vector2(eye.x, -eye.y), eye.z, eye.z + SHOWS)


func _is_nearest(to: Vector3) -> bool:
	return all.all(func(other: Mirror) -> bool: return other == self or other.clear <= 0.0 or other.global_position.distance_squared_to(to) >= global_position.distance_squared_to(to))


func _is_in_sight(camera: Camera3D) -> bool:
	for corner: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		if camera.is_position_in_frustum(to_global(Vector3(corner.x * size.x, corner.y * size.y, 0.0))):
			return true
	return false

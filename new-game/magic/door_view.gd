class_name DoorView
extends SubViewport
## What there is to see at the other end of a door with light in it. It is a small picture
## that is taken again a few times a second, and only for the nearest doors on the screen.

const PIXELS := 176
## Seconds between two pictures, for all doors together.
const EVERY := 1.0 / 14.0
## No further than this can be seen through one, and from no further off.
const FAR := 45.0
const SEEN_FROM := 20.0
## It looks as if from this close to the hole, as a part of its radius, so that there is
## plenty to see from further off as well.
const CLOSE := 1.25
const MOST := 2
## The layer that doors are drawn in.
const UNSEEN := 1 << 11

static var all: Array[DoorView] = []
static var _since := 0.0
static var _frame := -1

var door: SpellDoor

var _camera := Camera3D.new()
var _age := 0.0


func _init(of: SpellDoor = null) -> void:
	door = of
	size = Vector2i.ONE * PIXELS
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	gui_disable_input = true
	mesh_lod_threshold = 3.0
	_camera.far = FAR
	_camera.cull_mask = ~UNSEEN & 0xFFFFF
	add_child(_camera)


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _process(delta: float) -> void:
	_age += delta
	if _frame != Engine.get_process_frames():
		_frame = Engine.get_process_frames()
		_since += delta
		if _since > EVERY:
			_since = 0.0
			_take_turns(get_tree().root.get_camera_3d())


## The one of the nearest that has waited longest gets a new picture.
static func _take_turns(eye: Camera3D) -> void:
	var seen := all.filter(func(view: DoorView) -> bool: return view._is_seen_from(eye))
	seen.sort_custom(func(a: DoorView, b: DoorView) -> bool: return a._far_from(eye) < b._far_from(eye))
	var next: DoorView = null
	for view: DoorView in seen.slice(0, MOST):
		if next == null or view._age > next._age:
			next = view
	if next:
		next._look_through(eye)


func _far_from(eye: Camera3D) -> float:
	return eye.global_position.distance_to(door.global_position)


func _is_seen_from(eye: Camera3D) -> bool:
	if door.to == null or _far_from(eye) > SEEN_FROM:
		return false
	var size_of := maxf(door.half.x, door.half.y)
	var spots: Array[Vector3] = [Vector3.ZERO, eye.global_basis.x * size_of, -eye.global_basis.x * size_of, eye.global_basis.y * size_of, -eye.global_basis.y * size_of]
	return spots.any(func(off: Vector3) -> bool: return eye.is_position_in_frustum(door.global_position + off))


## The hole is the same place at both ends, so it looks on the other side the way that
## somebody looks into it on this one.
func _look_through(eye: Camera3D) -> void:
	if _camera.environment == null:
		# The screen does this for the whole picture later on.
		var air := door.get_world_3d().environment.duplicate() as Environment
		air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_camera.environment = air
	_age = 0.0
	var big := maxf(door.half.x, door.half.y)
	var way := door.global_position - eye.global_position
	var back := clampf(way.length(), 0.06, big * CLOSE)
	var out := door.turned(way.normalized())
	var there := door.to.global_position
	_camera.fov = clampf(rad_to_deg(2.0 * atan(big / back)), 20.0, 150.0)
	_camera.near = maxf(back, 0.05)
	_camera.look_at_from_position(there - out * back, there, Vector3.UP if absf(out.y) < 0.98 else Vector3.RIGHT)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	door.skin.paint.set_shader_parameter("wide", deg_to_rad(_camera.fov) / 2.0)
	door.skin.paint.set_shader_parameter("view", get_texture())
	door.skin.paint.set_shader_parameter("sees", 1.0)

class_name Player
extends CharacterBody3D
## The detective: left thumb walks (push further to run), right thumb looks
## around, and pinching moves the camera closer or further away.

const WALK_SPEED := 2.4
const RUN_SPEED := 6.5
const ACCELERATION := 14.0
const TURN_SPEED := 10.0
const GRAVITY := 20.0
## Deepest water the detective will wade into.
const WADING_DEPTH := 0.9
const LOOK_SPEED := 0.0045
const MIN_ZOOM := 1.8
const MAX_ZOOM := 7.0

var _look_touches: Dictionary[int, Vector2] = {}
var _zoom := 3.6
var _last_dry_spot := Vector3.ZERO

@onready var _model: DetectiveModel = $Detective
@onready var _yaw: Node3D = $CameraYaw
@onready var _arm: SpringArm3D = $CameraYaw/Arm


func _ready() -> void:
	_arm.add_excluded_object(get_rid())
	_last_dry_spot = global_position


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var push := stick.length()
	var speed := RUN_SPEED if push > 0.85 else WALK_SPEED * clampf(push / 0.6, 0.0, 1.0)
	if Input.is_action_pressed("walk_slowly"):
		speed = minf(speed, WALK_SPEED)
	var direction := (_yaw.global_basis * Vector3(stick.x, 0, stick.y)).normalized()

	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, ACCELERATION * delta)
	flat = _keep_out_of_the_sea(flat)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	_climb_out_of_deep_water()

	var travelled := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if flat.length() > 0.2:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-flat.x, -flat.z), minf(TURN_SPEED * delta, 1.0))
	_model.animate(travelled, delta)


func _process(delta: float) -> void:
	_arm.spring_length = lerpf(_arm.spring_length, _zoom, minf(delta * 8.0, 1.0))


## Puts the detective back on their last footing if they tumble off a cliff into the sea.
func _climb_out_of_deep_water() -> void:
	if is_on_floor() and global_position.y > -WADING_DEPTH:
		_last_dry_spot = global_position
	elif global_position.y < -WADING_DEPTH - 0.4:
		global_position = _last_dry_spot
		velocity = Vector3.ZERO
		reset_physics_interpolation()


## Stops at the edge of deep water, or turns to follow it. Anything solid to
## stand on counts as safe, so jetties and quays work too.
func _keep_out_of_the_sea(move: Vector3) -> Vector3:
	if move.length() < 0.01:
		return move
	for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.4, -1.4]:
		var turned := move.rotated(Vector3.UP, angle)
		if _has_footing(global_position + turned.normalized() * 0.6):
			return turned * cos(angle)
	return Vector3.ZERO


func _has_footing(spot: Vector3) -> bool:
	var from := spot + Vector3.UP * 1.2
	var to := Vector3(spot.x, -WADING_DEPTH, spot.z)
	if global_position.y < -WADING_DEPTH + 0.1:
		to.y = global_position.y # already deep: only shallower steps are safe
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_look_touches[event.index] = event.position
		else:
			_look_touches.erase(event.index)
	elif event is InputEventScreenDrag and _look_touches.has(event.index):
		if _look_touches.size() == 1:
			_look(event.relative)
		else:
			_pinch(event)
		_look_touches[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom - 0.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom + 0.4)


func _look(drag: Vector2) -> void:
	_yaw.rotation.y -= drag.x * LOOK_SPEED
	_arm.rotation.x = clampf(_arm.rotation.x - drag.y * LOOK_SPEED, -1.2, 0.5)


func _pinch(drag: InputEventScreenDrag) -> void:
	for index: int in _look_touches:
		if index != drag.index:
			var other := _look_touches[index]
			var before := other.distance_to(_look_touches[drag.index])
			_set_zoom(_zoom - (other.distance_to(drag.position) - before) * 0.01)
			return


func _set_zoom(value: float) -> void:
	_zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)

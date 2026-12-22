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
## The camera sits this far to the right, so the crosshair has a clear view.
const SHOULDER := 0.5
const AIM_ZOOM := 2.2

## True while drawing or casting: the detective stands still.
var busy := false
## True while aiming a spell: they face where the camera looks, and walk.
var aiming := false

var _look_touches: Dictionary[int, Vector2] = {}
var _zoom := 3.6
var _zoom_before := 3.6
var _yaw_before := 0.0
var _over_shoulder := false
var _shoulder := SHOULDER
var _last_dry_spot := Vector3.ZERO

@onready var model: DetectiveModel = $Detective
@onready var _yaw: Node3D = $CameraYaw
@onready var _arm: SpringArm3D = $CameraYaw/Arm
@onready var _camera: Camera3D = $CameraYaw/Arm/Camera


func _ready() -> void:
	_arm.add_excluded_object(get_rid())
	_last_dry_spot = global_position


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	if busy:
		stick = Vector2.ZERO
	var push := stick.length()
	var speed := RUN_SPEED if push > 0.85 else WALK_SPEED * clampf(push / 0.6, 0.0, 1.0)
	if aiming or Input.is_action_pressed("walk_slowly"):
		speed = minf(speed, WALK_SPEED)
	var direction := (_yaw.global_basis * Vector3(stick.x, 0, stick.y)).normalized()

	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, ACCELERATION * delta)
	flat = _keep_out_of_the_sea(flat)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	_push_things(flat)
	_climb_out_of_deep_water()

	var travelled := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, _yaw.rotation.y, minf(TURN_SPEED * delta, 1.0))
	elif flat.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), minf(TURN_SPEED * delta, 1.0))
	model.animate(travelled, delta)


## Rising air carries them up at this speed or faster.
func lift(speed: float) -> void:
	velocity.y = maxf(velocity.y, minf(velocity.y + 1.2, speed))


## Which way the detective faces, on the level.
func facing() -> Vector3:
	return -model.global_basis.z.normalized()


func camera() -> Camera3D:
	return _camera


## Swings the camera over the right shoulder for drawing, and back again.
func look_over_shoulder(on: bool) -> void:
	if on == _over_shoulder:
		return
	_over_shoulder = on
	var turn := create_tween().set_parallel().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	if on:
		_zoom_before = _zoom
		_yaw_before = _yaw.rotation.y
		var to := _yaw.rotation.y + angle_difference(_yaw.rotation.y, model.rotation.y - 0.5)
		turn.tween_property(_yaw, "rotation:y", to, 0.4)
		turn.tween_property(_arm, "rotation:x", -0.42, 0.4)
	else:
		turn.tween_property(_yaw, "rotation:y", _yaw_before, 0.4)
	turn.tween_property(self, "_shoulder", 0.75 if on else SHOULDER, 0.4)
	_zoom = 2.3 if on else _zoom_before


## Shoves chairs and pails. A heavy one takes more of a push to get going.
func _push_things(move: Vector3) -> void:
	for n in get_slide_collision_count():
		var bump := get_slide_collision(n)
		var thing := bump.get_collider() as RigidBody3D
		if thing == null or move.length() < 0.3:
			continue
		var away := -bump.get_normal()
		away.y = 0.0
		var short := move.dot(away) * 0.7 - thing.linear_velocity.dot(away)
		if short > 0.0:
			thing.apply_impulse(away * minf(short * thing.mass, 4.0), bump.get_position() - thing.global_position)


func _process(delta: float) -> void:
	var zoom := minf(_zoom, AIM_ZOOM) if aiming else _zoom
	_arm.spring_length = lerpf(_arm.spring_length, zoom, minf(delta * 8.0, 1.0))
	_camera.h_offset = minf(_camera.h_offset + delta * 2.0, _room_beside())
	# In tight rooms the camera ends up against their head, so look past them.
	model.visible = _arm.get_hit_length() > 0.6 or _arm.spring_length < 0.6


## How far right the camera can sit without going into a wall.
func _room_beside() -> float:
	var from := _camera.global_position
	var side := _camera.global_basis.x
	var ray := PhysicsRayQueryParameters3D.create(from, from + side * (_shoulder + 0.25), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return clampf(from.distance_to(hit.position) - 0.25, 0.0, _shoulder) if hit else _shoulder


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
	if busy:
		_look_touches.clear()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_look_touches[event.index] = event.position
		else:
			_look_touches.erase(event.index)
	elif event is InputEventScreenDrag and _look_touches.has(event.index):
		if _look_touches.size() == 1:
			look(event.relative)
		else:
			_pinch(event)
		_look_touches[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom - 0.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom + 0.4)


func look(drag: Vector2) -> void:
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

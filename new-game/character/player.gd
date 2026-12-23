class_name Player
extends CharacterBody3D
## The detective: left thumb walks (push further to run), right thumb looks
## around, and pinching moves the camera closer or further away.

## They are too deep in water. Whoever shows the screen answers with
## `climb_out`.
signal sank

const WALK_SPEED := 2.4
const RUN_SPEED := 6.5
const ACCELERATION := 14.0
const TURN_SPEED := 10.0
const GRAVITY := 20.0
## Deepest water the detective will wade into.
const WADING_DEPTH := 0.9
## Where they are put back after going too deep, it is no deeper than this.
const ANKLE_DEEP := 0.25
const LOOK_SPEED := 0.0045
## How much slower they are in mud.
const WADES := 0.5
const MIN_ZOOM := 1.8
const MAX_ZOOM := 7.0
const SHOULDER := 0.5
const AIM_ZOOM := 2.2
## Seconds in the air before they look as if they were.
const ALOFT := 0.12
## Metres from one footprint to the next when they hardly move, and so much more for each
## metre a second that they go. And from each to the line that they walk.
const STRIDE := 0.35
const STRIDES_ON := 0.22
const BESIDE := 0.1

## True while the book is open: the detective stands still.
var busy := false
## True while they take aim: they face where the camera looks, and walk.
var aiming := false
## How much of their usual speed they have: a blow or a drawn bow slows them.
var pace := 1.0
## True while a blow turns them, instead of the way that they walk.
var steered := false
## Where they sit, lie or kneel, from Furnishings.spot, or empty.
var seat := {}

var _look_touches: Dictionary[int, Vector2] = {}
var _zoom := 3.6
var _zoom_before := 3.6
var _yaw_before := 0.0
## Metres since a foot last came down, and which one that was: 1 is the left.
var _since_step := 0.0
var _foot := 0
var _over_shoulder := false
var _last_dry_spot := Vector3.ZERO
var _sinking := false
## Seconds since they last stood on something.
var _aloft := 0.0

@onready var model: DetectiveModel = $Detective
@onready var _yaw: Node3D = $CameraYaw
@onready var _arm: FollowCamera = $CameraYaw/Arm


func _ready() -> void:
	set_meta("tags", ["living"])
	_last_dry_spot = global_position
	camera().add_child(WarmUp.new())


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	if busy:
		stick = Vector2.ZERO
	if seat:
		if stick.length() > 0.4:
			get_up()
		else:
			model.settle_down(seat.pose, seat.high, delta)
			return
	var push := stick.length()
	var speed := RUN_SPEED if push > 0.85 else WALK_SPEED * clampf(push / 0.6, 0.0, 1.0)
	if aiming or Input.is_action_pressed("walk_slowly"):
		speed = minf(speed, WALK_SPEED)
	if is_on_floor() and Matter.current.water.is_mud(global_position):
		speed *= WADES
	speed *= pace
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(way_of(stick) * speed, ACCELERATION * delta)
	flat = _keep_out_of_the_sea(flat)
	velocity = Vector3(flat.x, maxf(velocity.y - GRAVITY * delta, -0.8 if _sinking else -INF), flat.z)
	move_and_slide()
	_push_things(flat)
	_mind_deep_water()

	# What carries them does the walking for them.
	var gone := get_real_velocity() - get_platform_velocity()
	var travelled := Vector2(gone.x, gone.z).length()
	if aiming and not steered:
		model.rotation.y = lerp_angle(model.rotation.y, looks_to(), minf(TURN_SPEED * delta, 1.0))
	elif flat.length() > 0.2 and not steered:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), minf(TURN_SPEED * delta, 1.0))
	_aloft = 0.0 if is_on_floor() else _aloft + delta
	model.flies = _aloft > ALOFT
	_tread(gone.length() * delta, travelled)
	model.animate(travelled, delta)


## A foot comes down each time they have gone far enough for one, first one and then the
## other. Mud keeps its print.
func _tread(gone: float, speed: float) -> void:
	if not is_on_floor():
		_since_step = 1.0
		return
	_since_step += gone
	if speed < 0.1 or _since_step < STRIDE + STRIDES_ON * speed:
		return
	_since_step = 0.0
	_foot = 1 - _foot
	var turned := Basis(Vector3.UP, model.global_rotation.y)
	var at := global_position - turned.x * BESIDE * (1.0 if _foot == 1 else -1.0)
	Matter.current.water.tread(at, turned, _foot)


## Sits, lies or kneels at a spot. `left` is called once they get up again.
func rest(place: Dictionary, left: Callable) -> void:
	if seat:
		get_up()
	seat = place.duplicate()
	seat.left = left
	seat.stood = global_position
	velocity = Vector3.ZERO
	global_position = place.at
	model.rotation = Vector3(0, place.facing, 0)
	if place.pose == "lie":
		# On their back, with their head on the pillow.
		model.rotation.x = PI / 2.0
		model.position = Vector3(-sin(place.facing), 0, -cos(place.facing)) * 0.8 + Vector3.UP * (place.high + 0.1)
	reset_physics_interpolation()


func get_up() -> void:
	seat.left.call()
	global_position = seat.stood
	seat = {}
	model.rotation.x = 0.0
	model.position = Vector3.ZERO
	reset_physics_interpolation()


## Which way over the ground the thumb asks to go.
func way_of(stick: Vector2) -> Vector3:
	return (_yaw.global_basis * Vector3(stick.x, 0, stick.y)).normalized()


## Which way the detective faces, on the level.
func facing() -> Vector3:
	return -model.global_basis.z.normalized()


## Which way the camera looks: how far round to the left, in radians.
func looks_to() -> float:
	return _yaw.rotation.y


func camera() -> Camera3D:
	return _arm.camera


func arm() -> FollowCamera:
	return _arm


## Swings the camera over the right shoulder to look into the book, and back again.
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
	turn.tween_property(_arm, "shoulder", 0.75 if on else SHOULDER, 0.4)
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
	_arm.zoom = lerpf(_arm.zoom, zoom, minf(delta * 8.0, 1.0))
	# With no room at all the camera ends up against their head, so look past them.
	model.visible = _arm.distance() > 0.45


## Remembers where they last stood safely, and notices when they are too deep.
func _mind_deep_water() -> void:
	if is_on_floor() and global_position.y > maxf(Matter.current.water_top(global_position), 0.0) - ANKLE_DEEP:
		if global_position.distance_to(_last_dry_spot) > 0.3:
			_last_dry_spot = global_position
	elif global_position.y < deepest(global_position) - 0.4 and not _sinking:
		_sinking = true
		busy = true
		sank.emit()


## Puts the detective back on their last footing.
func climb_out() -> void:
	global_position = _last_dry_spot
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_sinking = false
	busy = false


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


## The lowest they can stand at a spot, in the sea or in the tarn.
func deepest(spot: Vector3) -> float:
	return maxf(Matter.current.water_top(spot), 0.0) - WADING_DEPTH


func _has_footing(spot: Vector3) -> bool:
	var from := spot + Vector3.UP * 1.2
	var to := Vector3(spot.x, deepest(spot), spot.z)
	if global_position.y < to.y + 0.1:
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

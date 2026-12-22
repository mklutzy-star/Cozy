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
## How well shoes grip ice.
const GRIP_ON_ICE := 2.6
const TURN_SPEED := 10.0
const GRAVITY := 20.0
## Deepest water the detective will wade into.
const WADING_DEPTH := 0.9
## Where they are put back after going too deep, it is no deeper than this.
const ANKLE_DEEP := 0.25
const LOOK_SPEED := 0.0045
const CLIMB_SPEED := 1.9
## How fast water carries them up, and how much slower they are in it.
const SWIMS_UP := 1.3
const SWIMS := 0.6
## And this much of it in mud.
const WADES := 0.5
const MIN_ZOOM := 1.8
const MAX_ZOOM := 7.0
const SHOULDER := 0.5
const AIM_ZOOM := 2.2

## True while drawing or casting: the detective stands still.
var busy := false
## True while aiming a spell: they face where the camera looks, and walk.
var aiming := false
## True while a beam goes out from their hand: they face where the camera looks too.
var pointing := false
## True while casting, which keeps the camera close.
var casting := false
## The bubble of air round them, if there is one.
var bubble: Bubble
## Set at each moment by whatever is carrying them: its speed over the ground.
var carried := Vector3.INF
## True while they are on their way through a door in space.
var passing := false
## The beanstalk they are climbing, if they are.
var stalk: Beanstalk
## Where they sit, lie or kneel, from Furnishings.spot, or empty.
var seat := {}

var _look_touches: Dictionary[int, Vector2] = {}
var _zoom := 3.6
var _zoom_before := 3.6
var _yaw_before := 0.0
var _over_shoulder := false
var _last_dry_spot := Vector3.ZERO
var _sinking := false
## True while water holds them up, set at each moment by whatever has the water.
var _swims := false
## Which side of the beanstalk they hang on, and how high their feet are.
var _side := 0.0
var _high := 0.0
## From 0 to 1 while they climb onto the leaves at the top, or off them.
var _over := 0.0
var _over_to := 0.0
## Seconds before they take hold of one again.
var _hands_off := 0.0

## Where they have been in the last few minutes.
var past := PastSteps.new()

@onready var model: DetectiveModel = $Detective
@onready var _yaw: Node3D = $CameraYaw
@onready var _arm: FollowCamera = $CameraYaw/Arm


func _ready() -> void:
	_last_dry_spot = global_position
	past.player = self
	add_child(past)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	if busy:
		stick = Vector2.ZERO
	if stalk:
		_climb(stick, delta)
		return
	if seat:
		if stick.length() > 0.4:
			get_up()
		else:
			model.settle_down(seat.pose, seat.high, delta)
			return
	var push := stick.length()
	var speed := RUN_SPEED if push > 0.85 else WALK_SPEED * clampf(push / 0.6, 0.0, 1.0)
	if aiming or pointing or Input.is_action_pressed("walk_slowly"):
		speed = minf(speed, WALK_SPEED)
	if bubble:
		speed *= bubble.pace()
	if _swims:
		speed *= SWIMS
	elif is_on_floor() and Matter.current.water.is_mud(global_position):
		speed *= WADES
	var direction := way_of(stick)
	var riding := carried != Vector3.INF

	var sliding := is_on_floor() and (Ice.holds(global_position) or Frost.slippery(global_position))
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, (GRIP_ON_ICE if sliding else ACCELERATION) * delta)
	flat = carried if riding else _keep_out_of_the_sea(flat)
	carried = Vector3.INF
	velocity = Vector3(flat.x, maxf(velocity.y - GRAVITY * delta, -0.8 if _sinking else -INF), flat.z)
	if _swims:
		velocity.y = move_toward(velocity.y, SWIMS_UP, GRAVITY * 1.5 * delta)
		_swims = false
	move_and_slide()
	_push_things(flat)
	_mind_deep_water()
	_hands_off -= delta
	if push > 0.2 and _hands_off <= 0.0 and not aiming:
		var found := Beanstalk.in_reach(global_position, direction)
		if found:
			take_hold(found)

	# What carries them does the walking for them.
	var gone := get_real_velocity() - get_platform_velocity()
	var travelled := Vector2(gone.x, gone.z).length()
	if aiming or pointing:
		model.rotation.y = lerp_angle(model.rotation.y, _yaw.rotation.y, minf(TURN_SPEED * delta, 1.0))
	elif flat.length() > 0.2 and (not riding or push > 0.1):
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), minf(TURN_SPEED * delta, 1.0))
	# On ice the legs do what the thumb asks, not what the ground does.
	if riding:
		model.animate(0.0, delta, true)
	else:
		model.animate(minf(travelled, speed) if sliding else travelled, delta, sliding and travelled > speed + 0.8)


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


## Takes hold of a beanstalk where they are. From the top, they climb over the edge
## first.
func take_hold(found: Beanstalk, from_top := false) -> void:
	stalk = found
	velocity = Vector3.ZERO
	_high = global_position.y - stalk.global_position.y
	var out := global_position - stalk.global_position - stalk.middle(_high + Beanstalk.HIPS)
	if Vector2(out.x, out.z).length() < 0.15:
		out = -facing()
	_side = atan2(out.z, out.x)
	_over = 1.0 if from_top else 0.0
	_over_to = 0.0


## Lets go, and drops.
func let_go() -> void:
	if stalk == null:
		return
	velocity = Vector3(cos(_side), 0, sin(_side)) * 1.4
	stalk = null
	_hands_off = 0.8


## How high their feet are on the beanstalk.
func grip_height() -> float:
	return _high


## Up and down go with the thumb, and left and right go round.
func _climb(stick: Vector2, delta: float) -> void:
	var top := stalk.up - Beanstalk.REACHES
	var out := Vector3(cos(_side), 0, sin(_side))
	var along := Vector3(-out.z, 0, out.x)
	var before := _high
	if _over == 0.0 and _over_to == 0.0:
		var side := _side + stick.x * along.dot(_yaw.global_basis.x) * delta * 2.4
		# Not into a wall that it grows beside.
		var hips := stalk.global_position + stalk.middle(_high + Beanstalk.HIPS)
		if Matter.current.ray(hips, hips + Vector3(cos(side), 0, sin(side)) * 0.75, Matter.GROUND).is_empty():
			_side = side
		_high = clampf(_high - stick.y * CLIMB_SPEED * delta, 0.0, maxf(top, 0.0))
		if _high >= top - 0.01 and stick.y < -0.3 and not stalk.going:
			_over_to = 1.0
		elif _high <= 0.0 and stick.y > 0.3:
			let_go()
			return
	_over = move_toward(_over, _over_to, delta * 1.7)
	_high = minf(_high, maxf(top, 0.0)) if _over == 0.0 else top
	# Hanging from the side of it, then up past the leaves and onto them.
	var hanging := stalk.global_position + stalk.middle(_high + Beanstalk.HIPS) + out * Beanstalk.HANGS - Vector3.UP * Beanstalk.HIPS
	var stood := stalk.global_position + stalk.middle(stalk.up) + out * 0.35 + Vector3.UP * 0.02
	var beside := Vector3(hanging.x, stood.y, hanging.z) + out * 0.75
	global_position = hanging.lerp(beside, _over).lerp(beside.lerp(stood, _over), _over)
	model.rotation.y = lerp_angle(model.rotation.y, atan2(out.x, out.z), minf(TURN_SPEED * delta, 1.0))
	if _over >= 1.0 and _over_to == 1.0:
		stalk = null
		_hands_off = 0.8
		velocity = Vector3.ZERO
		return
	model.climb(_high - before if _over == 0.0 else delta * 0.8, delta, _over)


## Which way over the ground the thumb asks to go.
func way_of(stick: Vector2) -> Vector3:
	return (_yaw.global_basis * Vector3(stick.x, 0, stick.y)).normalized()


## Rising air carries them up at this speed or faster.
func lift(speed: float) -> void:
	velocity.y = maxf(velocity.y, minf(velocity.y + 1.2, speed))


## There is water all round them, to swim in.
func swim() -> void:
	_swims = true


## Puts them down somewhere else, turned by this much. The camera turns with them. It
## begins close behind them, so that it isn't on the wrong side of a wall.
func arrive(at: Vector3, turn: float) -> void:
	global_position = at
	velocity = Vector3(velocity.x, 0, velocity.z).rotated(Vector3.UP, turn)
	model.rotation.y += turn
	_yaw.rotation.y += turn
	_yaw_before += turn
	_arm.start_close()
	reset_physics_interpolation()


## Which way the detective faces, on the level.
func facing() -> Vector3:
	return -model.global_basis.z.normalized()


func camera() -> Camera3D:
	return _arm.camera


func arm() -> FollowCamera:
	return _arm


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
	turn.tween_property(_arm, "shoulder", 0.75 if on else SHOULDER, 0.4)
	_zoom = 2.3 if on else _zoom_before


## Shoves chairs and pails. A heavy one takes more of a push to get going.
func _push_things(move: Vector3) -> void:
	for n in get_slide_collision_count():
		var bump := get_slide_collision(n)
		if bump.get_collider() is Ward and move.length() > 0.5:
			# A hand's height, whichever part of them met it.
			var at := bump.get_position()
			at.y = global_position.y + 1.15
			bump.get_collider().touched(at, 0.55)
		var thing := bump.get_collider() as RigidBody3D
		if thing == null or move.length() < 0.3:
			continue
		var away := -bump.get_normal()
		away.y = 0.0
		var short := move.dot(away) * 0.7 - thing.linear_velocity.dot(away)
		if short > 0.0:
			thing.apply_impulse(away * minf(short * thing.mass, 4.0), bump.get_position() - thing.global_position)


func _process(delta: float) -> void:
	var zoom := minf(_zoom, AIM_ZOOM) if aiming or casting else _zoom
	_arm.zoom = lerpf(_arm.zoom, zoom, minf(delta * 8.0, 1.0))
	# With no room at all the camera ends up against their head, so look past them.
	model.visible = _arm.distance() > 0.45


## Remembers where they last stood safely, and notices when they are too deep.
func _mind_deep_water() -> void:
	if is_on_floor() and global_position.y > maxf(Matter.current.water_top(global_position), 0.0) - ANKLE_DEEP and not Ice.holds(global_position):
		if global_position.distance_to(_last_dry_spot) > 0.3 and _stands_for_good():
			_last_dry_spot = global_position
	elif global_position.y < deepest(global_position) - 0.4 and not _sinking:
		_sinking = true
		busy = true
		sank.emit()


## What they stand on won't be gone in a moment, as something made by a spell would be.
func _stands_for_good() -> bool:
	var under := Matter.current.ray(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.3, Matter.GROUND)
	return not under.is_empty() and not under.collider.has_meta("passing")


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
	if bubble or SpellField.has_air(spot + Vector3.UP):
		return Bubble.DEEPEST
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

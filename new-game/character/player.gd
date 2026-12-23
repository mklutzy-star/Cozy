class_name Player
extends CharacterBody3D
## The detective: left thumb walks (push further to run), right thumb looks
## around, and pinching moves the camera closer or further away.

## They are too deep in water. Whoever shows the screen answers with
## `climb_out`.
signal sank
## A hop has come to its end, a moment before their weight is on what is there.
signal landed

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
## How fast they are seen to step down into a hole, as a share of the way each second.
const STEPS_DOWN := 14.0
const MIN_ZOOM := 1.8
const MAX_ZOOM := 7.0
const SHOULDER := 0.5
const AIM_ZOOM := 2.2
## How fast they come down while they hold on to the air, in metres a second.
const GLIDES := 1.5
## A hop goes this much higher than where it ends, and no less than this much up.
const HOPS := 0.13
## Seconds in the air before they look as if they were.
const ALOFT := 0.12
## Under this many metres a second they walk slowly.
const SLOWLY := 3.0
## Metres from one footprint to the next when they hardly move, and so much more for each
## metre a second that they go. And from each to the line that they walk.
const STRIDE := 0.35
const STRIDES_ON := 0.22
const BESIDE := 0.1

## True while the book is open and while casting: the detective stands still.
var busy := false
## True while aiming a spell: they face where the camera looks, and walk.
var aiming := false
## True while a beam goes out from their hand: they face where the camera looks too.
var pointing := false
## True while casting, which keeps the camera close.
var casting := false
## The beanstalk they are climbing, if they are.
var stalk: Beanstalk
## True from a leap until they let go of the air, or land: they come down slowly.
var gliding := false
## Seconds for which they are soaked through: no fire burns them.
var soaked := 0.0
## Which way over the ground the thumb asks to go, as long as it is pushed far.
var wish := Vector3.ZERO
## How well leaves hide them: 1 while they stand still, 2 while they walk slowly too, 3 even
## when they run. 0 without any.
var hidden := 0
## Seconds for which a cloud round them still hides them.
var veiled := 0.0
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
## A dash: how fast it goes, and how many seconds of it are left.
var _dash := Vector3.ZERO
var _dash_left := 0.0
## A hop: where from and where to, how fast up at first, and how many seconds it has taken.
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _hop_up := 0.0
var _hopped := -1.0
## Seconds since they last stood on something.
var _aloft := 0.0

@onready var model: DetectiveModel = $Detective
@onready var _yaw: Node3D = $CameraYaw
@onready var _arm: FollowCamera = $CameraYaw/Arm


func _ready() -> void:
	set_meta("tags", ["living"])
	_last_dry_spot = global_position


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	if busy:
		stick = Vector2.ZERO
	soaked = maxf(soaked - delta, 0.0)
	wish = way_of(stick) * minf(stick.length(), 1.0)
	if stalk:
		_climb(stick, delta)
		return
	if is_hopping():
		_hop_on(delta)
		return
	if _dash_left > 0.0:
		_dash_on(delta)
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
	if _swims:
		speed *= SWIMS
	elif is_on_floor() and Matter.current.water.is_mud(global_position):
		speed *= Bog.WADES if Left.at_spot(global_position, "bog") else WADES
	var direction := way_of(stick)

	var sliding := is_on_floor() and Cover.at_spot(global_position, "sand") == null and (Ice.holds(global_position) or Frost.slippery(global_position))
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, (GRIP_ON_ICE if sliding else ACCELERATION) * delta)
	flat = _keep_out_of_the_sea(flat)
	velocity = Vector3(flat.x, maxf(velocity.y - GRAVITY * delta, -0.8 if _sinking else -INF), flat.z)
	if _swims:
		velocity.y = move_toward(velocity.y, SWIMS_UP, GRAVITY * 1.5 * delta)
		_swims = false
	if gliding:
		velocity.y = maxf(velocity.y, -GLIDES)
	move_and_slide()
	if gliding and is_on_floor() and velocity.y <= 0.0:
		gliding = false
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
	elif flat.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), minf(TURN_SPEED * delta, 1.0))
	veiled = maxf(veiled - delta, 0.0)
	_aloft = 0.0 if is_on_floor() else _aloft + delta
	model.flies = _aloft > ALOFT
	# The ground carries them over a hole in it, and they are drawn where its bottom is. In a
	# bog they are drawn as far down as they have sunk.
	model.position.y = lerpf(model.position.y, -maxf(Crater.depth_at(global_position), Bog.depth_at(global_position)) if is_on_floor() else 0.0, minf(STEPS_DOWN * delta, 1.0))
	_tread(gone.length() * delta, travelled)
	# On ice the legs do what the thumb asks, not what the ground does.
	model.animate(minf(travelled, speed) if sliding else travelled, delta, sliding and travelled > speed + 0.8)


## A foot comes down each time they have gone far enough for one, first one and then the
## other. Mud and snow keep its print.
func _tread(gone: float, pace: float) -> void:
	if not is_on_floor():
		_since_step = 1.0
		return
	_since_step += gone
	if pace < 0.1 or _since_step < STRIDE + STRIDES_ON * pace:
		return
	_since_step = 0.0
	_foot = 1 - _foot
	var turned := Basis(Vector3.UP, model.global_rotation.y)
	var at := global_position - turned.x * BESIDE * (1.0 if _foot == 1 else -1.0)
	Matter.current.water.tread(at, turned, _foot)
	Cover.tread(at, turned)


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


## Something pushes them this way, by so many metres a second more.
func push_back(way: Vector3, by: float) -> void:
	velocity += Vector3(way.x, 0.0, way.z) * by


## Throws them this many metres up.
func leap(high: float) -> void:
	velocity.y = maxf(velocity.y, sqrt(2.0 * GRAVITY * high))


## Hops from where they stand onto another place near by, up or down, as high as it takes.
func hop_to(at: Vector3) -> void:
	_hop_from = global_position
	_hop_to = at
	_hop_up = sqrt(2.0 * GRAVITY * (maxf(at.y - global_position.y, 0.0) + HOPS))
	_hopped = 0.0


func is_hopping() -> bool:
	return _hopped >= 0.0


## Nothing is in the way of a hop, so it only follows its arc.
func _hop_on(delta: float) -> void:
	_hopped += delta
	var up := _hop_to.y - _hop_from.y
	var seconds := (_hop_up + sqrt(maxf(_hop_up * _hop_up - 2.0 * GRAVITY * up, 0.0))) / GRAVITY
	var share := clampf(_hopped / seconds, 0.0, 1.0)
	# The feet clear the edge before they go over it.
	var along := smoothstep(0.1, 1.0, share)
	var high := _hop_up * _hopped - 0.5 * GRAVITY * _hopped * _hopped
	global_position = Vector3(lerpf(_hop_from.x, _hop_to.x, along), _hop_from.y + high if share < 1.0 else _hop_to.y, lerpf(_hop_from.z, _hop_to.z, along))
	var way := _hop_to - _hop_from
	if Vector2(way.x, way.z).length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-way.x, -way.z), minf(TURN_SPEED * delta, 1.0))
	velocity = Vector3.ZERO
	model.flies = share < 0.8
	model.animate(0.0, delta)
	if share >= 1.0:
		_hopped = -1.0
		_aloft = 0.0
		landed.emit()
		# So that they are on the floor at once, for whatever asks.
		velocity.y = -0.5
		move_and_slide()


## Takes them this far the way they face, in this many seconds. Walls stop them.
func dash(far: float, seconds: float) -> void:
	if stalk:
		let_go()
	if seat:
		get_up()
	_dash = -model.global_basis.z.normalized() * far / seconds
	_dash.y = 0.0
	_dash_left = seconds


func _dash_on(delta: float) -> void:
	# The last step is only as long as there is time left, so that it ends where it should.
	var part := clampf(_dash_left / delta, 0.0, 1.0)
	_dash_left -= delta
	# Deep water stops a dash as it stops a walk.
	var flat := _dash * part if _has_footing(global_position + _dash * delta + _dash.normalized() * 0.4) else Vector3.ZERO
	velocity = Vector3(flat.x, minf(velocity.y, 0.0) - GRAVITY * delta, flat.z)
	move_and_slide()
	if _dash_left <= 0.001 or flat == Vector3.ZERO:
		_dash_left = 0.0
		velocity = Vector3(0.0, velocity.y, 0.0)
	model.animate(RUN_SPEED, delta, false)


## True while leaves or a cloud hide them from whoever looks their way.
func is_unseen() -> bool:
	if veiled > 0.0:
		return true
	var pace := Vector2(velocity.x, velocity.z).length()
	return hidden >= 3 or hidden == 2 and pace < SLOWLY or hidden == 1 and pace < 0.2


## There is water all round them, to swim in.
func swim() -> void:
	_swims = true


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

extends CharacterBody3D
## Walks, flies, looks around, and turns touches into telekinesis (telekinesis.gd).
## The left thumb walks, and a double-tap there takes off or lands. Dragging on the right looks around, a tap selects,
## dragging what is selected moves it, a pinch brings it nearer or farther. The one button does the rest.

enum Job { STICK, LOOK, DRAG, PINCH, WHEEL, DRAW }

@export var walk_speed := 4.0
@export var fly_speed := 6.0
@export var highest := 10.0 ## how high they can fly, in metres
@export var look_speed := 0.005
@export var flick_speed := 7.0 ## an item dragged faster than this when the finger lifts is thrown
@export var wheel_wait := 0.2 ## seconds the button is held before the wheel shows

const LEFT_SIDE := 0.4 # this part of the screen is for the left thumb
const STICK_RADIUS := 90.0
const BUTTON_RADIUS := 58.0
const WHEEL_HUB := 50.0 # closer to the middle than this picks nothing
const WHEEL_RADIUS := 200.0
const ARROW := 7 # the slice that turns the page: 0 to 4 are the powers, clockwise from down-left

var jobs: Dictionary[int, Job] # what each finger on the screen is doing
var fingers: Dictionary[int, Vector2] # where it is
var starts: Dictionary[int, Vector2] # and where it came down, INF once it has moved
var stick_at := Vector2.ZERO
var stick := Vector2.ZERO
var drag_offset := Vector2.ZERO # from the dragging finger to where the item is held
var wheel_open := false
var wheel_held := 0.0 # seconds
var page := 0
var pick := -1 # the slice the thumb is on
var offered: Array # the page it is on
var last_tap := 1.0 # seconds since the last tap on the left
var last_tap_at := Vector2.ZERO
var flying := false
var hurt := 0.0 # 1 when a shot hits, then fades
var strength := 0.0 # of the small field at the hand
var lift := 0.0 # and of the one under the feet
var step := 0.0

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm
@onready var camera: Camera3D = $Pivot/SpringArm/Camera
@onready var level := pivot.rotation.x # how the camera looks when they fly level
@onready var body: Node3D = $Body
@onready var hand_field: MeshInstance3D = $Body/ArmR/HandField
@onready var feet_field: MeshInstance3D = $Body/FeetField
@onready var mind := $Telekinesis


func _ready() -> void:
	arm.add_excluded_object(get_rid())


## The middle of the button and of its wheel.
func button() -> Vector2:
	return get_viewport().get_visible_rect().size - Vector2(195, 200)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
			starts[event.index] = event.position
			_touch(event.index, event.position)
		else:
			_lift(event.index, event.position)
			jobs.erase(event.index)
			fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		fingers[event.index] = event.position
		if event.position.distance_to(starts.get(event.index, Vector2.INF)) > 12.0:
			starts[event.index] = Vector2.INF # it moved, so lifting it is not a tap
		_drag(event)


func _touch(finger: int, at: Vector2) -> void:
	var busy := jobs.values()
	if wheel_open and Job.WHEEL not in busy and at.distance_to(button()) > WHEEL_RADIUS:
		wheel_open = false # it was left open on another page, and this touch is not for it
	if Job.WHEEL not in busy and (wheel_open or at.distance_to(button()) < BUTTON_RADIUS * 1.2):
		if mind.drawing >= 0:
			mind.tap_button()
			return
		jobs[finger] = Job.WHEEL
		if not wheel_open:
			page = 0
			wheel_held = 0.0
		_point(at)
	elif mind.drawing >= 0:
		if Job.DRAW not in busy:
			jobs[finger] = Job.DRAW
			mind.draw_to(at)
	elif _in_hand() and _on_selected(at) and Job.DRAG not in busy:
		jobs[finger] = Job.DRAG
		drag_offset = mind.hold_at - at
	elif at.x < get_viewport().get_visible_rect().size.x * LEFT_SIDE and Job.STICK not in busy:
		jobs[finger] = Job.STICK
		stick_at = at
	elif _in_hand() and Job.PINCH not in busy and (Job.LOOK in busy or Job.DRAG in busy):
		jobs[jobs.find_key(Job.LOOK if Job.LOOK in busy else Job.DRAG)] = Job.PINCH
		jobs[finger] = Job.PINCH
	elif Job.LOOK not in busy and Job.PINCH not in busy:
		jobs[finger] = Job.LOOK


func _in_hand() -> bool:
	return mind.field and not mind.field.orbiting


func _on_selected(at: Vector2) -> bool:
	var middle := camera.unproject_position(mind.field.global_position)
	var edge := camera.unproject_position(mind.field.global_position + camera.global_basis.x * mind.field.radius())
	return at.distance_to(middle) < maxf(middle.distance_to(edge), 45.0)


func _drag(event: InputEventScreenDrag) -> void:
	match jobs.get(event.index, -1):
		Job.STICK:
			stick = ((event.position - stick_at) / STICK_RADIUS).limit_length()
		Job.LOOK:
			pivot.rotation.y -= event.relative.x * look_speed
			pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * look_speed, -1.2, 0.5)
		Job.DRAG:
			mind.hold_at = event.position + drag_offset
		Job.PINCH:
			for finger in jobs:
				if finger != event.index and jobs[finger] == Job.PINCH:
					# It keeps its size between the fingers, so spreading them brings it nearer.
					var before := fingers[finger].distance_to(event.position - event.relative)
					mind.depth *= before / maxf(fingers[finger].distance_to(event.position), 1.0)
		Job.WHEEL:
			_point(event.position)
		Job.DRAW:
			mind.draw_to(event.position)


func _lift(finger: int, at: Vector2) -> void:
	var tap := starts[finger] != Vector2.INF
	match jobs.get(finger, -1):
		Job.STICK:
			stick = Vector2.ZERO
			if tap and not mind.tapped(at):
				if last_tap < 0.35 and at.distance_to(last_tap_at) < 100.0:
					fly()
					last_tap = 1.0
				else:
					last_tap = 0.0
					last_tap_at = at
		Job.LOOK:
			if tap:
				mind.tapped(at)
		Job.DRAG:
			# A flick throws it. Otherwise it stays selected, where the finger left it.
			if _in_hand() and mind.field.items and mind.field.items[0].linear_velocity.length() > flick_speed:
				mind.deselect()
		Job.PINCH:
			for other in jobs:
				if other != finger and jobs[other] == Job.PINCH:
					jobs[other] = Job.LOOK
					starts[other] = Vector2.INF
		Job.WHEEL:
			_choose()
		Job.DRAW:
			mind.finish_drawing()


## The thumb is at this point of the wheel. Sliding on to the arrow turns the page.
func _point(at: Vector2) -> void:
	var way := at - button()
	var slice := -1
	if way.length() > WHEEL_HUB:
		slice = posmod(roundi(Vector2.UP.angle_to(way) / (TAU / 8.0)) + 3, 8)
		if slice == 5 or slice == 6 or slice == ARROW and mind.pages().size() == 1:
			slice = -1 # nothing there: the palm is
	if slice == ARROW and pick != ARROW:
		page = 1 - page
	pick = slice
	offered = shown()


## The thumb lifts from the wheel.
func _choose() -> void:
	var chosen := power()
	if pick == ARROW:
		wheel_open = true # so that a tap can pick from this page
	else:
		if chosen >= 0:
			if mind.can(chosen):
				mind.use(chosen)
		elif pick < 0 and not wheel_open:
			mind.tap_button()
		wheel_open = false
	pick = -1


## The power the thumb is on, -1 for none. When the page changes under it, because an orbit has just run out or caught
## what was in hand, it has to move before it picks from the new one.
func power() -> int:
	return offered[pick] if pick in range(5) and offered == shown() else -1


## The page of the wheel that shows.
func shown() -> Array:
	var pages: Array[Array] = mind.pages()
	page = mini(page, pages.size() - 1) # there is only one when nothing is selected any more
	return pages[page]


## Takes off, or lands.
func fly() -> void:
	flying = not flying
	motion_mode = MOTION_MODE_FLOATING if flying else MOTION_MODE_GROUNDED
	if flying:
		velocity.y = 4.0


## Called by shot.gd.
func shot_hit(_at: Vector3) -> void:
	hurt = 1.0


func _physics_process(delta: float) -> void:
	var move := Vector3(stick.x, 0, stick.y)
	if flying:
		# Where they look. The camera looks down a little from the start, and that counts as level, or they would sink.
		move = Basis.from_euler(Vector3(pivot.rotation.x - level, pivot.rotation.y, 0)) * move * fly_speed
		velocity = velocity.lerp(move, minf(4.0 * delta, 1.0))
		if global_position.y > highest:
			velocity.y = minf(velocity.y, 0.0)
	else:
		move = move.rotated(Vector3.UP, pivot.rotation.y) * walk_speed
		velocity.x = move.x
		velocity.z = move.z
		if not is_on_floor():
			velocity.y = maxf(velocity.y + get_gravity().y * delta, -5.0) # a soft landing
	move_and_slide()
	# Shove aside what they walk into, so a floor full of pieces can't trap them.
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		var item := bump.get_collider() as RigidBody3D
		if item:
			var way := -bump.get_normal()
			var lag := (move - item.linear_velocity).dot(way)
			item.apply_central_impulse(way * maxf(lag, 0.0) * minf(item.mass, 8.0) * 0.5)


func _process(delta: float) -> void:
	last_tap += delta
	if Job.WHEEL in jobs.values():
		wheel_held += delta
		if wheel_held > wheel_wait:
			wheel_open = true

	hurt = move_toward(hurt, 0.0, delta * 2.0)
	camera.h_offset = sin(hurt * 40.0) * hurt * 0.04

	strength = move_toward(strength, 1.0 if mind.field else 0.0, delta * 4.0)
	hand_field.visible = strength > 0.0
	(hand_field.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	lift = move_toward(lift, 1.0 if flying else 0.0, delta * 3.0)
	feet_field.visible = lift > 0.0
	(feet_field.material_override as ShaderMaterial).set_shader_parameter("strength", lift)

	# Face the selected item, or else the way they go.
	var facing := Vector3(velocity.x, 0, velocity.z)
	if _in_hand():
		facing = mind.field.global_position - global_position
	if Vector2(facing.x, facing.z).length() > 0.2:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-facing.x, -facing.z), 10.0 * delta)
	# In the air they lean into it and hover a little.
	var ahead := -velocity.rotated(Vector3.UP, -body.rotation.y).z / fly_speed
	body.rotation.x = lerpf(body.rotation.x, -0.6 * ahead * lift, minf(6.0 * delta, 1.0))
	body.position.y = sin(Time.get_ticks_msec() * 0.002) * 0.06 * lift

	# Swing the limbs while walking, let them hang while flying, and point the right arm at the selected item.
	var pace := Vector2(velocity.x, velocity.z).length()
	step += pace * delta * 2.5
	var swing := sin(step) * 0.6 * pace / walk_speed * (1.0 - lift)
	$Body/LegL.rotation.x = swing - 0.15 * lift
	$Body/LegR.rotation.x = -swing - 0.4 * lift
	$Body/ArmL.rotation.x = -swing - 0.3 * lift
	var arm_r: Node3D = $Body/ArmR
	var pose := Quaternion(Vector3.RIGHT, swing - 0.3 * lift)
	if _in_hand():
		var to_item: Vector3 = body.to_local(mind.field.global_position) - arm_r.position
		pose = Quaternion(Vector3.DOWN, to_item.normalized())
	arm_r.quaternion = arm_r.quaternion.slerp(pose, minf(10.0 * delta, 1.0))

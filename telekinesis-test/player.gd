extends CharacterBody3D
## Walks, looks around, and turns touches into telekinesis (telekinesis.gd):
## left thumb walks, dragging looks around, a tap selects an item, dragging that item moves it, the buttons do the rest.

enum Job { STICK, LOOK, DRAG, DEPTH, WHEEL, LINE }

@export var walk_speed := 4.0
@export var look_speed := 0.005
@export var flick_speed := 7.0 ## an item dragged faster than this when the finger lifts is thrown

const STICK_RADIUS := 90.0
const BUTTON_RADIUS := 48.0
const WHEEL_HUB := 45.0 # closer to the middle than this picks nothing
const WHEEL_RADIUS := 170.0

var jobs: Dictionary[int, Job] # what each finger on the screen is doing
var stick_at := Vector2.ZERO
var stick := Vector2.ZERO
var look_from := Vector2.ZERO # where the looking finger came down, INF once it has moved
var drag_offset := Vector2.ZERO # from the dragging finger to where the item is held
var wheel_open := false
var wheel_pick := -1 # the power the finger is on
var hurt := 0.0 # 1 when a shot hits, then fades
var strength := 0.0 # of the small field at the hand
var step := 0.0

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm
@onready var camera: Camera3D = $Pivot/SpringArm/Camera
@onready var body: Node3D = $Body
@onready var hand_field: MeshInstance3D = $Body/ArmR/HandField
@onready var mind := $Telekinesis


func _ready() -> void:
	arm.add_excluded_object(get_rid())


func stick_home() -> Vector2:
	return Vector2(170, get_viewport().get_visible_rect().size.y - 170)


## Where the Farther (1) and Nearer (-1) buttons sit: above the stick, for the free thumb.
func depth_button(dir: float) -> Vector2:
	return stick_home() + Vector2(-60 if dir < 0 else 60, -200)


func select_button() -> Vector2:
	return get_viewport().get_visible_rect().size - Vector2(105, 105)


func wheel_button() -> Vector2:
	return get_viewport().get_visible_rect().size - Vector2(265, 190)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position)
		else:
			_lift(event.index, event.position)
	elif event is InputEventScreenDrag:
		_drag(event)


func _touch(finger: int, at: Vector2) -> void:
	var busy := jobs.values()
	if wheel_open and Job.WHEEL not in busy:
		# A tap on the button left it open, so this tap picks from it or closes it.
		wheel_open = false
		if at.distance_to(wheel_button()) < WHEEL_RADIUS:
			_use(_power_at(at))
			return
	if at.distance_to(wheel_button()) < BUTTON_RADIUS * 1.2:
		jobs[finger] = Job.WHEEL
		wheel_open = true
		wheel_pick = -1
	elif at.distance_to(select_button()) < BUTTON_RADIUS * 1.4:
		if mind.field:
			mind.deselect()
		elif mind.aimed and mind.aimed.is_in_group("items"):
			mind.select(mind.aimed, mind.crosshair())
	elif mind.field and at.distance_to(depth_button(-1.0)) < BUTTON_RADIUS * 1.2:
		jobs[finger] = Job.DEPTH
		mind.depth_dir = -1.0
	elif mind.field and at.distance_to(depth_button(1.0)) < BUTTON_RADIUS * 1.2:
		jobs[finger] = Job.DEPTH
		mind.depth_dir = 1.0
	elif Job.STICK not in busy and at.distance_to(stick_home()) < STICK_RADIUS * 1.6:
		jobs[finger] = Job.STICK
		stick_at = at
	elif mind.drawing and Job.LINE not in busy:
		jobs[finger] = Job.LINE
		mind.draw_to(at)
	elif mind.field and _on_selected(at):
		jobs[finger] = Job.DRAG
		drag_offset = mind.hold_at - at
	elif Job.LOOK not in busy:
		jobs[finger] = Job.LOOK
		look_from = at


func _on_selected(at: Vector2) -> bool:
	var middle := camera.unproject_position(mind.field.global_position)
	var edge := camera.unproject_position(mind.field.global_position + camera.global_basis.x * mind.field.radius())
	return at.distance_to(middle) < maxf(middle.distance_to(edge), 45.0)


func _drag(event: InputEventScreenDrag) -> void:
	match jobs.get(event.index, -1):
		Job.STICK:
			stick = ((event.position - stick_at) / STICK_RADIUS).limit_length()
		Job.LOOK:
			if event.position.distance_to(look_from) > 12.0:
				look_from = Vector2.INF # it moved, so lifting it is not a tap
			pivot.rotation.y -= event.relative.x * look_speed
			pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * look_speed, -1.2, 0.5)
		Job.DRAG:
			mind.hold_at = event.position + drag_offset
		Job.WHEEL:
			wheel_pick = _power_at(event.position)
		Job.LINE:
			mind.draw_to(event.position)


func _lift(finger: int, at: Vector2) -> void:
	match jobs.get(finger, -1):
		Job.STICK:
			stick = Vector2.ZERO
		Job.LOOK:
			if look_from != Vector2.INF and not mind.field:
				var item: Node3D = mind.find(at)
				if item and item.is_in_group("items"):
					mind.select(item, at)
		Job.DRAG:
			# A flick throws it. Otherwise it stays selected, where the finger left it.
			if mind.field and mind.field.items[0].linear_velocity.length() > flick_speed:
				mind.deselect()
		Job.DEPTH:
			mind.depth_dir = 0.0
		Job.WHEEL:
			# Slid onto a power: that's the pick. Just a tap leaves the wheel open.
			if wheel_pick >= 0:
				wheel_open = false
				_use(wheel_pick)
		Job.LINE:
			mind.finish_wall()
	jobs.erase(finger)


## Which of the six powers lies this way from the middle of the wheel, -1 for none.
func _power_at(at: Vector2) -> int:
	var way := at - wheel_button()
	if way.length() < WHEEL_HUB:
		return -1
	return posmod(roundi(Vector2.UP.angle_to(way) / (TAU / 6.0)), 6)


func _use(power: int) -> void:
	if power >= 0 and mind.can(power):
		mind.use(power)


## Called by shot.gd.
func shot_hit(_at: Vector3) -> void:
	hurt = 1.0


func _physics_process(delta: float) -> void:
	var move := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, pivot.rotation.y) * walk_speed
	velocity.x = move.x
	velocity.z = move.z
	if not is_on_floor():
		velocity += get_gravity() * delta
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
	hurt = move_toward(hurt, 0.0, delta * 2.0)
	camera.h_offset = sin(hurt * 40.0) * hurt * 0.04

	strength = move_toward(strength, 1.0 if mind.field else 0.0, delta * 4.0)
	hand_field.visible = strength > 0.0
	(hand_field.material_override as ShaderMaterial).set_shader_parameter("strength", strength)

	# Face the selected item, or else the way they walk.
	var facing := Vector3(velocity.x, 0, velocity.z)
	if mind.field:
		facing = mind.field.global_position - global_position
	if Vector2(facing.x, facing.z).length() > 0.2:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-facing.x, -facing.z), 10.0 * delta)

	# Swing the limbs while walking, and point the right arm at the selected item.
	var pace := Vector2(velocity.x, velocity.z).length()
	step += pace * delta * 2.5
	var swing := sin(step) * 0.6 * pace / walk_speed
	$Body/LegL.rotation.x = swing
	$Body/LegR.rotation.x = -swing
	$Body/ArmL.rotation.x = -swing
	var arm_r: Node3D = $Body/ArmR
	var pose := Quaternion(Vector3.RIGHT, swing)
	if mind.field:
		var to_item: Vector3 = body.to_local(mind.field.global_position) - arm_r.position
		pose = Quaternion(Vector3.DOWN, to_item.normalized())
	arm_r.quaternion = arm_r.quaternion.slerp(pose, minf(10.0 * delta, 1.0))

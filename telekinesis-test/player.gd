extends CharacterBody3D
## Walks, looks around and moves items by telekinesis, all by touch:
## left thumb walks, dragging empty space looks, dragging an item moves it.

@export var walk_speed := 4.0
@export var look_speed := 0.005
@export var reach := 18.0 ## how far away an item can be grabbed, in metres
@export var hold_speed := 8.0 ## how eagerly a light item follows the finger
@export var max_speed := 14.0 ## top speed of a held or thrown item
@export var push_pull_speed := 6.0 ## Farther / Nearer buttons, metres a second

const STICK_RADIUS := 90.0
const BUTTON_RADIUS := 48.0

# Finger index doing each job, -1 when none is.
var stick_finger := -1
var look_finger := -1
var hold_finger := -1
var depth_finger := -1

var stick_at := Vector2.ZERO
var stick := Vector2.ZERO
var hold_at := Vector2.ZERO
var depth_dir := 0.0
var depth := 0.0
var held: RigidBody3D
var strength := 0.0
var step := 0.0

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm
@onready var camera: Camera3D = $Pivot/SpringArm/Camera
@onready var body: Node3D = $Body
@onready var field: MeshInstance3D = $Field
@onready var hand_field: MeshInstance3D = $Body/ArmR/HandField


func _ready() -> void:
	arm.add_excluded_object(get_rid())


func stick_home() -> Vector2:
	return Vector2(170, get_viewport().get_visible_rect().size.y - 170)


## Where the Farther (1) and Nearer (-1) buttons sit: above the stick, for the free thumb.
func button_at(dir: float) -> Vector2:
	return stick_home() + Vector2(-60 if dir < 0 else 60, -200)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag:
		if event.index == stick_finger:
			stick = ((event.position - stick_at) / STICK_RADIUS).limit_length()
		elif event.index == hold_finger:
			hold_at = event.position
		elif event.index == look_finger:
			pivot.rotation.y -= event.relative.x * look_speed
			pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * look_speed, -1.2, 0.5)


func _touch(finger: int, at: Vector2) -> void:
	if held:
		for dir: float in [-1.0, 1.0]:
			if at.distance_to(button_at(dir)) < BUTTON_RADIUS * 1.2:
				depth_finger = finger
				depth_dir = dir
				return
	if stick_finger < 0 and at.distance_to(stick_home()) < STICK_RADIUS * 1.6:
		stick_finger = finger
		stick_at = at
		return
	if not held:
		var item := _item_at(at)
		if item:
			_grab(item, finger, at)
			return
	if look_finger < 0:
		look_finger = finger


func _lift(finger: int) -> void:
	if finger == stick_finger:
		stick_finger = -1
		stick = Vector2.ZERO
	elif finger == look_finger:
		look_finger = -1
	elif finger == depth_finger:
		depth_finger = -1
		depth_dir = 0.0
	elif finger == hold_finger:
		_drop()


## The item nearest the finger, with some room for error, that no wall hides.
func _item_at(at: Vector2) -> RigidBody3D:
	var best: RigidBody3D
	var best_gap := INF
	for item: RigidBody3D in get_tree().get_nodes_in_group("items"):
		var pos := item.global_position
		if camera.is_position_behind(pos) or global_position.distance_to(pos) > reach:
			continue
		var middle := camera.unproject_position(pos)
		var edge := camera.unproject_position(pos + camera.global_basis.x * _radius(item))
		var gap := at.distance_to(middle)
		if gap > maxf(middle.distance_to(edge), 45.0) or gap >= best_gap:
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, pos, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best = item
			best_gap = gap
	return best


func _radius(item: RigidBody3D) -> float:
	var mesh: MeshInstance3D = item.get_node("Mesh")
	return mesh.get_aabb().size.length() * 0.5


func _grab(item: RigidBody3D, finger: int, at: Vector2) -> void:
	held = item
	hold_finger = finger
	hold_at = at
	depth = -camera.to_local(item.global_position).z
	held.gravity_scale = 0.0
	held.can_sleep = false
	held.sleeping = false
	field.scale = Vector3.ONE * (_radius(item) * 1.3 + 0.45)


## Lets go. The item keeps its speed, so a flick throws it.
func _drop() -> void:
	held.gravity_scale = 1.0
	held.can_sleep = true
	held = null
	hold_finger = -1


func _physics_process(delta: float) -> void:
	var move := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, pivot.rotation.y) * walk_speed
	velocity.x = move.x
	velocity.z = move.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

	if held:
		# Never closer to the camera than the character is, so it can't block the view.
		var nearest := camera.global_position.distance_to(pivot.global_position) + 1.0
		depth = clampf(depth + depth_dir * push_pull_speed * delta, nearest, nearest + reach)
		# Floats a little above the finger, so the finger doesn't cover it.
		var target := camera.project_position(hold_at, depth) + Vector3.UP * (0.25 + _radius(held) * 0.5)
		target.y += sin(Time.get_ticks_msec() * 0.002) * 0.06
		# Heavy items lag behind.
		var pull := hold_speed / (1.0 + held.mass / 20.0)
		held.linear_velocity = ((target - held.global_position) * pull).limit_length(max_speed)
		held.angular_velocity = held.angular_velocity.lerp(Vector3(0.2, 0.5, 0.1), 3.0 * delta)


func _process(delta: float) -> void:
	strength = move_toward(strength, 1.0 if held else 0.0, delta * 4.0)
	field.visible = strength > 0.0
	hand_field.visible = field.visible
	# One material is shared by both fields.
	(field.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	if held:
		field.global_position = held.global_position

	# Face the held item, or else the way they walk.
	var facing := Vector3(velocity.x, 0, velocity.z)
	if held:
		facing = held.global_position - global_position
	if Vector2(facing.x, facing.z).length() > 0.2:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-facing.x, -facing.z), 10.0 * delta)

	# Swing the limbs while walking, and point the right arm at the held item.
	var pace := Vector2(velocity.x, velocity.z).length()
	step += pace * delta * 2.5
	var swing := sin(step) * 0.6 * pace / walk_speed
	$Body/LegL.rotation.x = swing
	$Body/LegR.rotation.x = -swing
	$Body/ArmL.rotation.x = -swing
	var arm_r: Node3D = $Body/ArmR
	var pose := Quaternion(Vector3.RIGHT, swing)
	if held:
		var to_item := body.to_local(held.global_position) - arm_r.position
		pose = Quaternion(Vector3.DOWN, to_item.normalized())
	arm_r.quaternion = arm_r.quaternion.slerp(pose, minf(10.0 * delta, 1.0))

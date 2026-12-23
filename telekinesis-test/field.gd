extends MeshInstance3D
## A telekinetic field. Carries its items to `target` and holds them there until it lets go,
## so a field that nobody moves keeps its items hanging in the air.

@export var pull := 8.0 ## how eagerly a light item follows
@export var max_speed := 14.0

var target := Vector3.ZERO
var items: Array[RigidBody3D]
var places: Array[Vector3] # where each item belongs, from the middle of the field
var apart := 0.0 # 0 together, 1 pulled apart
var turn := 0.0
var strength := 0.0


func take(item: RigidBody3D, place := Vector3.ZERO) -> void:
	item.gravity_scale = 0.0
	item.can_sleep = false
	item.sleeping = false
	items.append(item)
	places.append(place)


## Drops everything. The items keep their speed.
func let_go() -> void:
	for item in items:
		item.gravity_scale = 1.0
		item.can_sleep = true
	items.clear()
	places.clear()


## Throws everything so that it comes down on `at`. Heavy items go slower.
func throw_at(at: Vector3, speed: float) -> void:
	var thrown := items.duplicate()
	let_go()
	for item: RigidBody3D in thrown:
		var way := at - item.global_position
		var time := maxf(way.length() * (1.0 + item.mass / 60.0) / speed, 0.1)
		item.linear_velocity = way / time - item.get_gravity() * time * 0.5


## Makes each part of the item an item of its own, and keeps hold of them all.
func pull_apart() -> void:
	var whole := items[0]
	var parts := whole.get_children()
	items.clear()
	places.clear()
	for part: Node3D in parts:
		var piece := RigidBody3D.new()
		piece.name = whole.name + part.name
		piece.collision_layer = whole.collision_layer
		piece.collision_mask = whole.collision_mask
		piece.mass = whole.mass / parts.size()
		piece.continuous_cd = true
		piece.add_to_group("items")
		whole.add_sibling(piece)
		piece.global_transform = part.global_transform
		piece.linear_velocity = whole.linear_velocity
		part.reparent(piece)
		take(piece, piece.global_position - whole.global_position)
	whole.queue_free()
	create_tween().tween_property(self, "apart", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC)


## How far the items reach from the middle of the field.
func radius() -> float:
	var far := 0.0
	for i in items.size():
		far = maxf(far, _place(i).length() + radius_of(items[i]))
	return far


## Half the diagonal of the box around an item.
static func radius_of(item: RigidBody3D) -> float:
	var box := AABB()
	for part: Node3D in item.get_children():
		var shape: MeshInstance3D = part.get_node("Mesh")
		box = box.merge(part.transform * shape.get_aabb())
	return box.size.length() * 0.5


func _place(i: int) -> Vector3:
	return places[i] + (places[i] * 0.7 + places[i].normalized() * 0.2) * apart


func _physics_process(delta: float) -> void:
	turn += apart * 0.4 * delta
	var bob := Vector3.UP * sin(Time.get_ticks_msec() * 0.002) * 0.06
	for i in items.size():
		var item := items[i]
		var way := target + bob + _place(i).rotated(Vector3.UP, turn) - item.global_position
		# Heavy items lag behind.
		var wanted := (way * pull / (1.0 + item.mass / 20.0)).limit_length(max_speed)
		item.linear_velocity = item.linear_velocity.lerp(wanted, minf(20.0 * delta, 1.0))
		item.angular_velocity = item.angular_velocity.lerp(Vector3(0.2, 0.5, 0.1), 3.0 * delta)


func _process(delta: float) -> void:
	strength = move_toward(strength, 1.0 if items else 0.0, delta * 4.0)
	(material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	if items:
		var middle := Vector3.ZERO
		for item in items:
			middle += item.global_position / items.size()
		global_position = middle
		scale = Vector3.ONE * (radius() * 1.3 + 0.45)
	elif strength == 0.0:
		queue_free()

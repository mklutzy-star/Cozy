extends RigidBody3D
## Something that can be carried: a body made of parts. Each part is a CollisionShape3D with its mesh in it.
## Parts can leave for another body, a loose piece or a crumpled ball, and come back: a whole item remembers them.

var home: Transform3D # where a whole item started
var places: Dictionary[Node3D, Transform3D] # its parts, wherever they are now, and where they belong in it
var holder: Node3D # the field that holds it
var size := 0.0 # half the diagonal of the box around it
var lag := Vector3.ZERO # from the body to its looks, while they fly after it
var escaping: Node3D # the orbit it has just left, or whoever that circles: neither can catch it for a moment
var glide: Tween


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	continuous_cd = true
	add_to_group("items")


## Only the items in main.tscn have parts by now, and those are the whole ones. Pieces and balls get theirs later.
func _ready() -> void:
	home = global_transform
	for part: Node3D in get_children():
		places[part] = part.transform
	_measure()


func parts() -> Array[Node3D]:
	var found: Array[Node3D]
	for child in get_children():
		if child.has_node("Mesh"):
			found.append(child)
	return found


## Goes to `at` and takes these parts over from the bodies they are in, each to its place in this one.
## They are there at once, and what you see of them flies after them.
func assemble(at: Transform3D, wanted: Dictionary[Node3D, Transform3D], seconds := 0.6, rise := 0.0) -> void:
	var from: Dictionary[Node3D, Transform3D]
	var others: Array[Node]
	for part in wanted:
		from[part] = (part.get_node("Mesh") as Node3D).global_transform
		if part.get_parent() not in others:
			others.append(part.get_parent())
	if not is_inside_tree():
		others[0].add_sibling(self)
	global_transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for part: CollisionShape3D in wanted:
		if part.get_parent() != self:
			part.get_parent().remove_child(part)
			add_child(part)
		part.transform = wanted[part]
		part.disabled = has_node("Core") # a ball rolls on its core
	_measure()
	for other in others:
		if other.parts().is_empty():
			other.leave()
	if glide:
		glide.kill()
	_glide(0.0, from, rise)
	glide = create_tween()
	glide.tween_method(_glide.bind(from, rise), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)


## Its parts have all gone. A whole item waits, out of the room, until it is put back together.
func leave() -> void:
	if glide:
		glide.kill()
	if holder:
		holder.give_up(self)
	get_parent().remove_child(self)
	if places.is_empty():
		queue_free()


## Called when it leaves an orbit. It gets a moment to fly clear of it, and through whoever it circled.
func escape(from: Node3D) -> void:
	escaping = from
	get_tree().create_timer(1.0).timeout.connect(_escaped)


func _escaped() -> void:
	escaping = null
	for who in get_collision_exceptions():
		if not (holder and holder.around == who):
			remove_collision_exception_with(who)


func _glide(t: float, from: Dictionary[Node3D, Transform3D], rise: float) -> void:
	lag = Vector3.ZERO
	for part in from:
		if part.get_parent() == self:
			var mesh: Node3D = part.get_node("Mesh")
			mesh.global_transform = from[part].interpolate_with(part.global_transform, t)
			mesh.global_position.y += sin(t * PI) * rise
			lag += (mesh.global_position - part.global_position) / from.size()


func _measure() -> void:
	var box := AABB()
	for part in parts():
		box = box.merge(part.transform * (part.get_node("Mesh") as MeshInstance3D).get_aabb())
	size = box.size.length() * 0.5
	if has_node("Core"):
		size = (($Core as CollisionShape3D).shape as SphereShape3D).radius * 1.2

extends MultiMeshInstance3D
## A telekinetic field. Carries its items to `target` and holds them there until it lets go, so a field that nobody
## moves keeps its items hanging in the air. As an orbit, it lets them circle someone or a place in the room.

const Item := preload("res://item.gd")

@export var pull := 8.0 ## how eagerly a light item follows
@export var max_speed := 14.0
@export var orbits: Array[Vector2] = [Vector2(1.6, 0.7), Vector2(1.8, 3.2), Vector2(2.8, 0.7), Vector2(3.0, 3.2),
		Vector2(1.6, 1.95), Vector2(1.8, 4.45), Vector2(2.8, 1.95), Vector2(3.0, 4.45)] ## how wide and how high the first orbit around the player is, the second, and so on
@export var spin := 1.0 ## how fast orbits turn, in radians a second
@export var fall_height := 4.5 ## how high items rise before they fall on an area
@export var rise_time := 1.3 ## how many seconds they get for that
@export var fall_speed := 9.0 ## how hard they come down, in metres a second

var target := Vector3.ZERO
var items: Array[Item]
var places: Array[Vector3] # where each item belongs, from the middle of the field
var pulled_apart := false
var apart := 0.0 # follows it, from 0 to 1
var turn := 0.0
var strength := 0.0
var wide := 0.0 # of the bubble around everything
var busy := false # its items are about to fall or on their way home, and can't be taken
# As an orbit:
var orbiting := false
var around: CharacterBody3D # who the items circle, null when the orbit has a place of its own
var slot := 0 # 0 for the first orbit around the player, 1 for the second, and so on
var ring := 0.0 # how far the items are from the middle
var prey: Node3D # what they go for when they are thrown one by one
var marked := false # its line is whole instead of dashed

@onready var line: MeshInstance3D = $Line


func take(item: Item, place := Vector3.ZERO) -> void:
	if item.holder:
		item.holder.give_up(item)
	item.holder = self
	item.gravity_scale = 0.0
	item.can_sleep = false
	item.sleeping = false
	items.append(item)
	places.append(place)


## Lets go of one item. It keeps its speed.
func give_up(item: Item) -> void:
	places.remove_at(items.find(item))
	items.erase(item)
	item.holder = null
	item.gravity_scale = 1.0
	item.can_sleep = true
	if orbiting:
		_let_out(item)


func let_go() -> void:
	for item: Item in items.duplicate():
		give_up(item)


## Throws an item so that it comes down on `at`. Heavy items go slower.
func throw(item: Item, at: Vector3, speed: float) -> void:
	give_up(item)
	var way := at - item.global_position
	var time := maxf(way.length() * (1.0 + item.mass / 60.0) / speed, 0.1)
	item.linear_velocity = way / time - item.get_gravity() * time * 0.5


func throw_all(at: Vector3, speed: float) -> void:
	for item: Item in items.duplicate():
		throw(item, at, speed)


## Throws the item of an orbit that has the shortest way to go. The others close the gap.
func throw_next(at: Vector3, speed: float) -> void:
	var next := items[0]
	for item in items:
		if item.global_position.distance_to(at) < next.global_position.distance_to(at):
			next = item
	throw(next, at, speed)
	if items:
		spread()


## Makes each part of the item an item of its own, and keeps hold of them all.
func pull_apart() -> void:
	var whole := items[0]
	var middle := whole.global_position
	var was_ball := whole.has_node("Core")
	var parts := whole.parts()
	for part in parts:
		var piece := Item.new()
		piece.mass = whole.mass / parts.size()
		piece.assemble(part.global_transform.orthonormalized(), {part: Transform3D.IDENTITY})
		take(piece, piece.global_position - middle)
	pulled_apart = true
	if was_ball:
		gather()


## Crushes everything into one tight ball.
func crumple() -> void:
	var parts: Array[Node3D]
	var mass := 0.0
	for item in items:
		parts.append_array(item.parts())
		mass += item.mass
	var boxes: Dictionary[Node3D, Vector3]
	var volume := 0.0
	for part in parts:
		var box := (part.get_node("Mesh") as MeshInstance3D).get_aabb().size
		boxes[part] = box
		volume += box.x * box.y * box.z
	parts.sort_custom(func(a: Node3D, b: Node3D) -> bool: return boxes[a].length() < boxes[b].length())
	var tight := pow(volume * 0.3, 1.0 / 3.0)
	var wanted: Dictionary[Node3D, Transform3D]
	for i in parts.size():
		# Evenly in all directions, the small parts inside, flat sides out. What is too long is squashed.
		var y := 1.0 - 2.0 * fposmod(i * 0.7549, 1.0)
		var out := Vector3(sqrt(1.0 - y * y), y, 0).rotated(Vector3.UP, i * 0.5698 * TAU)
		var flat := Vector3.ZERO
		flat[boxes[parts[i]].min_axis_index()] = 1.0
		var squash := (Vector3.ONE * tight * 1.3 / boxes[parts[i]]).min(Vector3.ONE)
		wanted[parts[i]] = Transform3D(Basis(Quaternion(flat, out)) * Basis.from_scale(squash), out * tight * pow((i + 0.5) / parts.size(), 1.0 / 3.0))
	var ball := Item.new()
	ball.mass = mass
	add_sibling(ball)
	var core := CollisionShape3D.new()
	core.name = "Core"
	core.shape = SphereShape3D.new()
	(core.shape as SphereShape3D).radius = tight * 1.1
	ball.add_child(core)
	ball.assemble(Transform3D(Basis.IDENTITY, global_position), wanted)
	take(ball)
	pulled_apart = false


## Draws the items close together, but not into each other. Ends an orbit.
func gather() -> void:
	leave_orbit()
	turn = 0.0
	var middle := Vector3.ZERO
	for item in items:
		middle += item.global_position / items.size()
	for i in items.size():
		places[i] = items[i].global_position - middle + Vector3.UP * sin(i * 2.4)
	for again in clampi(roundi(400.0 / items.size()), 8, 40):
		for i in items.size():
			places[i] *= 0.92
			for j in i:
				var way := places[i] - places[j]
				var short := (items[i].size + items[j].size) * 0.75 - way.length()
				if short > 0.0:
					places[i] += way.normalized() * short * 0.5
					places[j] -= way.normalized() * short * 0.5


## Lets the items circle someone.
func orbit(who: CharacterBody3D, which: int) -> void:
	leave_orbit()
	orbiting = true
	around = who
	slot = which
	target = who.global_position + Vector3.UP * orbits[slot % orbits.size()].y
	spread()


## Lets the items circle a place in the room, where they stay.
func orbit_at(place: Vector3) -> void:
	leave_orbit()
	orbiting = true
	target = place
	spread()


func leave_orbit() -> void:
	if orbiting:
		for item in items:
			_let_out(item)
	orbiting = false
	around = null
	pulled_apart = false


## In how many rows, one above the other, the items circle in an orbit this wide.
func rows(usual: float) -> int:
	return clampi(ceili(_room() / TAU / (usual + 0.8)), 1, 4)


## How wide an orbit of these items is: wide enough for all of them.
func ring_for(which: int) -> float:
	var usual := orbits[which % orbits.size()].x
	return maxf(usual, _room() / TAU / rows(usual))


func _room() -> float:
	var room := 0.0
	for item in items:
		room += item.size * 2.0 + 0.1
	return room


## Spreads the items round the orbit in the order they are in, the big ones with more room.
func spread() -> void:
	ring = ring_for(slot)
	var middle := Vector3.ZERO
	for item in items:
		middle += item.global_position - target
		if around:
			item.add_collision_exception_with(around)
	var front := atan2(middle.x, middle.z)
	var angles: Dictionary[Item, float]
	for item in items:
		var way := item.global_position - target
		angles[item] = wrapf(atan2(way.x, way.z) - front, -PI, PI)
	items.sort_custom(func(a: Item, b: Item) -> bool: return angles[a] < angles[b])
	turn = front
	var at := -PI
	for i in items.size():
		var half := (items[i].size + 0.05) / _room() * TAU
		at += half
		places[i] = Vector3.BACK.rotated(Vector3.UP, at) * ring + Vector3.UP * (i % rows(orbits[slot % orbits.size()].x)) * 0.8
		turn += (angles[items[i]] - at) / items.size() # so that nobody has far to go
		at += half


## Whether an item gets too close to the line of the orbit. One that has just left it doesn't count.
func catches(item: Item, distance: float) -> bool:
	if item.escaping == self or around and item.escaping == around:
		return false
	var out := item.global_position - target
	return Vector2(Vector2(out.x, out.z).length() - ring, out.y).length() < distance + item.size * 0.5


## An item leaves the orbit. All orbits around the player give it time to get away.
func _let_out(item: Item) -> void:
	if around:
		item.escape(around)
	else:
		item.escape(self)


## The items rise over an area on the floor, and then they fall on it.
func fall_on(middle: Vector3, across: float) -> void:
	leave_orbit()
	busy = true
	turn = 0.0
	target = middle + Vector3.UP * fall_height
	for i in items.size():
		places[i] = Vector3.BACK.rotated(Vector3.UP, i * 2.4) * across * sqrt(float(i) / items.size())
	create_tween().tween_callback(_fall).set_delay(rise_time)


func _fall() -> void:
	for item: Item in items.duplicate():
		give_up(item)
		item.linear_velocity = Vector3.DOWN * fall_speed


## How far the items reach from the middle of the field.
func radius() -> float:
	var far := 0.0
	for i in items.size():
		far = maxf(far, _place(i).length() + items[i].size)
	return far


func _place(i: int) -> Vector3:
	return places[i] + (places[i] * 0.7 + places[i].normalized() * 0.2) * smoothstep(0.0, 1.0, apart)


func _physics_process(delta: float) -> void:
	apart = move_toward(apart, 1.0 if pulled_apart else 0.0, delta)
	turn += (spin if orbiting else apart * 0.4) * delta
	if around:
		target = around.global_position + Vector3.UP * orbits[slot % orbits.size()].y
	var bob := Vector3.UP * sin(Time.get_ticks_msec() * 0.002) * 0.06
	for i in items.size():
		var item := items[i]
		if item.freeze:
			continue
		var place := _place(i).rotated(Vector3.UP, turn)
		var way := target + bob + place - item.global_position
		var along := around.velocity if around else Vector3.ZERO
		if orbiting:
			# Round the orbit instead of straight across, or they would fly through whoever is in the middle.
			var out := (item.global_position - target) * Vector3(1, 0, 1)
			var side := Vector3.UP.cross(out).limit_length(ring)
			way = out.normalized() * (ring - out.length()) + side * out.signed_angle_to(place * Vector3(1, 0, 1), Vector3.UP) + Vector3.UP * way.y
			along += side * spin
		# Heavy items lag behind.
		var wanted := (way * pull / (1.0 + item.mass / 20.0)).limit_length(max_speed) + along
		item.linear_velocity = item.linear_velocity.lerp(wanted, minf(20.0 * delta, 1.0))
		item.angular_velocity = item.angular_velocity.lerp(Vector3(0.2, 0.5, 0.1), 3.0 * delta)


func _process(delta: float) -> void:
	# Weaker around an orbit, or it would bend most of the view.
	var goal := 0.0
	if items:
		goal = 0.5 if orbiting else 1.0
	strength = move_toward(strength, goal, delta * 4.0)
	(material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	if items:
		var middle := Vector3.ZERO
		for item in items:
			middle += (item.global_position + item.lag) / items.size()
		global_position = middle
		wide = lerpf(wide, radius() * 1.3 + 0.45, minf(8.0 * delta, 1.0))
		# One bubble around everything in hand, or one around each item where they are far apart.
		var each := orbiting or busy
		var count := items.size() if each else 1
		if multimesh.instance_count != count:
			multimesh.instance_count = count
		for i in count:
			var at := items[i].global_position + items[i].lag - middle if each else Vector3.ZERO
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (items[i].size * 1.3 + 0.3 if each else wide)), at))
	elif strength == 0.0:
		queue_free()

	line.visible = orbiting
	if orbiting:
		line.global_transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * ring), target)
		var look := line.material_override as ShaderMaterial
		look.set_shader_parameter("dashes", 0.0 if marked else 40.0)
		look.set_shader_parameter("width", (0.008 if marked else 0.004) * strength)

extends Node3D
## The powers. Finds what the crosshair is on, carries the selected items in a field, and does what the wheel says.
## player.gd passes the touches on, hud.gd draws the button and the wheel.

enum { GRAB_MANY, SHIELD_ME, SHIELD_TARGET, DRAW_WALL, RETURN_ALL, THROW, SHIELD_IT, ORBIT, SUSPEND, PULL_APART,
		THROW_ALL, CRUMPLE, REBUILD, ALL_AT_ONCE, STOP_ORBIT, ONE_BY_ONE, FALL_ON_AREA, PLACE, AROUND_ME }

const Item := preload("res://item.gd")
const Field := preload("res://field.gd")
const Barrier := preload("res://barrier.gd")
const FIELD := preload("res://field.tscn")
const BARRIER := preload("res://barrier.tscn")

# What is on a page of the wheel, clockwise from down-left to up-right.
const ALWAYS: Array[int] = [RETURN_ALL, DRAW_WALL, SHIELD_TARGET, GRAB_MANY, SHIELD_ME]
const ONE: Array[int] = [PULL_APART, SUSPEND, ORBIT, THROW, SHIELD_IT]
const PIECE: Array[int] = [REBUILD, SUSPEND, ORBIT, THROW, SHIELD_IT]
const MANY: Array[int] = [REBUILD, SUSPEND, ORBIT, THROW_ALL, CRUMPLE]
const ORBIT_HERE: Array[int] = [FALL_ON_AREA, ONE_BY_ONE, STOP_ORBIT, ALL_AT_ONCE, PLACE]
const ORBIT_THERE: Array[int] = [FALL_ON_AREA, ONE_BY_ONE, STOP_ORBIT, ALL_AT_ONCE, AROUND_ME]

@export var reach := 18.0 ## how far away an item can be selected, in metres
@export var throw_speed := 18.0 ## metres a second
@export var throw_gap := 0.25 ## seconds between the items of an orbit that is thrown one by one
@export var catch_distance := 0.5 ## how close to an orbit loose things get before it takes them along, in metres
@export var return_time := 1.2 ## seconds until everything is back where it started
@export var longest_wall := 12.0 ## metres
@export var smallest_area := 1.0 ## what a tap for Fall on area gives, in metres from the middle
@export var widest_area := 5.0
@export var first_circle := 70.0 ## how wide Grab many starts, in pixels from the crosshair
@export var widest_circle := 340.0
@export var circle_growth := 250.0 ## pixels a second
@export var aimed_look: Material
@export var selected_look: Material

var wholes: Array # every whole item, also while it is in pieces
var aimed: Node3D: # the item or dummy the crosshair is on
	get: # A piece can be gone before the next look.
		return aimed if is_instance_valid(aimed) and aimed.is_inside_tree() else null
var lit: Dictionary[Node3D, Material] # what is highlighted, and how
var field: Field # what is selected: a field in hand, or an orbit. Null for nothing
var hold_at := Vector2.ZERO # where on the screen it is held
var depth := 0.0 # and how far from the camera
var trying: int: # the power under the thumb
	get:
		return player.power()
var circle := 0.0 # of Grab many
var drawing := -1 # the next drag on the screen draws for this power
var drawn: PackedVector3Array # points on the floor: a wall so far, or the middle of an area
var length := 0.0 # of that wall, or how far the area reaches

@onready var player: CharacterBody3D = get_parent()
@onready var pivot: Node3D = $"../Pivot"
@onready var camera: Camera3D = $"../Pivot/SpringArm/Camera"


func _ready() -> void:
	wholes = get_tree().get_nodes_in_group("items")


func _exit_tree() -> void:
	for whole: Item in wholes:
		if not whole.get_parent():
			whole.free()


func _physics_process(delta: float) -> void:
	_catch()
	if field and field.items.is_empty():
		field = null
	if field and not field.orbiting:
		# Never closer to the camera than the character is, so it can't block the view, and clear of the orbits around them.
		var nearest := 0.6
		for orbit in orbits():
			if orbit.around:
				nearest = maxf(nearest, orbit.ring + catch_distance)
		nearest += camera.global_position.distance_to(pivot.global_position) + field.radius()
		depth = clampf(depth, nearest, nearest + reach)
		field.target = _hold_point()

	aimed = find(crosshair())
	circle = minf(circle + circle_growth * delta, widest_circle) if trying == GRAB_MANY else first_circle
	var looks: Dictionary[Node3D, Material] = {}
	if aimed:
		looks[aimed] = aimed_look
	if trying == GRAB_MANY:
		for item in circled():
			looks[item] = aimed_look
	if field:
		for item in field.items:
			looks[item] = selected_look
	for thing in lit.keys() + looks.keys():
		if is_instance_valid(thing) and lit.get(thing) != looks.get(thing):
			for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
				mesh.material_overlay = looks.get(thing)
	lit = looks
	for orbit in orbits():
		orbit.marked = orbit == field


## Loose items that come too close to an orbit become part of it. So do the ones in hand, but not of the player's own orbits.
func _catch() -> void:
	for orbit in orbits():
		for item: Item in get_tree().get_nodes_in_group("items"):
			var in_hand := field != null and item.holder == field and not field.orbiting and not orbit.around
			if (item.holder == null or in_hand) and orbit.catches(item, catch_distance):
				orbit.take(item)
				orbit.spread()


func orbits() -> Array[Field]:
	var found: Array[Field]
	for other: Field in get_tree().get_nodes_in_group("fields"):
		if other.orbiting and other.items:
			found.append(other)
	return found


func crosshair() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5


## What a line from the camera through this point on the screen hits first. It passes what is in hand,
## what is about to fall or on its way home, and what is in an orbit.
func _ray(at: Vector2, far: float, layers: int, pass_orbits := true) -> Dictionary:
	var skip: Array[RID]
	for other: Field in get_tree().get_nodes_in_group("fields"):
		if other.busy or (pass_orbits if other.orbiting else other == field):
			for item in other.items:
				skip.append(item.get_rid())
	var from := camera.project_ray_origin(at)
	var to := from + camera.project_ray_normal(at) * far
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, layers, skip))


func _can_aim_at(thing: Node3D) -> bool:
	if thing is Item and thing.holder and (thing.holder == field or thing.holder.orbiting or thing.holder.busy):
		return false
	var pos := thing.global_position
	if camera.is_position_behind(pos) or player.global_position.distance_to(pos) > reach:
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, pos, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	return not wall or wall.collider == thing


## The item or dummy at this point on the screen. A near miss counts, unless a wall is in the way.
func find(at: Vector2) -> Node3D:
	var hit := _ray(at, reach + 4.0, 1 | 2)
	if hit and (hit.collider is Item or hit.collider.is_in_group("targets")):
		return hit.collider
	var best: Node3D
	var best_gap := 45.0
	for thing: Node3D in get_tree().get_nodes_in_group("items") + get_tree().get_nodes_in_group("targets"):
		var gap := at.distance_to(camera.unproject_position(thing.global_position))
		if gap < best_gap and _can_aim_at(thing):
			best = thing
			best_gap = gap
	return best


## The items in the circle of Grab many.
func circled() -> Array[Item]:
	var found: Array[Item]
	for item: Item in get_tree().get_nodes_in_group("items"):
		if crosshair().distance_to(camera.unproject_position(item.global_position)) < circle and _can_aim_at(item):
			found.append(item)
	return found


## What a finger is on: an orbit, an item or the dummy.
func touching(at: Vector2) -> Node3D:
	var hit := _ray(at, reach + 4.0, 1 | 2, false)
	var item: Item = hit.collider if hit and hit.collider is Item else null
	if item and item.holder and item.holder.orbiting:
		return item.holder
	# A near miss of the line of an orbit counts, but not when there is an item right under the finger.
	var best: Field
	var best_gap := 12.0 if item else 35.0
	for orbit in orbits():
		var line := ring(orbit.target, orbit.ring)
		for i in range(0, line.size(), 2):
			if not (camera.is_position_behind(line[i]) or camera.is_position_behind(line[i + 1])):
				var gap := at.distance_to(Geometry2D.get_closest_point_to_segment(at, camera.unproject_position(line[i]), camera.unproject_position(line[i + 1])))
				if gap < best_gap:
					best = orbit
					best_gap = gap
	return best if best else item if item else find(at)


## A tap on the screen selects the item or the orbit that is there. Says whether there was anything.
func tapped(at: Vector2) -> bool:
	var thing := touching(at)
	if thing is Field:
		var other := thing != field
		if field:
			deselect()
		if other:
			field = thing
	elif thing is Item and (not field or field.orbiting):
		select(thing, at)
	return thing != null


## Takes hold of an item: it lifts, and stays over this point on the screen.
func select(item: Item, at: Vector2) -> void:
	field = item.holder # One that was left hanging comes with the field that holds it.
	if not field:
		field = _new_field(item.global_position)
		field.take(item)
	hold_at = at
	depth = -camera.to_local(field.global_position).z


## Drops what is in hand. An orbit keeps circling.
func deselect() -> void:
	if not field.orbiting:
		field.let_go()
	field = null


func _new_field(at: Vector3) -> Field:
	var made: Field = FIELD.instantiate()
	player.add_sibling(made)
	made.global_position = at
	made.target = at
	return made


## Floats above the finger or the crosshair, so it covers neither.
func _hold_point() -> Vector3:
	return camera.project_position(hold_at, depth) + Vector3.UP * (0.2 + field.radius() * 0.8)


## Where a throw goes: to what the crosshair is on, or else where it points.
func aim_point() -> Vector3:
	var hit := _ray(crosshair(), 60.0, 1 | 2)
	if aimed and not (hit and hit.collider == aimed):
		return aimed.global_position
	return hit.position if hit else camera.project_position(crosshair(), 30.0)


## What the button says, and does when it is tapped.
func tap_label() -> String:
	if drawing >= 0:
		return "Cancel"
	if not field:
		return "Select"
	return "Throw\none" if field.orbiting else "Deselect"


func tap_button() -> void:
	if drawing >= 0:
		_stop_drawing()
	elif not field:
		if aimed is Item:
			select(aimed, crosshair())
	elif field.orbiting:
		field.throw_next(aim_point(), throw_speed)
	else:
		deselect()


## The pages of the wheel: first what fits what is selected, then what always works.
func pages() -> Array[Array]:
	if not field:
		return [ALWAYS]
	if field.orbiting:
		return [ORBIT_HERE if field.around else ORBIT_THERE, ALWAYS]
	if field.items.size() != 1:
		return [MANY, ALWAYS]
	return [ONE if field.items[0].parts().size() > 1 else PIECE, ALWAYS]


## Whether the wheel can offer this now.
func can(power: int) -> bool:
	match power:
		SHIELD_TARGET:
			return aimed != null
		RETURN_ALL:
			return wholes.any(_is_away)
		REBUILD:
			return not _broken().is_empty()
	return true


func use(power: int) -> void:
	match power:
		GRAB_MANY:
			_grab(circled())
		SHIELD_ME:
			_shield(player, 0.95, 1.25)
		SHIELD_TARGET:
			_shield(aimed, 0.0, aimed.size + 0.35 if aimed is Item else 1.25)
		SHIELD_IT:
			_shield(field.items[0], 0.0, field.items[0].size + 0.35)
		DRAW_WALL, FALL_ON_AREA:
			drawing = power
			length = 0.0
		RETURN_ALL:
			for whole: Item in wholes.filter(_is_away):
				_send_home(whole)
		THROW, THROW_ALL, ALL_AT_ONCE:
			field.throw_all(aim_point(), throw_speed)
			field = null
		ONE_BY_ONE:
			_throw_one_by_one(field)
		SUSPEND:
			field = null # the field itself stays, and keeps holding it there
		PULL_APART:
			field.pull_apart()
		CRUMPLE:
			field.crumple()
		REBUILD:
			for whole in _broken():
				whole.assemble(Transform3D(whole.basis, _middle_of_pieces(whole)), whole.places)
				field.take(whole)
			field.gather()
		ORBIT:
			field.orbit(player, _free_slot())
			field = null
		AROUND_ME:
			field.orbit(player, _free_slot())
		PLACE:
			field.orbit_at(_spot())
		STOP_ORBIT:
			field.gather()
			hold_at = crosshair()
			depth = 0.0


## Adds these items to what is selected.
func _grab(found: Array[Item]) -> void:
	if found.is_empty():
		return
	if not field:
		field = _new_field(found[0].global_position)
		hold_at = crosshair()
		depth = -camera.to_local(found[0].global_position).z
	for item in found:
		field.take(item)
	if field.orbiting:
		field.spread()
	else:
		field.gather()


func _throw_one_by_one(orbit: Field) -> void:
	orbit.prey = aimed
	var tween := orbit.create_tween().set_loops(orbit.items.size())
	tween.tween_callback(func() -> void:
		if orbit.orbiting and orbit.items:
			var there := is_instance_valid(orbit.prey) and orbit.prey.is_inside_tree()
			orbit.throw_next(orbit.prey.global_position if there else aim_point(), throw_speed))
	tween.tween_interval(throw_gap)


## Whether a whole item is not where it started, or not whole.
func _is_away(whole: Item) -> bool:
	if whole.freeze:
		return false # it is on its way
	if not whole.is_inside_tree() or whole.holder:
		return true
	var turned := whole.home.basis.get_rotation_quaternion().angle_to(whole.basis.get_rotation_quaternion())
	return turned > 0.2 or whole.home.origin.distance_to(whole.position) > 0.05


func _send_home(whole: Item) -> void:
	var carrier := _new_field(whole.home.origin)
	carrier.busy = true
	whole.assemble(whole.home, whole.places, return_time, 1.5)
	whole.freeze = true # only now, or it would keep the speed it had before it was taken apart
	carrier.take(whole)
	carrier.create_tween().tween_callback(func() -> void:
		whole.freeze = false
		carrier.let_go()).set_delay(return_time)


## The items that have pieces among what is selected.
func _broken() -> Array:
	return wholes.filter(func(whole: Item) -> bool:
		return not whole.is_inside_tree() and whole.places.keys().any(func(part: Node) -> bool: return part.get_parent().holder == field))


func _middle_of_pieces(whole: Item) -> Vector3:
	var middle := Vector3.ZERO
	var count := 0
	for part in whole.places:
		if part.get_parent().holder == field:
			middle += part.global_position
			count += 1
	return middle / count


func _free_slot() -> int:
	var slot := 0
	while orbits().any(func(orbit: Field) -> bool: return orbit != field and orbit.around and orbit.slot == slot):
		slot += 1
	return slot


## The middle of an orbit that is placed where the crosshair points: over the floor, in front of a wall, or around the dummy.
func _spot() -> Vector3:
	var biggest := 0.0
	for item in field.items:
		biggest = maxf(biggest, item.size)
	var height := maxf(0.7, biggest + 0.1)
	var hit := _ray(crosshair(), 60.0, 1 | 2)
	var at := camera.project_position(crosshair(), 10.0)
	if hit:
		at = hit.position + hit.normal * (height if hit.normal.y > 0.7 else 0.1)
	for thing: Node3D in [aimed, hit.get("collider")]:
		if thing and thing.is_in_group("targets"):
			at = thing.global_position
	at.y = maxf(at.y, height)
	# With room for the items on every side.
	var room := field.ring + biggest
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + side * room, 1))
		if wall:
			at -= side * (room - at.distance_to(wall.position))
	return at


func _shield(who: Node3D, middle: float, radius: float) -> void:
	for other: Barrier in get_tree().get_nodes_in_group("barriers"):
		if other.around == who and other.lasts > 0.0:
			other.end() # a second time takes it down
			return
	var bubble: Barrier = BARRIER.instantiate()
	player.add_sibling(bubble)
	bubble.surround(who, middle, radius)


## Draws a wall or an area on the floor under this point on the screen.
func draw_to(at: Vector2) -> void:
	var hit := _ray(at, 60.0, 1)
	if not hit:
		return
	var point := Vector3(hit.position.x, 0, hit.position.z)
	if drawn.is_empty():
		drawn.append(point)
	elif drawing == FALL_ON_AREA:
		length = drawn[0].distance_to(point)
	else:
		point = drawn[-1].move_toward(point, longest_wall - length)
		if drawn[-1].distance_to(point) > 0.3:
			length += drawn[-1].distance_to(point)
			drawn.append(point)


## How far the area reaches.
func area() -> float:
	return clampf(length, smallest_area, widest_area)


## Raises the wall, or lets the orbit fall on the area. Just a tap draws no line, and so no wall.
func finish_drawing() -> void:
	if drawing == DRAW_WALL and drawn.size() > 1:
		var wall: Barrier = BARRIER.instantiate()
		player.add_sibling(wall)
		wall.raise_wall(drawn)
	elif drawing == FALL_ON_AREA and drawn and field and field.orbiting:
		field.fall_on(drawn[0], area())
		field = null
	_stop_drawing()


func _stop_drawing() -> void:
	drawing = -1
	drawn.clear()


## Lines that show what a power would do, as pairs of points.
func preview(power: int) -> PackedVector3Array:
	var lines := PackedVector3Array()
	match power:
		SHIELD_ME:
			lines = _circle(player.global_position + Vector3.UP * 0.95, 1.25)
		SHIELD_TARGET:
			lines = _circle(aimed.global_position, aimed.size + 0.35 if aimed is Item else 1.25)
		SHIELD_IT:
			lines = _circle(field.global_position, field.items[0].size + 0.35)
		SUSPEND:
			lines = _circle(field.global_position, field.radius() + 0.1)
		DRAW_WALL:
			var ahead := pivot.global_basis.x.cross(Vector3.UP) * -2.5
			var side := pivot.global_basis.x * 1.5
			var feet := player.global_position + ahead
			var top := Vector3.UP * 2.6
			lines = [feet - side, feet + side, feet + side, feet + side + top, feet + side + top, feet - side + top, feet - side + top, feet - side]
		RETURN_ALL:
			for whole: Item in wholes.filter(_is_away):
				lines.append_array([whole.places.keys()[0].global_position, whole.home.origin])
		THROW, THROW_ALL, ALL_AT_ONCE:
			lines = _circle(aim_point(), 0.35)
			for item in field.items:
				lines.append_array([item.global_position, aim_point()])
		ONE_BY_ONE:
			lines = _circle(aim_point(), 0.35)
			for i in field.items.size():
				lines.append_array([field.items[i].global_position, field.items[i - 1].global_position if i > 0 else aim_point()])
		PULL_APART:
			for part in field.items[0].parts():
				var way := part.global_position - field.items[0].global_position
				lines.append_array([part.global_position, part.global_position + way * 0.7 + way.normalized() * 0.2])
		CRUMPLE, REBUILD:
			for item in field.items:
				lines.append_array([item.global_position, field.global_position])
		ORBIT, AROUND_ME:
			var slot := _free_slot()
			lines = ring(player.global_position + Vector3.UP * field.orbits[slot % field.orbits.size()].y, field.ring_for(slot))
		PLACE:
			lines = ring(_spot(), field.ring)
		STOP_ORBIT:
			for item in field.items:
				lines.append_array([item.global_position, camera.project_position(crosshair(), 8.0)])
		FALL_ON_AREA:
			var hit := _ray(crosshair(), 60.0, 1)
			if hit:
				var middle := Vector3(hit.position.x, 0, hit.position.z)
				lines = ring(middle, smallest_area)
				for i in 5:
					var spot := middle + Vector3.BACK.rotated(Vector3.UP, i * TAU / 5.0) * smallest_area * 0.6
					lines.append_array([spot + Vector3.UP * 2.5, spot])
	return lines


## A dashed circle that lies flat.
func ring(middle: Vector3, across: float) -> PackedVector3Array:
	return _circle(middle, across, Vector3.RIGHT, Vector3.BACK)


## A dashed circle that faces the camera.
func _circle(middle: Vector3, across: float, side := camera.global_basis.x, up := camera.global_basis.y) -> PackedVector3Array:
	var lines := PackedVector3Array()
	for i in 48:
		for end: float in [i, i + 0.6]:
			lines.append(middle + (side * cos(end / 48.0 * TAU) + up * sin(end / 48.0 * TAU)) * across)
	return lines

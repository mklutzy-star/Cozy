extends Node3D
## The powers. Finds what the crosshair is on, carries the selected item in a field, and does what the wheel says.
## player.gd passes the touches on, hud.gd draws the buttons.

enum { THROW, SUSPEND, SHIELD_ME, SHIELD_TARGET, DRAW_WALL, PULL_APART } # clockwise round the wheel, from the top

const Field := preload("res://field.gd")
const Barrier := preload("res://barrier.gd")
const FIELD := preload("res://field.tscn")
const BARRIER := preload("res://barrier.tscn")

@export var reach := 18.0 ## how far away an item can be selected, in metres
@export var push_pull_speed := 6.0 ## Farther / Nearer buttons, metres a second
@export var throw_speed := 18.0 ## metres a second
@export var longest_wall := 12.0 ## metres
@export var aimed_look: Material
@export var selected_look: Material

var aimed: Node3D # the item or dummy the crosshair is on
var lit: Dictionary[Node3D, Material] # what is highlighted, and how
var field: Field # carries the selected item, null when nothing is selected
var hold_at := Vector2.ZERO # where on the screen it is held
var depth := 0.0 # and how far from the camera
var depth_dir := 0.0 # 1 while Farther is down, -1 while Nearer is
var drawing := false # the next drag on the screen draws a wall
var line: PackedVector3Array # its points on the floor so far
var line_length := 0.0

@onready var player: CharacterBody3D = get_parent()
@onready var pivot: Node3D = $"../Pivot"
@onready var camera: Camera3D = $"../Pivot/SpringArm/Camera"


func _physics_process(delta: float) -> void:
	if field:
		# Never closer to the camera than the character is, so it can't block the view.
		var nearest := camera.global_position.distance_to(pivot.global_position) + 1.0
		depth = clampf(depth + depth_dir * push_pull_speed * delta, nearest, nearest + reach)
		# Floats above the finger or the crosshair, so it covers neither.
		field.target = camera.project_position(hold_at, depth) + Vector3.UP * (0.2 + field.radius() * 0.8)

	aimed = find(crosshair())
	var looks: Dictionary[Node3D, Material] = {}
	if aimed:
		looks[aimed] = aimed_look
	if field:
		for item in field.items:
			looks[item] = selected_look
	for thing in lit.keys() + looks.keys():
		if is_instance_valid(thing) and lit.get(thing) != looks.get(thing):
			for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
				mesh.material_overlay = looks.get(thing)
	lit = looks


func crosshair() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5


func _ray(at: Vector2, far: float, layers: int) -> Dictionary:
	var skip: Array[RID]
	if field:
		for item in field.items:
			skip.append(item.get_rid())
	var from := camera.project_ray_origin(at)
	var to := from + camera.project_ray_normal(at) * far
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, layers, skip))


## The item or dummy at this point on the screen. A near miss counts, unless a wall is in the way.
func find(at: Vector2) -> Node3D:
	var hit := _ray(at, reach + 4.0, 1 | 2)
	if hit and (hit.collider.is_in_group("items") or hit.collider.is_in_group("targets")):
		return hit.collider
	var best: Node3D
	var best_gap := 45.0
	for thing: Node3D in get_tree().get_nodes_in_group("items") + get_tree().get_nodes_in_group("targets"):
		var pos := thing.global_position
		if camera.is_position_behind(pos) or player.global_position.distance_to(pos) > reach:
			continue
		if field and thing is RigidBody3D and thing in field.items:
			continue
		var gap := at.distance_to(camera.unproject_position(pos))
		if gap < best_gap:
			var ray := PhysicsRayQueryParameters3D.create(camera.global_position, pos, 1)
			var wall := get_world_3d().direct_space_state.intersect_ray(ray)
			if not wall or wall.collider == thing:
				best = thing
				best_gap = gap
	return best


## Takes hold of an item: it lifts, and stays over this point on the screen.
func select(item: RigidBody3D, at: Vector2) -> void:
	# One that was left hanging comes with the field that holds it.
	for other: Field in get_tree().get_nodes_in_group("fields"):
		if item in other.items:
			field = other
	if not field:
		field = FIELD.instantiate()
		player.add_sibling(field)
		field.global_position = item.global_position
		field.take(item)
	hold_at = at
	depth = -camera.to_local(item.global_position).z


func deselect() -> void:
	field.let_go()
	field = null


## Whether the wheel can offer this now.
func can(power: int) -> bool:
	match power:
		THROW, SUSPEND:
			return field != null
		PULL_APART:
			return field != null and field.items.size() == 1 and field.items[0].get_child_count() > 1
		SHIELD_TARGET:
			return field != null or aimed != null
	return true


func use(power: int) -> void:
	match power:
		THROW:
			var hit := _ray(crosshair(), 60.0, 1 | 2)
			var at: Vector3 = hit.position if hit else camera.project_position(crosshair(), 30.0)
			field.throw_at(at, throw_speed)
			field = null
		SUSPEND:
			field = null # the field itself stays, and keeps holding it there
		SHIELD_ME:
			_shield(player, 0.95, 1.25)
		SHIELD_TARGET:
			if field:
				# One item keeps its bubble when it is dropped; a pulled apart one is shielded as a whole.
				var who: Node3D = field
				if field.items.size() == 1:
					who = field.items[0]
				_shield(who, 0.0, field.radius() + 0.35)
			elif aimed.is_in_group("items"):
				_shield(aimed, 0.0, Field.radius_of(aimed) + 0.35)
			else:
				_shield(aimed, 0.0, 1.25)
		DRAW_WALL:
			drawing = true
		PULL_APART:
			field.pull_apart()


func _shield(who: Node3D, middle: float, radius: float) -> void:
	for other: Barrier in get_tree().get_nodes_in_group("barriers"):
		if other.around == who and other.lasts > 0.0:
			other.end() # a second time takes it down
			return
	var bubble: Barrier = BARRIER.instantiate()
	player.add_sibling(bubble)
	bubble.surround(who, middle, radius)


## Draws the line on to the floor under this point on the screen.
func draw_to(at: Vector2) -> void:
	var hit := _ray(at, 60.0, 1)
	if not hit:
		return
	var point := Vector3(hit.position.x, 0, hit.position.z)
	if line:
		point = line[-1].move_toward(point, longest_wall - line_length)
		if line[-1].distance_to(point) < 0.3:
			return
		line_length += line[-1].distance_to(point)
	line.append(point)


## Raises a wall along the line. Just a tap draws no line, and so no wall.
func finish_wall() -> void:
	if line.size() > 1:
		var wall: Barrier = BARRIER.instantiate()
		player.add_sibling(wall)
		wall.raise_wall(line)
	drawing = false
	line.clear()
	line_length = 0.0

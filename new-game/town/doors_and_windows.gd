class_name DoorsAndWindows
extends StaticBody3D
## The doors and windows of one finished building. They open and close on their
## hinges, and block the way while shut.
##
## The model lists them in its "openings" note. Their wood and glass are drawn
## as a few whole meshes, and the shaders turn each part, so a house full of
## windows costs the tablet no more than one.

const NAMES := {"door": "Door", "window": "Window", "gate": "Gate", "shelf": "Bookcase"}
## Seconds to swing right open.
const SWING := {"door": 0.7, "window": 0.5, "gate": 2.4, "shelf": 1.4}
const REACH := 2.2
const THICK := 0.08

static var all: Array[DoorsAndWindows] = []


## One leaf of a door, or one casement.
class Leaf:
	var kind: String
	var title: String
	## Leaves with the same number, such as double doors, move together.
	var group: int
	var hinge: Vector3
	## From the hinge to the far edge, when shut.
	var across: Vector3
	var tall: float
	var turn: float
	var is_open: bool
	## 0 is shut, 1 is open.
	var swung: float
	var blocker := CollisionShape3D.new()
	var box := BoxShape3D.new()

	func edge() -> Vector3:
		return across.rotated(Vector3.UP, turn * swung)


var leaves: Array[Leaf] = []
var _materials: Array[ShaderMaterial] = []
## Whoever last used one, so that it doesn't shut on them.
var _player: Player


## Gives every building in a finished model its working doors and windows.
static func fit(model: Node3D) -> void:
	for building: Node3D in model.find_children("*", "Node3D", true, false):
		var notes: Dictionary = building.get_meta("extras", {})
		if notes.has("openings"):
			var made := DoorsAndWindows.new()
			made._read(notes.openings)
			made._dress(building)
			building.add_child(made)


## What the crosshair is on, as {body, leaf, name, action}, or empty.
static func pick(aim: Aim) -> Dictionary:
	var best := {}
	var least := Aim.CONE
	for body in all:
		for leaf in body.leaves:
			var at := body.global_transform * leaf.hinge
			if aim.away(at) > REACH + leaf.across.length():
				continue
			# An open one answers to its leaf and to the gap it leaves.
			for across: Vector3 in ([leaf.across, leaf.edge()] if leaf.is_open else [leaf.across]):
				var spot := body._nearest(leaf, across, aim)
				var off := (spot - aim.eye).angle_to(aim.way)
				if off < least and aim.away(spot) < REACH and absf(spot.y - aim.feet.y - 1.2) < 1.4 and body._is_clear(spot, aim):
					least = off
					best = {"body": body, "leaf": leaf, "name": leaf.title, "action": "Close" if leaf.is_open else "Open"}
	return best


func _init() -> void:
	collision_layer = Matter.GROUND
	collision_mask = 0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	set_physics_process(false)
	_show_turns()


## Opens or shuts a leaf and any that move with it. False if the detective is in
## the way.
func use(leaf: Leaf, player: Player) -> bool:
	_player = player
	var pair := leaves.filter(func(other: Leaf) -> bool: return other.group == leaf.group)
	var opening := not leaf.is_open
	if not opening and pair.any(_is_in_the_way):
		return false
	for one: Leaf in pair:
		one.is_open = opening
	set_physics_process(true)
	return true


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var moving := false
	for leaf in leaves:
		var goal := 1.0 if leaf.is_open else 0.0
		if leaf.swung == goal:
			continue
		moving = true
		leaf.swung = move_toward(leaf.swung, goal, delta / SWING[leaf.kind])
		if leaf.swung == 0.0 and _is_in_the_way(leaf):
			# They stepped into the doorway while it was closing.
			leaf.swung = 0.05
			for other in leaves:
				if other.group == leaf.group:
					other.is_open = true
		_block(leaf)
	_show_turns()
	if not moving:
		set_physics_process(false)
		Matter.current.water.recheck()


# --- Setting up --------------------------------------------------------------------

func _read(notes: Array) -> void:
	for note: Dictionary in notes:
		var leaf := Leaf.new()
		leaf.kind = note.kind
		leaf.title = note.get("name", NAMES[note.kind])
		leaf.group = int(note.group)
		leaf.hinge = Vector3(note.hinge[0], note.hinge[1], note.hinge[2])
		leaf.across = Vector3(note.to[0], 0, note.to[1])
		leaf.tall = note.tall
		leaf.turn = note.turn
		leaf.is_open = note.open
		leaf.swung = 1.0 if leaf.is_open else 0.0
		leaf.box.size = Vector3(leaf.across.length(), leaf.tall, THICK)
		leaf.blocker.transform = Transform3D(Basis(Vector3.UP, atan2(-leaf.across.z, leaf.across.x)), leaf.hinge + leaf.across / 2.0 + Vector3.UP * leaf.tall / 2.0)
		_block(leaf)
		add_child(leaf.blocker)
		leaves.append(leaf)


## Swaps the materials of the parts that turn for ones that can turn them.
func _dress(building: Node3D) -> void:
	for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var is_glass := String(part.name).ends_with("_glass")
		if not is_glass and not String(part.name).contains("_leaves"):
			continue
		# An open door reaches outside the box its mesh was measured in.
		part.extra_cull_margin = 2.0
		if is_glass:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in part.mesh.get_surface_count():
			var before := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var after := ShaderMaterial.new()
			after.shader = preload("res://town/glass.gdshader") if is_glass else preload("res://town/leaves.gdshader")
			after.set_shader_parameter("picture", before.albedo_texture)
			part.set_surface_override_material(surface, after)
			_materials.append(after)


func _show_turns() -> void:
	var hinges := PackedVector4Array()
	hinges.resize(96)
	for n in leaves.size():
		var leaf := leaves[n]
		var turn := leaf.turn * smoothstep(0.0, 1.0, leaf.swung)
		hinges[n] = Vector4(leaf.hinge.x, leaf.hinge.z, sin(turn), cos(turn))
	for material in _materials:
		material.set_shader_parameter("hinges", hinges)


## A leaf blocks the way only when it is shut. The shape is taken out rather than
## disabled, because a spell that opens the wall disables shapes for itself.
func _block(leaf: Leaf) -> void:
	leaf.blocker.shape = leaf.box if leaf.swung == 0.0 else null


# --- Aiming ------------------------------------------------------------------------

## The spot on a leaf that is closest to the crosshair, if it reached this way
## from its hinge.
func _nearest(leaf: Leaf, reaching: Vector3, aim: Aim) -> Vector3:
	var hinge := global_transform * leaf.hinge
	var across := global_basis * reaching
	var length := across.length()
	var flat := across / length
	var plane := Plane(flat.cross(Vector3.UP), hinge)
	var hit: Variant = plane.intersects_ray(aim.eye, aim.way)
	# Looking along it, or past it: take its middle.
	var from: Vector3 = (hit as Vector3) - hinge if hit != null else across / 2.0 + Vector3.UP * leaf.tall / 2.0
	return hinge + flat * clampf(from.dot(flat), 0.05, length - 0.05) + Vector3.UP * clampf(from.y, 0.05, leaf.tall - 0.05)


## True if the detective's chest or eyes have a clear way to it.
func _is_clear(spot: Vector3, aim: Aim) -> bool:
	for height: float in [1.2, 1.6]:
		var hit := Matter.current.ray(aim.feet + Vector3.UP * height, spot, Matter.GROUND)
		if hit.is_empty() or hit.position.distance_to(spot) < 0.3:
			return true
	return false


## True if the detective would be hit by the leaf once it is shut.
func _is_in_the_way(leaf: Leaf) -> bool:
	if leaf.kind == "window":
		return false
	var from := _player.global_position - global_transform * leaf.hinge
	var across := global_basis * leaf.across
	if from.y < -1.7 or from.y > leaf.tall:
		return false
	from.y = 0.0
	return from.distance_to(across * clampf(from.dot(across) / across.length_squared(), 0.0, 1.0)) < 0.42

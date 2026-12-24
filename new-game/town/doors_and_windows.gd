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
## Seconds until somebody has put new glass in, if nobody is this near then, in metres.
const MENDED_IN := 600.0
const LOOKS_AGAIN := 60.0
const NOBODY_NEAR := 25.0
## The pieces of a pane come down this much below its middle.
const PIECES := 1.2

static var all: Array[DoorsAndWindows] = []


## One leaf of a door, or one casement.
class Leaf:
	var kind: String
	var title: String
	var tags: Array
	## Leaves with the same number, such as double doors, move together.
	var group: int
	var hinge: Vector3
	## From the hinge to the far edge, when shut.
	var across: Vector3
	var tall: float
	var turn: float
	## How far it slides when open. Zero for one on hinges.
	var slide: Vector3
	## The height of a level hinge, for shutters that lift or drop.
	var level: float
	var is_level: bool
	var is_open: bool
	## 0 is shut, 1 is open.
	var swung: float
	## Its glass is gone, and only its lead is left.
	var is_broken := false
	## What it belongs to.
	var building: DoorsAndWindows
	var blocker := CollisionShape3D.new()
	var box := BoxShape3D.new()

	func edge() -> Vector3:
		if is_level or slide != Vector3.ZERO:
			return across
		return across.rotated(Vector3.UP, turn * swung)


var leaves: Array[Leaf] = []
## Everyone who could reach one of them is inside this box.
var _around := AABB()
## Every window, open or shut, for the camera.
var _panes := _for_the_camera()
var _materials: Array[ShaderMaterial] = []
var _glass: Array[ShaderMaterial] = []
## Whoever last used one, so that it doesn't shut on them.
var _player: Player


## Gives every building in a finished model its working doors and windows.
static func fit(model: Node3D) -> void:
	for building: Node3D in model.find_children("*", "Node3D", true, false):
		var notes: Dictionary = building.get_meta("extras", {})
		if notes.has("openings"):
			var made := DoorsAndWindows.new()
			made._read(notes.openings, building.name)
			made._dress(building)
			building.add_child(made)


## What the crosshair is on, as {body, leaf, name, action}, or empty.
static func pick(aim: Aim) -> Dictionary:
	var best := {}
	var least := Aim.CONE
	for body in all:
		if not body._around.has_point(aim.feet):
			continue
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
					best = {"body": body, "leaf": leaf, "name": "Broken " + leaf.title.to_lower() if leaf.is_broken else leaf.title, "action": "Close" if leaf.is_open else "Open"}
	return best


## True if any of them could be this near.
func reaches(from: Vector3, far: float) -> bool:
	return _around.grow(far).has_point(from)


func _init() -> void:
	collision_layer = Matter.GROUND | Matter.PANES
	collision_mask = 0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	set_physics_process(false)
	_show_turns()
	_around = AABB(global_transform * leaves[0].hinge, Vector3.ZERO)
	for leaf in leaves:
		_around = _around.expand(global_transform * leaf.hinge).expand(global_transform * (leaf.hinge + leaf.across + Vector3.UP * leaf.tall))
	_around = _around.grow(REACH + 2.0)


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


## Every pane of glass within reach of a place, the nearest first.
static func panes_near(at: Vector3, reach: float) -> Array[Leaf]:
	var found: Array[Leaf] = []
	for those in all:
		if those.reaches(at, reach):
			found.append_array(those.leaves.filter(func(leaf: Leaf) -> bool:
				return not leaf.is_broken and those.middle_of(leaf).distance_to(at) < reach + leaf.tall / 2.0 and leaf.tags.has("glass")))
	found.sort_custom(func(one: Leaf, other: Leaf) -> bool:
		return one.building.middle_of(one).distance_squared_to(at) < other.building.middle_of(other).distance_squared_to(at))
	return found


## The glass flies out of it, towards this place. Somebody mends it, much later.
func break_pane(leaf: Leaf, towards: Vector3) -> void:
	if leaf.is_broken:
		return
	leaf.is_broken = true
	_show_broken()
	var out := global_basis * leaf.across.cross(Vector3.UP).normalized()
	var middle := global_transform * (leaf.hinge + leaf.edge() / 2.0 + Vector3.UP * leaf.tall / 2.0)
	Matter.current.add_child(Flecks.burst("shatters", middle + Vector3.DOWN * PIECES, clampf(leaf.tall, 0.75, 1.5), Vector3.UP, out if out.dot(towards - middle) > 0.0 else -out))
	_mend_later(leaf, MENDED_IN)


func _mend_later(leaf: Leaf, seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	var eye := get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_to(middle_of(leaf)) < NOBODY_NEAR:
		_mend_later(leaf, LOOKS_AGAIN)
		return
	leaf.is_broken = false
	_show_broken()


func _show_broken() -> void:
	var which := PackedFloat32Array()
	which.resize(96)
	for n in leaves.size():
		which[n] = float(leaves[n].is_broken)
	for glass in _glass:
		glass.set_shader_parameter("broken", which)


## The middle of a leaf when it is shut.
func middle_of(leaf: Leaf) -> Vector3:
	return global_transform * (leaf.hinge + leaf.across / 2.0 + Vector3.UP * leaf.tall / 2.0)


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
		if leaf.swung == (1.0 if leaf.is_open else 0.0):
			# Water runs through here now, or no longer does.
			var hinge := global_transform * leaf.hinge
			var room := AABB(hinge, Vector3.ZERO).expand(global_transform * (leaf.hinge + leaf.across))
			Matter.current.water.recheck.call_deferred(room.expand(global_transform * (leaf.hinge + leaf.edge())))
	_show_turns()
	if not moving:
		set_physics_process(false)


# --- Setting up --------------------------------------------------------------------

func _read(notes: Array, building: String) -> void:
	for note: Dictionary in notes:
		var leaf := Leaf.new()
		leaf.building = self
		leaf.kind = note.kind
		leaf.tags = BuildingTags.of_leaf(building, leaves.size(), leaf.kind)
		leaf.blocker.set_meta("tags", leaf.tags)
		leaf.title = note.get("name", NAMES[note.kind])
		leaf.group = int(note.group)
		leaf.hinge = Vector3(note.hinge[0], note.hinge[1], note.hinge[2])
		leaf.across = Vector3(note.to[0], 0, note.to[1])
		leaf.tall = note.tall
		leaf.turn = note.turn
		if note.has("slide"):
			leaf.slide = Vector3(note.slide[0], note.slide[1], note.slide[2])
		if note.has("level"):
			leaf.is_level = true
			leaf.level = note.level
		leaf.is_open = note.open
		leaf.swung = 1.0 if leaf.is_open else 0.0
		leaf.box.size = Vector3(leaf.across.length(), leaf.tall, THICK)
		leaf.blocker.transform = Transform3D(Basis(Vector3.UP, atan2(-leaf.across.z, leaf.across.x)), leaf.hinge + leaf.across / 2.0 + Vector3.UP * leaf.tall / 2.0)
		_block(leaf)
		add_child(leaf.blocker)
		leaves.append(leaf)
		if leaf.kind == "window":
			# The camera doesn't climb out of an open one.
			var pane := CollisionShape3D.new()
			pane.shape = leaf.box
			pane.transform = leaf.blocker.transform
			pane.set_meta("tags", leaf.tags)
			_panes.add_child(pane)
	add_child(_panes)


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
			_stop_the_camera(part)
		for surface in part.mesh.get_surface_count():
			var before := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var after := ShaderMaterial.new()
			after.shader = preload("res://town/glass.gdshader") if is_glass else preload("res://town/leaves.gdshader")
			after.set_shader_parameter("picture", before.albedo_texture)
			part.set_surface_override_material(surface, after)
			_materials.append(after)
			if is_glass:
				_glass.append(after)
		if not is_glass:
			InOne.cast_shadow(part, part.get_surface_override_material(0) as ShaderMaterial)


## Makes the panes that never open solid for the camera, from both sides.
func _stop_the_camera(glass: MeshInstance3D) -> void:
	var faces := PackedVector3Array()
	for surface in glass.mesh.get_surface_count():
		var arrays := glass.mesh.surface_get_arrays(surface)
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var which: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for n: int in arrays[Mesh.ARRAY_INDEX]:
			if which[n].x < 0.5:
				faces.append(corners[n])
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.set_meta("tags", ["glass"])
	var panes := _for_the_camera()
	panes.add_child(solid)
	glass.add_child(panes)


static func _for_the_camera() -> StaticBody3D:
	var panes := StaticBody3D.new()
	panes.name = "Panes"
	panes.collision_layer = Matter.PANES
	panes.collision_mask = 0
	return panes


func _show_turns() -> void:
	var hinges := PackedVector4Array()
	hinges.resize(96)
	var ways := PackedVector4Array()
	ways.resize(96)
	for n in leaves.size():
		var leaf := leaves[n]
		var share := smoothstep(0.0, 1.0, leaf.swung)
		var turn := leaf.turn * share
		hinges[n] = Vector4(leaf.hinge.x, leaf.hinge.z, sin(turn), cos(turn))
		if leaf.is_level:
			var along := leaf.across.normalized()
			ways[n] = Vector4(along.x, leaf.level, along.z, 2.0)
		elif leaf.slide != Vector3.ZERO:
			var gone := leaf.slide * share
			ways[n] = Vector4(gone.x, gone.y, gone.z, 1.0)
	for material in _materials:
		material.set_shader_parameter("hinges", hinges)
		material.set_shader_parameter("ways", ways)


## A leaf blocks the way only when it is shut.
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

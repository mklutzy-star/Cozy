extends SceneTree
## The real town for a test, and the hands of whoever plays in it. A test extends this, opens
## the town and says what has to be so with `check`.
##
## The town writes into the book, as playing does, so give a test a home of its own: set
## XDG_DATA_HOME to an empty folder first.

const MEADOW := Vector2(326, -126)
## The edge of the quay, and the beach by the boat yard.
const QUAY := Vector3(252, 2.35, 104)
const BEACH := Vector2(156, 136)

var _bad := 0
var _checks := 0

var _town: Node3D
var _player: Player
var _hud: Hud
var _pages: PageCaster
var _island: Island


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("   %s  %s" % ["ok    " if ok else "FAILED", what])


# --- The hands of whoever plays ------------------------------------------------------------

func _open_town() -> void:
	_town = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_town)
	_player = _town.get_node("Player")
	_hud = _town.get_node("Hud")
	_pages = _town.get_node("PageCaster")
	_island = _town.get_node("Island")
	await _wait(1.0)


## Stands them on the ground there, or at that height, with their back to the camera.
func _stand(at: Vector2, turn := 0.0, high := INF) -> void:
	_player.global_position = _ground(at) + Vector3.UP * 0.05
	if high < INF:
		_player.global_position.y = high
	_player.velocity = Vector3.ZERO
	_player.model.rotation.y = turn
	_turn_camera(turn, -0.2)
	_player.reset_physics_interpolation()
	await _wait(0.5)


func _turn_camera(turn: float, tilt: float) -> void:
	(_player.arm().get_parent() as Node3D).rotation.y = turn
	_player.arm().rotation = Vector3(tilt, 0, 0)


## Points the crosshair at a place.
func _look_at(at: Vector3) -> void:
	for n in 40:
		var camera := _player.camera()
		var is_now := -camera.global_basis.z
		var wants := (at - camera.get_camera_transform().origin).normalized()
		var arm := _player.arm()
		_turn_camera((arm.get_parent() as Node3D).rotation.y + angle_difference(atan2(-is_now.x, -is_now.z), atan2(-wants.x, -wants.z)), arm.rotation.x + asin(wants.y) - asin(is_now.y))
		await physics_frame


## Casts a line with the Cast button, at a place or at nothing in particular. Cast is held
## for so many seconds: a thrown line is aimed for that long, and the others go at once.
func _cast(marks: String, at := Vector3.INF, hold := 0.3) -> void:
	var page := BookPages.made_of(_marks(marks))
	_pages.put_in_reach(page)
	await physics_frame
	await physics_frame
	if at.is_finite():
		await _look_at(at)
	var button := _hud.act.get_global_rect().get_center()
	_touch(button, true)
	await _wait(0.1)
	if at.is_finite() and marks.begins_with("throw"):
		# Aiming moves the camera, so it has to be pointed again.
		await _look_at(at)
	await _wait(hold)
	_touch(button, false)
	# Until it has left the hand.
	await _wait(LineCast.GATHERS + SpellLine.BEAT * (page.read().beats.size() - 1) + 0.1)
	Inventory.current.lose(PageCaster.item_of(page))


func _marks(line: String) -> Array[String]:
	var marks: Array[String] = []
	marks.assign(line.split(" "))
	return marks


func _touch(at: Vector2, is_down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = is_down
	root.push_input(touch, true)


func _walk(way: Vector3, seconds: float, hard := 0.8) -> void:
	_turn_camera(atan2(-way.x, -way.z), -0.2)
	await physics_frame
	Input.action_press("walk_forward", hard)
	await _wait(seconds)
	Input.action_release("walk_forward")
	await _wait(0.15)


## Eighteen open places on the meadow, far enough apart that what is cast on one doesn't
## reach the next.
func _field(n: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(312 + (n % 6) * 12, -120 - (n / 6) * 10)


## Casts a line at the ground in front of them, on a place of its own, and gives back where.
func _mix(n: int, marks: String) -> Vector3:
	await _stand(_field(n))
	var at := _ground(_field(n) + Vector2(0, -2.3))
	await _cast(marks, at)
	return at


## Casts a line, and gives back what flew: {element, with} for each shot.
func _flown(marks: String, at: Vector3) -> Array[Dictionary]:
	var flown: Array[Dictionary] = []
	var watch := func(node: Node) -> void:
		if node is Flight:
			flown.append({element = (node as Flight).going.element, with = Array((node as Flight).with)})
	Matter.current.child_entered_tree.connect(watch)
	await _cast(marks, at)
	await _wait(0.2)
	Matter.current.child_entered_tree.disconnect(watch)
	return flown


## What the cloud over a place counts as, or "".
func _cloud_at(at: Vector3) -> String:
	var cloud := Cloud.over(at)
	return Cloud.IS[cloud.what] if cloud else ""


## The middle of a shut door somewhere in the town, and its leaf.
func _a_door() -> Dictionary:
	for those in DoorsAndWindows.all:
		for leaf in those.leaves:
			if leaf.kind == "door" and not leaf.is_open:
				return {at = those.global_transform * (leaf.hinge + leaf.across / 2.0 + Vector3.UP * leaf.tall / 2.0), leaf = leaf}
	return {}


## All the water that a test has brought: on the ground, in the air, and in the ground.
func _litres() -> float:
	var water := Matter.current.water
	return water.litres_on_ground() + water.litres_in_air() + water.soaked


## Twenty-four places round one, within half a metre.
func _round(at: Vector3) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for n in 24:
		places.append(at + Vector3(0.2 + 0.15 * (n % 3), 0, 0).rotated(Vector3.UP, TAU * n / 24.0))
	return places


func _hard_at(at: Vector3) -> int:
	return _round(at).filter(func(place: Vector3) -> bool: return Matter.current.water.is_frozen(place)).size()


## In how many of those places it is wet, or muddy.
func _wet_at(at: Vector3, muddy := false) -> int:
	return _round(at).filter(func(place: Vector3) -> bool: return Matter.current.water.is_mud(place) if muddy else Matter.current.water.depth_at(place) > Water.FILM).size()


## Litres that lie within two metres of a place.
func _litres_at(at: Vector3) -> float:
	var water := Matter.current.water
	var sum := 0.0
	var first := Vector2i((Vector2(at.x, at.z) / Water.SIDE).floor())
	for x in range(-14, 15):
		for z in range(-14, 15):
			var place := (Vector2(first + Vector2i(x, z)) + Vector2(0.5, 0.5)) * Water.SIDE
			sum += water.depth_at(_ground(place))
	return sum * Water.AREA * 1000.0


func _stop_all() -> void:
	for spell: LastingSpell in LastingSpell.all.duplicate():
		spell.stop()
	await _wait(1.0)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _island.height_at(at.x, at.y), at.y)


## A place on bare earth, as a ray finds it, for a fire that burns wherever the test wants it.
func _on_earth(at: Vector3) -> Dictionary:
	return {position = at, normal = Vector3.UP, tags = ["soil"]}


func _put(id: String, at: Vector3) -> Thing:
	var thing := Items.make(id)
	_town.add_child(thing)
	thing.global_position = at + Vector3.UP * 0.02
	thing.linear_velocity = Vector3.ZERO
	thing.reset_physics_interpolation()
	return thing


func _wait(seconds: float) -> void:
	for n in roundi(seconds * Engine.physics_ticks_per_second):
		await physics_frame


## Waits until something is so, for at most this long, and says whether it is.
func _until(is_so: Callable, seconds: float) -> bool:
	for n in roundi(seconds * Engine.physics_ticks_per_second):
		if is_so.call():
			return true
		await physics_frame
	return is_so.call()


# --- One place, without a cast -------------------------------------------------------------

func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return Matter.current.ray(from, to, Matter.GROUND | Matter.BIG | Matter.SMALL)


## The top of the first piece of furniture of this kind, as a ray finds it.
func _hit_on(model: String) -> Dictionary:
	var piece := _piece(model)
	var top := piece.place * (piece.box.get_center() + Vector3.UP * piece.box.size.y * 0.5)
	return _hit(top + Vector3.UP * 0.2, top + Vector3.DOWN * 0.8)


## The side of a tree, or of a boulder, of the island.
func _hit_on_island(is_tree: bool) -> Dictionary:
	var body := _island.get_node("ObstacleBody") as CollisionObject3D
	for owner_id in body.get_shape_owners():
		var shape := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if (shape.shape is CylinderShape3D) == is_tree:
			return _hit(shape.global_position + Vector3(0, 0, 3), shape.global_position)
	return {}


## The top of the first plain block of the town that is made of this.
func _hit_on_block(stuff: String) -> Dictionary:
	for shape in _town.find_child("TownBody", true, false).get_children():
		if shape.get_meta("tags", []) == [stuff]:
			var at := (shape as Node3D).global_position
			return _hit(at + Vector3.UP * 40.0, at)
	return {}


func _piece(model: String) -> Furnishings.Piece:
	for body in Furnishings.all:
		for piece in body.pieces:
			if piece.model == model:
				return piece
	return null


func _light(model: String) -> void:
	Matter.current.heated.emit(_piece(model).wick())


func _spot(hit: Dictionary) -> Acts.Spot:
	var spot := Acts.Spot.new()
	spot.world = _town
	spot.caster = _player
	spot.way = Vector3(0, -1, -3)
	return spot.put(hit)


## Sends an element to a place, and gives back the name of what it makes with what is there
## a second later. "" if it works alone.
func _makes(element: String, hit: Dictionary) -> String:
	var line := Acts.land(element, _spot(hit))
	await _wait(1.0)
	return line.get("name", "")


## The same for the place on the ground that is under this one, without the second.
func _lands(element: String, at: Vector3) -> String:
	return Acts.land(element, _spot(_hit(at + Vector3.UP * 1.5, at + Vector3.DOWN * 1.5))).get("name", "")


func _nodes_of(kind: Script) -> Array[Node]:
	return _town.get_children().filter(func(node: Node) -> bool: return is_instance_of(node, kind))


## Takes away whatever spells have left, for the next one.
func _tidy() -> void:
	for spell: LastingSpell in LastingSpell.all.duplicate():
		spell.stop()
	for blaze: Blaze in Matter.current.blazes.duplicate():
		blaze.queue_free()
	for mound: Mound in Mound.all.duplicate():
		Mound.all.erase(mound)
		mound.queue_free()
	for cloud: Cloud in Cloud.all.duplicate():
		cloud.queue_free()
	for node in _town.get_children():
		if node is Growth or node is Mushrooms or node is Shrub or node is Cover:
			node.queue_free()
	Matter.current.water.drink(Vector3.ZERO, 100000.0, 100000.0)
	await _wait(1.0)

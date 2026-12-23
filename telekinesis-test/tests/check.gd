extends SceneTree
## Plays the game with made-up touches and checks that every control and power works. Run it with:
## godot --headless --fixed-fps 60 --path . -s tests/check.gd
## Add names of tests after -- to run only those.

const TESTS: Array[String] = ["button", "arrow", "select", "drag", "suspend", "pull_apart", "grab_many", "crumple", "return_all",
		"fly", "orbits", "place", "catch", "orbit_throws", "throw", "walls", "shields"]
const LEFT := Vector2(170, 550) # where the left thumb lands

var player: Node3D
var mind: Node3D
var failed := 0


func _initialize() -> void:
	root.size = Vector2i(1280, 800) # like a tablet
	_run()


func _run() -> void:
	var names := OS.get_cmdline_user_args()
	for test in names if names else PackedStringArray(TESTS):
		change_scene_to_file("res://main.tscn")
		await _wait(0.5)
		player = current_scene.get_node("Player")
		mind = player.get_node("Telekinesis")
		print(test)
		await call("_test_" + test)
	print("%d checks failed" % failed)
	quit(mini(failed, 1))


func _ok(what: String, good: bool) -> void:
	print("  ", "ok    " if good else "FAILED ", what)
	failed += int(not good)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _press(finger: int, at: Vector2, down := true) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)


func _slide(finger: int, from: Vector2, to: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = finger
	drag.position = to
	drag.relative = to - from
	root.push_input(drag, true)


func _tap(at: Vector2) -> void:
	_press(0, at)
	_press(0, at, false)


func _tap_button() -> void:
	_tap(player.button())


## Where a power is on the wheel, or the arrow.
func _slice(i: int) -> Vector2:
	return player.button() + Vector2.UP.rotated((i - 3) * TAU / 8.0) * 130.0


## Holds the button, slides on to a power (over the arrow when it is on the next page) and lets go.
func _power(power: int, seconds := 0.0) -> void:
	_press(5, player.button())
	var pages: Array = mind.pages()
	var i: int = pages[0].find(power)
	if i < 0:
		_slide(5, player.button(), _slice(player.ARROW))
		i = pages[1].find(power)
	_slide(5, player.button(), _slice(i))
	if seconds:
		await _wait(seconds)
	_press(5, _slice(i), false)


func _thing(path: String) -> Node3D:
	return current_scene.get_node(path)


func _items() -> Array:
	return get_nodes_in_group("items")


## Turns the view until the crosshair is on a point.
func _look(at: Vector3) -> void:
	for i in 40:
		var off: Vector2 = player.camera.unproject_position(at) - mind.crosshair()
		if player.camera.is_position_behind(at):
			off = Vector2(400, 0)
		_press(6, Vector2(900, 150))
		_slide(6, Vector2.ZERO, off.limit_length(400.0) * 0.3)
		_press(6, Vector2(900, 150), false)
		await physics_frame
	await _wait(0.1)


func _take(path: String) -> RigidBody3D:
	await _look(_thing(path).global_position)
	_tap_button()
	await _wait(1.0)
	return _thing(path)


func _walk(way: Vector2, seconds: float) -> void:
	_press(2, LEFT)
	_slide(2, LEFT, LEFT + way * 90.0)
	await _wait(seconds)
	_press(2, LEFT + way * 90.0, false)


func _lit(thing: Node3D) -> Material:
	return thing.find_children("*", "MeshInstance3D", true, false)[0].material_overlay


func _barrier_on(thing: Node3D) -> bool:
	return get_nodes_in_group("barriers").any(func(barrier): return barrier.around == thing)


func _test_button() -> void:
	var crate := _thing("CrateC")
	await _look(crate.global_position)
	_ok("the button says Select", mind.tap_label() == "Select")
	_tap_button()
	_ok("a tap selects, and it says Deselect", mind.field and mind.field.items == [crate] and mind.tap_label() == "Deselect")
	_ok("a tap doesn't open the wheel", not player.wheel_open)
	_press(0, player.button())
	await _wait(0.3)
	_ok("holding it does", player.wheel_open)
	_press(0, player.button(), false)
	_ok("letting go in the middle does nothing but close it", mind.field and mind.field.items == [crate] and not player.wheel_open)
	for way in [Vector2.RIGHT, Vector2(1, 1).normalized()]:
		_press(0, player.button())
		_slide(0, player.button(), player.button() + way * 130.0)
		_ok("there is nothing under the palm", player.pick == -1)
		_press(0, player.button() + way * 130.0, false)
	_tap_button()
	_ok("a tap deselects", not mind.field)
	_power(mind.SHIELD_ME)
	_ok("a quick flick uses a power without the wheel", _barrier_on(player) and not player.wheel_open)
	_press(0, player.button())
	_slide(0, player.button(), _slice(0))
	await _wait(0.1)
	_ok("what can't be used now is faint", not mind.can(mind.RETURN_ALL) or crate.global_position.distance_to(crate.home.origin) > 0.05)
	_press(0, player.button(), false)
	_walk(Vector2.UP, 0.5)
	_ok("the stick is under the thumb", player.stick_at == LEFT and player.stick.y < -0.9)
	await _wait(0.6)
	_ok("and gone when it lifts", player.jobs.is_empty() and player.stick == Vector2.ZERO)


func _test_arrow() -> void:
	_press(0, player.button())
	_slide(0, player.button(), _slice(player.ARROW))
	_ok("no arrow while nothing is selected", mind.pages().size() == 1 and player.pick == -1)
	_press(0, _slice(player.ARROW), false)
	await _take("CrateC")
	_press(0, player.button())
	await _wait(0.3)
	_ok("the wheel opens on what fits the item", mind.THROW in player.shown() and mind.PULL_APART in player.shown())
	_slide(0, player.button(), _slice(player.ARROW))
	_slide(0, player.button(), _slice(player.ARROW) + Vector2(5, 5))
	_ok("sliding on to the arrow turns the page once", player.page == 1 and mind.SHIELD_ME in player.shown())
	_slide(0, player.button(), _slice(0))
	_slide(0, player.button(), _slice(player.ARROW))
	_ok("coming back to it turns it back", player.page == 0)
	_slide(0, player.button(), player.button())
	_slide(0, player.button(), _slice(player.ARROW))
	_press(0, _slice(player.ARROW), false)
	await _wait(0.5)
	_ok("letting go on it leaves the wheel open", player.wheel_open and player.page == 1)
	_tap(_slice(4))
	_ok("then a tap picks a power", _barrier_on(player) and not player.wheel_open and mind.field)
	_press(0, player.button())
	_ok("the next time it is on the first page again", player.page == 0)
	_slide(0, player.button(), _slice(player.ARROW))
	_press(0, _slice(player.ARROW), false)
	_ok("a flick on to the arrow opens the next page too", player.wheel_open and player.page == 1)
	_tap_button()
	_ok("a tap in the middle closes it", not player.wheel_open and mind.field)
	_press(0, player.button())
	_slide(0, player.button(), _slice(player.ARROW))
	_press(0, _slice(player.ARROW), false)
	_press(2, LEFT)
	_slide(2, LEFT, LEFT + Vector2(0, -80))
	_ok("a touch elsewhere closes it and does its own thing", not player.wheel_open and player.stick.y < -0.5)
	_press(2, LEFT, false)
	_press(0, player.button())
	_slide(0, player.button(), _slice(0))
	mind.deselect()
	await _wait(0.1)
	_press(0, _slice(0), false)
	_ok("nothing happens when the page changes under the thumb", not _thing("CrateC").freeze and not mind.field)


func _test_select() -> void:
	for path in ["CrateC", "Ball", "Barrel", "Plank", "Book", "Cup", "Chair"]:
		var item: RigidBody3D = _thing(path)
		var low := item.global_position.y
		await _look(item.global_position)
		_ok("crosshair is on the %s and it is lit" % path, mind.aimed == item and _lit(item) == mind.aimed_look)
		_tap_button()
		await _wait(1.5)
		_ok("Select lifts it and lights it more", mind.field and mind.field.items == [item] and _lit(item) == mind.selected_look and item.global_position.y > low + 0.2)
		_tap_button()
		await _wait(1.5)
		_ok("Deselect drops it", not mind.field and item.gravity_scale == 1.0 and item.linear_velocity.length() < 1.0 and _lit(item) != mind.selected_look)
		player.global_position = Vector3(0, 0, 2)
	await _look(_thing("Dummy").global_position)
	_ok("the dummy is aimed at but can't be selected", mind.aimed == _thing("Dummy"))
	await _look(_thing("Dummy").global_position + Vector3(0.6, 0, 0))
	_ok("also when the crosshair is just beside it", mind.aimed == _thing("Dummy"))
	_tap_button()
	_ok("... even when Select is pressed", not mind.field)
	var gone := Node3D.new()
	mind.aimed = gone
	gone.free()
	_ok("nothing is aimed at when it is gone", mind.aimed == null)


func _test_drag() -> void:
	var ball: RigidBody3D = _thing("Ball")
	var from: Vector2 = player.camera.unproject_position(ball.global_position)
	var turned: float = player.pivot.rotation.y
	_press(0, from)
	_slide(0, from, from + Vector2(80, 0))
	_press(0, from + Vector2(80, 0), false)
	_ok("a drag that starts on an item only looks around", not mind.field and player.pivot.rotation.y < turned - 0.2)
	await _wait(0.2)
	from = player.camera.unproject_position(ball.global_position)
	_tap(from)
	await _wait(1.0)
	_ok("a tap selects it", mind.field and mind.field.items == [ball] and ball.global_position.y > 0.6)
	var before := ball.global_position
	from = player.camera.unproject_position(before)
	_press(0, from)
	await _wait(0.5)
	_ok("a finger on it doesn't move it", before.distance_to(ball.global_position) < 0.3)
	_slide(0, from, from + Vector2(-150, -100))
	await _wait(1.0)
	_ok("dragging it does", ball.global_position.x < before.x - 0.8 and ball.global_position.y > before.y + 0.5)
	_press(0, from + Vector2(-150, -100), false)
	await _wait(1.0)
	_ok("and it stays there when the finger lifts", mind.field and ball.global_position.x < before.x - 0.8)
	var depth: float = mind.depth
	turned = player.pivot.rotation.y
	_press(0, Vector2(800, 550))
	_press(1, Vector2(900, 250))
	for i in 10:
		_slide(0, Vector2(800, 550 - i * 10), Vector2(800, 540 - i * 10))
		_slide(1, Vector2(900, 250 + i * 10), Vector2(900, 260 + i * 10))
	await _wait(0.5)
	_ok("pinching pushes it away", mind.depth > depth * 1.8 and player.pivot.rotation.y == turned)
	depth = mind.depth
	_slide(1, Vector2(900, 350), Vector2(900, 200))
	await _wait(0.5)
	_ok("spreading brings it nearer", mind.depth < depth * 0.8)
	_press(1, Vector2(900, 200), false)
	_slide(0, Vector2(800, 450), Vector2(850, 450))
	_ok("the finger that is left looks around", player.pivot.rotation.y < turned - 0.2)
	_press(0, Vector2(850, 450), false)
	await _wait(1.0)
	from = player.camera.unproject_position(ball.global_position)
	_press(0, from)
	_slide(0, from, from + Vector2(500, 0))
	await _wait(0.1)
	_press(0, from + Vector2(500, 0), false)
	_ok("a flick throws it", not mind.field and ball.linear_velocity.length() > 7.0)


func _test_suspend() -> void:
	var crate := await _take("CrateC")
	_power(mind.SUSPEND)
	await _wait(0.2)
	var hung := crate.global_position
	_ok("Suspend deselects it", not mind.field and _lit(crate) != mind.selected_look)
	var ball := await _take("Ball")
	await _wait(1.0)
	_ok("another item can be selected", mind.field and mind.field.items == [ball])
	_ok("the first one still hangs there", crate.global_position.distance_to(hung) < 0.4 and get_nodes_in_group("fields").size() == 2)
	_tap_button()
	await _take("CrateC")
	_ok("it can be taken back, field and all", mind.field and mind.field.items == [crate] and get_nodes_in_group("fields").size() == 1)
	_tap_button()
	await _wait(1.5)
	_ok("and dropped", crate.global_position.y < hung.y - 0.4)


func _test_pull_apart() -> void:
	for path in ["Chair", "CrateC", "Barrel", "Plank", "Book", "Ball", "Cup"]:
		var parts := _thing(path).get_child_count()
		var items := _items().size()
		var item := await _take(path)
		var mass := item.mass
		var shape := item.get_children().map(func(part): return part.transform)
		_power(mind.PULL_APART)
		await _wait(2.0)
		var pieces: Array = mind.field.items.duplicate()
		_ok("the %s comes apart into %d floating pieces" % [path, parts], pieces.size() == parts and _items().size() == items + parts - 1
				and pieces.all(func(piece): return piece.global_position.y > 0.5))
		_tap_button()
		await _wait(1.5)
		_ok("Deselect drops them all", pieces.all(func(piece): return piece.linear_velocity.length() < 2.0 and piece.gravity_scale == 1.0))
		await _look(pieces[0].global_position)
		var one: Node3D = mind.aimed
		_tap_button()
		await _wait(0.5)
		_ok("one piece can be selected", mind.field and mind.field.items == [one] and one in pieces and not mind.PULL_APART in mind.pages()[0])
		_power(mind.REBUILD)
		_ok("Rebuild calls the others and makes the %s whole" % path, mind.field.items == [item] and _items().size() == items and item.mass == mass
				and item.get_children().map(func(part): return part.transform) == shape)
		await _wait(1.0)
		_ok("which looks right too", item.parts().all(func(part): return part.get_node("Mesh").transform.is_equal_approx(Transform3D.IDENTITY)))
		_tap_button()
		await _wait(1.0)


func _test_grab_many() -> void:
	await _look(Vector3(-1.1, 0.8, -3.5))
	_power(mind.GRAB_MANY)
	var few: int = mind.field.items.size()
	_ok("a flick grabs what is close to the crosshair (%d)" % few, few in range(1, 4))
	_tap_button()
	await _wait(1.0)
	await _power(mind.GRAB_MANY, 0.7)
	_ok("holding it longer grabs more (%d)" % mind.field.items.size(), mind.field.items.size() > few)
	_tap_button()
	await _wait(1.0)
	await _look(Vector3(0.5, 1.0, -4.0))
	await _power(mind.GRAB_MANY, 2.0)
	var all: Array = mind.field.items.duplicate()
	_ok("the widest circle grabs nearly everything (%d of 9)" % all.size(), all.size() >= 7)
	await _wait(2.0)
	_ok("they float", all.all(func(item): return item.global_position.y > 0.5))
	var close := 0
	for i in all.size():
		for j in i:
			close += int(mind.field.places[i].distance_to(mind.field.places[j]) < (all[i].size + all[j].size) * 0.6)
	_ok("side by side", close == 0)
	_ok("together, not all over the place (%.1f m)" % mind.field.radius(), mind.field.radius() < 2.8)
	_power(mind.SUSPEND)
	var ball: RigidBody3D = _thing("Ball")
	mind.select(ball, mind.crosshair())
	_tap_button()
	await _wait(1.0)


func _test_crumple() -> void:
	await _look(Vector3(-1.1, 0.6, -3.5))
	await _power(mind.GRAB_MANY, 0.4)
	var crates: Array = mind.field.items.duplicate()
	var mass := 0.0
	var parts := 0
	for item in crates:
		mass += item.mass
		parts += item.parts().size()
	var items := _items().size()
	await _wait(1.0)
	_power(mind.CRUMPLE)
	var ball: RigidBody3D = mind.field.items[0]
	_ok("Crumple makes one ball of %d items" % crates.size(), crates.size() > 1 and mind.field.items.size() == 1 and _items().size() == items - crates.size() + 1)
	_ok("with all their parts and weight", ball.parts().size() == parts and is_equal_approx(ball.mass, mass))
	_ok("tight (%.2f m)" % ball.size, ball.size < 0.75)
	await _wait(1.0)
	var dummy := _thing("Dummy")
	await _look(dummy.global_position)
	await _wait(1.0)
	_power(mind.THROW)
	var rocked := 0.0
	for i in 150:
		await physics_frame
		rocked = maxf(rocked, dummy.lean.length())
	_ok("it can be thrown (%.2f)" % rocked, rocked > 0.1 and is_instance_valid(ball))
	await _wait(1.5)
	await _look(ball.global_position)
	_tap_button()
	await _wait(0.5)
	_ok("and selected again", mind.field and mind.field.items == [ball])
	_power(mind.PULL_APART)
	await _wait(2.0)
	_ok("Pull apart gives all the parts", mind.field.items.size() == parts)
	_power(mind.REBUILD)
	await _wait(1.0)
	_ok("Rebuild gives the items back", mind.field.items.size() == crates.size() and mind.field.items.all(func(item): return item in crates) and _items().size() == items)


func _test_return_all() -> void:
	await _wait(1.0)
	_ok("nothing to return at the start", not mind.can(mind.RETURN_ALL))
	var count := _items().size()
	await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(0.5)
	_tap_button()
	await _take("Barrel")
	_power(mind.SUSPEND)
	await _take("Ball")
	await _look(Vector3(-6, 2, -6))
	_power(mind.THROW)
	await _take("Plank")
	_power(mind.ORBIT)
	await _look(Vector3(-1.1, 0.8, -3.5))
	await _power(mind.GRAB_MANY, 0.3)
	await _wait(0.2)
	_power(mind.CRUMPLE) # while they are moving: they mustn't remember that when they are home
	await _wait(0.5)
	_power(mind.RETURN_ALL)
	await _wait(0.6)
	_ok("nothing can be selected on its way home", not mind.field and mind.circled().is_empty())
	await _wait(1.5)
	var away: Array = mind.wholes.filter(func(whole): return not whole.is_inside_tree() or whole.global_position.distance_to(whole.home.origin) > 0.05)
	_ok("everything is whole and back in its place", away.is_empty() and _items().size() == count and not mind.can(mind.RETURN_ALL))
	_ok("and nothing holds it any more", get_nodes_in_group("fields").is_empty() and mind.wholes.all(func(whole): return not whole.holder and not whole.freeze and whole.gravity_scale == 1.0))
	await _take("CrateC")
	_ok("it can all be used again", mind.field and mind.field.items == [_thing("CrateC")])


func _test_fly() -> void:
	_tap(LEFT)
	await _wait(0.6)
	_tap(LEFT)
	_ok("two slow taps on the left do nothing", not player.flying)
	await _wait(0.6)
	_tap(LEFT)
	_tap(LEFT)
	await _wait(1.0)
	var high: float = player.global_position.y
	_ok("a double-tap takes off (%.1f m)" % high, player.flying and high > 0.6)
	await _walk(Vector2.UP, 1.0)
	_ok("level ahead at the start", absf(player.global_position.y - high) < 0.1 and player.global_position.z < -1.0)
	player.global_position = Vector3(0, high, 2)
	_press(6, Vector2(900, 150))
	_slide(6, Vector2(900, 400), Vector2(900, 300))
	_press(6, Vector2(900, 300), false)
	await _walk(Vector2.UP, 1.0)
	_ok("looking up and going ahead climbs", player.global_position.y > high + 1.5)
	await _walk(Vector2.UP, 6.0)
	_ok("but not out of the room", player.global_position.y < player.highest + 1.0)
	_tap(LEFT)
	_tap(LEFT)
	await _wait(4.0)
	_ok("another double-tap lands", not player.flying and player.global_position.y < 0.1)
	await _walk(Vector2.DOWN, 0.5)
	_ok("and walking works again", player.global_position.y < 0.1)


## How far each item is from the line of its orbit, at most.
func _off(orbit: Node3D) -> float:
	var off := 0.0
	for item in orbit.items:
		var out: Vector3 = item.global_position - orbit.target
		off = maxf(off, absf(Vector2(out.x, out.z).length() - orbit.ring))
	return off


func _point_on(orbit: Node3D, angle: float) -> Vector2:
	return player.camera.unproject_position(orbit.target + Vector3.BACK.rotated(Vector3.UP, angle) * orbit.ring)


func _test_orbits() -> void:
	player.global_position = Vector3(6, 0, 6) # away from loose things
	var chair := await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(0.5)
	_power(mind.ORBIT)
	_ok("Orbit deselects", not mind.field and mind.pages().size() == 1)
	await _wait(3.0)
	var first: Node3D = mind.orbits()[0]
	_ok("all pieces circle the player (%.2f m off)" % _off(first), first.items.size() == 6 and first.around == player and _off(first) < 0.3)
	var turns := 0.0
	var before: Vector3 = first.items[0].global_position - player.global_position
	for i in 60:
		await physics_frame
		var now: Vector3 = first.items[0].global_position - player.global_position
		turns += before.signed_angle_to(now, Vector3.UP)
		before = now
	_ok("they go round (%.1f in a second)" % turns, absf(turns - first.spin) < 0.3)
	_walk(Vector2.LEFT, 1.2)
	await _wait(1.0)
	_ok("and come along when the player walks (%.2f m off)" % _off(first), _off(first) < 0.5)
	await _wait(0.5)
	await _take("CrateC")
	_power(mind.ORBIT)
	await _wait(2.5)
	var second: Node3D = mind.orbits().filter(func(orbit): return orbit != first)[0]
	_ok("a second orbit is higher and wider", second.target.y > first.target.y + 1.0 and second.ring > first.ring and second.items.size() == 1)
	await _look(first.items[0].global_position)
	_ok("the crosshair passes what circles", mind.aimed == null or mind.aimed.holder == null)
	await _look(Vector3(0, 0.5, -9))
	_tap(_point_on(first, 0.0))
	await _wait(0.1)
	_ok("a tap on its line selects it", mind.field == first and first.marked and mind.tap_label() == "Throw\none" and _lit(first.items[0]) == mind.selected_look)
	_ok("and only then the wheel is the one of an orbit", mind.ALL_AT_ONCE in mind.pages()[0])
	var item: Node3D = second.items[0]
	while not player.get_viewport().get_visible_rect().grow(-60).has_point(player.camera.unproject_position(item.global_position)) or player.camera.is_position_behind(item.global_position):
		await physics_frame
	_tap(player.camera.unproject_position(item.global_position))
	_ok("a tap on an item in another selects that one", mind.field == second)
	_tap(player.camera.unproject_position(item.global_position))
	await _wait(0.1)
	_ok("another tap deselects it, and it keeps circling", not mind.field and second.orbiting and not second.marked)
	_tap(_point_on(first, 0.0))
	_power(mind.STOP_ORBIT)
	await _wait(2.0)
	_ok("Stop orbit takes them in hand", mind.field == first and not first.orbiting and first.items.size() == 6 and mind.CRUMPLE in mind.pages()[0])
	_ok("outside the other orbit", first.items.all(func(piece): return piece.global_position.distance_to(player.global_position) > second.ring))
	_power(mind.REBUILD)
	await _wait(0.5)
	_ok("from there they can be rebuilt", mind.field.items == [chair])
	_tap_button()
	for path in ["Barrel", "CrateA", "CrateB", "Plank", "Book", "Cup", "Chair"]:
		mind.select(_thing(path), mind.crosshair())
		_power(mind.ORBIT)
	await _wait(3.0)
	var rings: Array = mind.orbits()
	var alike := 0
	for i in rings.size():
		for j in i:
			alike += int(Vector2(rings[i].ring - rings[j].ring, rings[i].target.y - rings[j].target.y).length() < 1.0)
	_ok("%d orbits can be told apart, and nothing is lost" % rings.size(), rings.size() == 8 and alike == 0 and rings.all(func(orbit): return orbit.items.size() == 1 and _off(orbit) < 0.3))


func _test_place() -> void:
	player.global_position = Vector3(6, 0, 6)
	await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(0.5)
	_power(mind.ORBIT)
	await _wait(2.0)
	var orbit: Node3D = mind.orbits()[0]
	_tap(_point_on(orbit, 0.0))
	await _look(Vector3(2, 0, 1))
	_power(mind.PLACE)
	await _wait(3.0)
	_ok("Place moves it to the crosshair (%.2f m off)" % _off(orbit), mind.field == orbit and orbit.target.distance_to(Vector3(2, orbit.target.y, 1)) < 0.5 and _off(orbit) < 0.3)
	_ok("clear of the floor", orbit.items.all(func(item): return item.global_position.y > 0.4))
	await _walk(Vector2.DOWN, 1.0)
	_ok("it stays there when the player walks off", orbit.target.distance_to(Vector3(2, orbit.target.y, 1)) < 0.5 and _off(orbit) < 0.3)
	_ok("the slice says Around me now", mind.AROUND_ME in mind.pages()[0] and not mind.PLACE in mind.pages()[0])
	_power(mind.AROUND_ME)
	await _wait(3.0)
	_ok("which brings it back (%.2f m off)" % _off(orbit), orbit.around == player and _off(orbit) < 0.3)
	await _look(_thing("Dummy").global_position)
	_power(mind.PLACE)
	await _wait(3.0)
	_ok("it can go round the dummy, clear of the wall (%.2f m off)" % _off(orbit), orbit.target.distance_to(_thing("Dummy").global_position) < 1.5 and orbit.target.z - orbit.ring > -12.0 and _off(orbit) < 0.4)


func _test_catch() -> void:
	player.global_position = Vector3(6, 0, 6)
	await _take("Cup")
	_power(mind.ORBIT)
	await _wait(2.0)
	var orbit: Node3D = mind.orbits()[0]
	_ok("only the cup circles", orbit.items.size() == 1)
	await _take("Book")
	_ok("what is in hand floats outside the orbit", mind.field and mind.field.items == [_thing("Book")]
			and _thing("Book").global_position.distance_to(player.global_position) > orbit.ring + 0.5)
	_power(mind.SUSPEND)
	await _wait(0.2)
	var hung: Vector3 = _thing("Book").global_position
	player.global_position = Vector3(hung.x, 0, hung.z + orbit.ring)
	await _wait(1.0)
	_ok("what hangs in the air isn't caught", not _thing("Book") in orbit.items)
	player.global_position = Vector3(1.2, 0, -4.6 + orbit.ring)
	await _wait(1.0)
	_ok("a loose ball that it passes is", _thing("Ball") in orbit.items)
	_tap(_point_on(orbit, 0.0))
	await _look(_thing("Dummy").global_position)
	var others: int = orbit.items.size()
	_tap_button()
	await _wait(0.7)
	_ok("what is thrown from it isn't caught again", orbit.items.size() == others - 1)
	_power(mind.RETURN_ALL)
	await _wait(2.0)
	player.global_position = Vector3(6, 0, 6)
	await _take("Cup")
	_power(mind.ORBIT)
	await _wait(1.0)
	orbit = mind.orbits()[0]
	_tap(_point_on(orbit, 0.0))
	await _look(Vector3(5, 0, -5))
	_power(mind.PLACE)
	await _wait(2.0)
	_tap(player.camera.unproject_position(_thing("Chair").global_position))
	await _wait(1.0)
	_ok("another item can be taken while an orbit is selected", mind.field and mind.field.items == [_thing("Chair")] and orbit.orbiting)
	var on_line: Vector3 = orbit.target + Vector3(0, 0, orbit.ring)
	for i in 30:
		mind.depth = -player.camera.to_local(on_line).z
		mind.hold_at = player.camera.unproject_position(on_line - Vector3.UP * 0.7)
		await physics_frame
	_ok("dragged close to a placed orbit it joins", not mind.field and _thing("Chair") in orbit.items)


func _hits(seconds: float) -> float:
	var dummy := _thing("Dummy")
	dummy.lean = Vector3.ZERO
	dummy.lean_speed = Vector3.ZERO
	var rocked := 0.0
	for i in int(seconds * 60.0):
		await physics_frame
		rocked = maxf(rocked, dummy.lean.length())
	return rocked


func _test_orbit_throws() -> void:
	player.global_position = Vector3(-6, 0, 2) # nothing in between them and the dummy
	for path in ["Chair", "Ball"]:
		await _take(path)
		if path == "Chair":
			_power(mind.PULL_APART)
			await _wait(0.5)
		_power(mind.ORBIT)
		await _wait(1.5)
	var pieces: Node3D = mind.orbits().filter(func(orbit): return orbit.items.size() > 1)[0]
	var other: Node3D = mind.orbits().filter(func(orbit): return orbit != pieces)[0]
	var count: int = pieces.items.size()
	_tap(_point_on(pieces, 0.0))
	_ok("the pieces are selected (%d)" % count, mind.field == pieces and count == 6)
	await _look(_thing("Dummy").global_position)
	_tap_button()
	_ok("a tap throws one", pieces.items.size() == count - 1)
	_ok("which hits the dummy", await _hits(1.5) > 0.01)
	var middle: Vector3 = pieces.target
	var gaps: Array = pieces.items.map(func(item): return atan2(item.global_position.x - middle.x, item.global_position.z - middle.z))
	gaps.sort()
	_ok("the others close the gap", range(1, gaps.size()).all(func(i): return gaps[i] - gaps[i - 1] > 0.6))
	var left := [pieces.items.size()]
	_power(mind.ONE_BY_ONE)
	player.pivot.rotation.y += 1.5 # they still go for the dummy
	var rocked := 0.0
	for i in 150:
		await physics_frame
		rocked = maxf(rocked, _thing("Dummy").lean.length())
		if pieces and is_instance_valid(pieces) and pieces.items.size() != left[-1]:
			left.append(pieces.items.size())
	_ok("One by one throws them all, one at a time %s" % [left], left[-1] == 0 and range(1, left.size()).all(func(i): return left[i - 1] - left[i] == 1))
	_ok("at what the crosshair was on", rocked > 0.01)
	_ok("the other orbit keeps circling", other.orbiting and other.items.size() == 1 and not mind.field)
	_power(mind.RETURN_ALL)
	await _wait(2.0)

	await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(0.5)
	_power(mind.ORBIT)
	await _wait(2.0)
	pieces = mind.orbits()[0]
	_tap(_point_on(pieces, 0.0))
	await _look(_thing("Dummy").global_position)
	_power(mind.ALL_AT_ONCE)
	_ok("All at once throws them together", pieces.items.is_empty() and not mind.field)
	_ok("and hits", await _hits(2.0) > 0.02)
	_power(mind.RETURN_ALL)
	await _wait(2.0)

	await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(0.5)
	_power(mind.ORBIT)
	await _wait(2.0)
	pieces = mind.orbits()[0]
	var thrown: Array = pieces.items.duplicate()
	_tap(_point_on(pieces, 0.0))
	await _look(Vector3(-4, 0, -1))
	_power(mind.FALL_ON_AREA)
	_ok("Fall on area asks for a place", mind.drawing == mind.FALL_ON_AREA and mind.tap_label() == "Cancel")
	_tap_button()
	_ok("the button cancels it", mind.drawing < 0 and pieces.orbiting and mind.field == pieces)
	_power(mind.FALL_ON_AREA)
	var from: Vector2 = player.camera.unproject_position(Vector3(-4, 0, -1))
	var to: Vector2 = player.camera.unproject_position(Vector3(-2, 0, -1))
	_press(0, from)
	_slide(0, from, to)
	_ok("a drag makes it bigger (%.1f m)" % mind.area(), absf(mind.area() - 2.0) < 0.2)
	_press(0, to, false)
	_ok("then nothing is selected", not mind.field and mind.drawing < 0)
	await _wait(1.0)
	_ok("they rise", thrown.all(func(item): return item.global_position.y > 3.0))
	var hardest := 0.0
	for i in 60:
		await physics_frame
		hardest = maxf(hardest, -thrown[0].linear_velocity.y)
	_ok("and come down hard (%.0f m/s)" % hardest, hardest > 9.0)
	await _wait(0.5)
	var in_area := thrown.filter(func(item): return Vector2(item.global_position.x + 4, item.global_position.z + 1).length() < 3.5 and item.global_position.y < 1.0)
	_ok("in the area (%d of %d)" % [in_area.size(), thrown.size()], in_area.size() >= thrown.size() - 1)


func _test_throw() -> void:
	for path in ["Ball", "CrateC", "Chair"]:
		await _take(path)
		if path == "Chair":
			_power(mind.PULL_APART)
			await _wait(1.5)
		await _look(_thing("Dummy").global_position)
		await _wait(1.0)
		_power(mind.THROW_ALL if path == "Chair" else mind.THROW)
		_ok("Throw lets go of the %s" % path, not mind.field)
		var rocked := await _hits(2.0)
		_ok("and hits the dummy, which rocks (%.2f)" % rocked, rocked > 0.02)


## How many of the dummy's shots get to the player.
func _shots_that_hit(seconds: float) -> int:
	var hits := 0
	for i in int(seconds * 60.0):
		if player.hurt > 0.0:
			hits += 1
			player.hurt = 0.0
		await physics_frame
	return hits


func _draw_wall(from: Vector3, to: Vector3) -> void:
	_power(mind.DRAW_WALL)
	var a: Vector2 = player.camera.unproject_position(from)
	_press(0, a)
	for i in 20:
		_slide(0, a, player.camera.unproject_position(from.lerp(to, (i + 1) / 20.0)))
	_press(0, a, false)


func _test_walls() -> void:
	_ok("the dummy's shots hit the player", await _shots_that_hit(6.0) >= 3)
	_power(mind.DRAW_WALL)
	_tap(Vector2(700, 500))
	_ok("a tap instead of a line raises no wall", mind.drawing < 0 and get_nodes_in_group("barriers").is_empty())
	_draw_wall(Vector3(-1.5, 0, 0), Vector3(1.8, 0, 0))
	var walls := get_nodes_in_group("barriers")
	_ok("a drawn line raises a wall", walls.size() == 1 and absf(walls[0].mesh.get_aabb().size.x - 3.3) < 0.4)
	await _wait(1.0)
	player.hurt = 0.0
	_ok("no shot gets through it", await _shots_that_hit(6.0) == 0)
	_ok("they ripple where they hit it", walls[0].hits[3].w < 2.0)
	await _walk(Vector2.UP, 1.0)
	_ok("the player walks through it", player.global_position.z < -1.0)
	player.global_position = Vector3(0, 0, 2)
	await _wait(12.5)
	_ok("it fades after its 20 seconds", get_nodes_in_group("barriers").is_empty())
	_draw_wall(Vector3(-7, 0, -1), Vector3(7, 0, -1))
	_ok("the longest wall is 12 m", absf(get_nodes_in_group("barriers")[0].mesh.get_aabb().size.x - 12.0) < 0.5)
	await _take("CrateC")
	_draw_wall(Vector3(-1.5, 0, 0.5), Vector3(1.5, 0, 0.5))
	_ok("a wall can be drawn while holding something", get_nodes_in_group("barriers").size() == 2 and mind.field)


func _test_shields() -> void:
	_power(mind.SHIELD_ME)
	await _wait(1.0)
	player.hurt = 0.0
	_ok("no shot gets through a shield on the player", await _shots_that_hit(5.0) == 0)
	await _walk(Vector2.RIGHT, 1.0)
	await _wait(0.1)
	_ok("it moves along", get_nodes_in_group("barriers")[0].global_position.distance_to(player.global_position + Vector3.UP * 0.95) < 0.1)
	_power(mind.SHIELD_ME)
	await _wait(1.0)
	_ok("choosing it again takes it down", get_nodes_in_group("barriers").is_empty())
	await _look(_thing("Dummy").global_position)
	_power(mind.SHIELD_TARGET)
	await _wait(1.5)
	player.hurt = 0.0
	_ok("a shield on the dummy keeps its shots in", await _shots_that_hit(5.0) == 0 and get_nodes_in_group("barriers")[0].hits[3].w < 2.0)
	var chair := await _take("Chair")
	_power(mind.SHIELD_IT)
	_tap_button()
	await _wait(1.0)
	_ok("a shield on an item stays on it when it is dropped", _barrier_on(chair))
	await _take("Chair")
	_power(mind.PULL_APART)
	await _wait(1.0)
	_ok("until it is pulled apart", get_nodes_in_group("barriers").size() == 1 and not _barrier_on(chair))

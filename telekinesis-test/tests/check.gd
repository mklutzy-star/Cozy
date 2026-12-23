extends SceneTree
## Plays the game with made-up touches and checks that every control and power works. Run it with:
## godot --headless --fixed-fps 60 --path . -s tests/check.gd

var player: Node3D
var mind: Node3D
var failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	for test: Callable in [_select, _drag_and_flick, _suspend, _pull_apart, _throw, _wheel, _walls, _shields]:
		change_scene_to_file("res://main.tscn")
		await _wait(0.5)
		player = current_scene.get_node("Player")
		mind = player.get_node("Telekinesis")
		print(test.get_method())
		await test.call()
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


## Holds the wheel button, slides on to a power and lets go.
func _power(power: int) -> void:
	var from: Vector2 = player.wheel_button()
	var to := from + Vector2.UP.rotated(power * TAU / 6.0) * 110.0
	_press(5, from)
	_slide(5, from, to)
	_press(5, to, false)


func _thing(path: String) -> Node3D:
	return current_scene.get_node(path)


func _barrier_on(thing: Node3D) -> bool:
	return get_nodes_in_group("barriers").any(func(barrier): return barrier.around == thing)


## Turns the view until the crosshair is on a point.
func _look(at: Vector3) -> void:
	for i in 40:
		var off: Vector2 = player.camera.unproject_position(at) - mind.crosshair()
		if player.camera.is_position_behind(at):
			off = Vector2(400, 0)
		_press(6, Vector2(900, 150))
		_slide(6, Vector2.ZERO, off * 0.3)
		_press(6, Vector2(900, 150), false)
		await physics_frame
	await _wait(0.1)


func _lit(thing: Node3D) -> Material:
	return thing.find_children("*", "MeshInstance3D", true, false)[0].material_overlay


func _select() -> void:
	for path in ["CrateC", "Ball", "Barrel", "Plank", "Book", "Cup", "Chair"]:
		var item: RigidBody3D = _thing(path)
		var low := item.global_position.y
		await _look(item.global_position)
		_ok("crosshair is on the %s and it is lit" % path, mind.aimed == item and _lit(item) == mind.aimed_look)
		_tap(player.select_button())
		await _wait(1.5)
		_ok("Select lifts it and lights it more", mind.field and mind.field.items == [item] and _lit(item) == mind.selected_look and item.global_position.y > low + 0.2)
		_tap(player.select_button())
		await _wait(1.5)
		_ok("Deselect drops it", not mind.field and item.gravity_scale == 1.0 and item.linear_velocity.length() < 1.0 and _lit(item) != mind.selected_look)
		player.global_position = Vector3(0, 0, 2)
	await _look(_thing("Dummy").global_position)
	_ok("the dummy is aimed at but can't be selected", mind.aimed == _thing("Dummy"))
	await _look(_thing("Dummy").global_position + Vector3(0.6, 0, 0))
	_ok("also when the crosshair is just beside it", mind.aimed == _thing("Dummy"))
	_tap(player.select_button())
	_ok("... even when Select is pressed", not mind.field)


func _drag_and_flick() -> void:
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
	from = player.camera.unproject_position(ball.global_position)
	_press(0, from)
	var depth: float = mind.depth
	_press(1, player.depth_button(1.0))
	await _wait(0.5)
	_press(1, player.depth_button(1.0), false)
	_ok("Farther pushes it away", mind.depth > depth + 2.0)
	_slide(0, from, from + Vector2(500, 0))
	await _wait(0.1)
	_press(0, from + Vector2(500, 0), false)
	_ok("a flick throws it", not mind.field and ball.linear_velocity.length() > 7.0)


func _suspend() -> void:
	var crate: RigidBody3D = _thing("CrateC")
	var ball: RigidBody3D = _thing("Ball")
	await _look(crate.global_position)
	_tap(player.select_button())
	await _wait(1.0)
	_power(mind.SUSPEND)
	await _wait(0.2)
	var hung := crate.global_position
	_ok("Suspend deselects it", not mind.field and _lit(crate) != mind.selected_look)
	await _look(ball.global_position)
	_tap(player.select_button())
	await _wait(2.0)
	_ok("another item can be selected", mind.field and mind.field.items == [ball])
	_ok("the first one still hangs there", crate.global_position.distance_to(hung) < 0.4 and get_nodes_in_group("fields").size() == 2)
	_tap(player.select_button())
	await _look(crate.global_position)
	_tap(player.select_button())
	await _wait(0.5)
	_ok("it can be taken back, field and all", mind.field and mind.field.items == [crate] and get_nodes_in_group("fields").size() == 1)
	_tap(player.select_button())
	await _wait(1.5)
	_ok("and dropped", crate.global_position.y < hung.y - 0.4)


func _pull_apart() -> void:
	for path in ["Chair", "CrateC", "Barrel", "Plank", "Book", "Ball", "Cup"]:
		var item: RigidBody3D = _thing(path)
		var parts := item.get_child_count()
		var items := get_nodes_in_group("items").size()
		await _look(item.global_position)
		_tap(player.select_button())
		await _wait(1.0)
		_power(mind.PULL_APART)
		await _wait(2.0)
		var pieces: Array = mind.field.items.duplicate()
		var up := pieces.all(func(piece): return piece.global_position.y > 0.6)
		_ok("the %s comes apart into %d floating pieces" % [path, parts], pieces.size() == parts and up and get_nodes_in_group("items").size() == items + parts - 1)
		_ok("which can't be pulled apart further", not mind.can(mind.PULL_APART))
		_tap(player.select_button())
		await _wait(2.0)
		_ok("Deselect drops them all", pieces.all(func(piece): return piece.linear_velocity.length() < 2.0 and piece.gravity_scale == 1.0))


func _throw() -> void:
	var dummy := _thing("Dummy")
	for path in ["Ball", "CrateC", "Chair"]:
		await _look(_thing(path).global_position)
		_tap(player.select_button())
		await _wait(1.0)
		if path == "Chair":
			_power(mind.PULL_APART)
			await _wait(1.5)
		await _look(dummy.global_position)
		await _wait(1.0)
		dummy.lean = Vector3.ZERO
		dummy.lean_speed = Vector3.ZERO
		_power(mind.THROW)
		_ok("Throw lets go of the %s" % path, not mind.field)
		var rocked := 0.0
		for i in 120:
			await physics_frame
			rocked = maxf(rocked, dummy.lean.length())
		_ok("and hits the dummy, which rocks (%.2f)" % rocked, rocked > 0.02)


func _wheel() -> void:
	_tap(player.wheel_button())
	_ok("a tap leaves the wheel open", player.wheel_open)
	_tap(player.wheel_button())
	_ok("a tap in the middle closes it", not player.wheel_open)
	_ok("with nothing selected there is nothing to throw, suspend or pull apart", not (mind.can(mind.THROW) or mind.can(mind.SUSPEND) or mind.can(mind.PULL_APART)))
	_power(mind.THROW)
	_ok("and choosing it anyway does nothing", not player.wheel_open)
	_tap(player.wheel_button())
	_tap(player.wheel_button() + Vector2(0, 110).rotated(TAU / 6.0))
	_ok("tap, then tap a power", mind.drawing and not player.wheel_open)
	_tap(Vector2(700, 500))
	_ok("a tap instead of a line raises no wall", not mind.drawing and get_nodes_in_group("barriers").is_empty())
	_tap(player.wheel_button())
	_press(2, player.stick_home())
	_slide(2, player.stick_home(), player.stick_home() + Vector2(0, -80))
	_ok("walking closes the wheel and still walks", not player.wheel_open and player.stick.y < -0.5)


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


func _walls() -> void:
	_ok("the dummy's shots hit the player", await _shots_that_hit(6.0) >= 3)
	_draw_wall(Vector3(-1.5, 0, 0), Vector3(1.8, 0, 0))
	var walls := get_nodes_in_group("barriers")
	_ok("a drawn line raises a wall", walls.size() == 1 and absf(walls[0].mesh.get_aabb().size.x - 3.3) < 0.4)
	await _wait(1.0)
	player.hurt = 0.0
	_ok("no shot gets through it", await _shots_that_hit(6.0) == 0)
	_ok("they ripple where they hit it", walls[0].hits[3].w < 2.0)
	_press(2, player.stick_home())
	_slide(2, player.stick_home(), player.stick_home() + Vector2(0, -90))
	await _wait(1.0)
	_ok("the player walks through it", player.global_position.z < -1.0)
	_press(2, player.stick_home(), false)
	player.global_position = Vector3(0, 0, 2)
	await _wait(12.5)
	_ok("it fades after its 20 seconds", get_nodes_in_group("barriers").is_empty())
	_draw_wall(Vector3(-7, 0, -1), Vector3(7, 0, -1))
	_ok("the longest wall is 12 m", absf(get_nodes_in_group("barriers")[0].mesh.get_aabb().size.x - 12.0) < 0.5)


func _shields() -> void:
	_power(mind.SHIELD_ME)
	await _wait(1.0)
	player.hurt = 0.0
	_ok("no shot gets through a shield on the player", await _shots_that_hit(5.0) == 0)
	_press(2, player.stick_home())
	_slide(2, player.stick_home(), player.stick_home() + Vector2(90, 0))
	await _wait(1.0)
	_press(2, player.stick_home(), false)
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
	var chair: RigidBody3D = _thing("Chair")
	await _look(chair.global_position)
	_tap(player.select_button())
	await _wait(0.5)
	_power(mind.SHIELD_TARGET)
	_tap(player.select_button())
	await _wait(1.0)
	_ok("a shield on an item stays on it when it is dropped", _barrier_on(chair))
	await _look(chair.global_position)
	_tap(player.select_button())
	_power(mind.PULL_APART)
	_power(mind.SHIELD_TARGET)
	await _wait(1.0)
	_ok("a pulled apart one is shielded as a whole", _barrier_on(mind.field))
	_tap(player.select_button())
	await _wait(1.5)
	_ok("until it is dropped", not get_nodes_in_group("barriers").any(func(barrier): return barrier.around != _thing("Dummy")))

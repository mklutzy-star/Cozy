extends "res://tests/in_town.gd"
## Plays the parts of the game that everything else stands on: walking, the bag, the book,
## doors, windows, furniture, the camera indoors, fire, water, mud and wind.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_world.gd

const PARTS: Array[String] = ["hands", "book", "building", "camera", "fire", "water", "wind"]


## With names after "--", only those parts.
func _initialize() -> void:
	await _open_town()
	for part in PARTS:
		if OS.get_cmdline_user_args().is_empty() or part in OS.get_cmdline_user_args():
			print(part)
			await call("_" + part)
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func _hands() -> void:
	var from := _player.global_position
	var way := -_player.camera().global_basis.z
	await _walk(way, 1.5)
	check(_player.global_position.distance_to(from) > 1.5, "the detective walks (%.1f m)" % _player.global_position.distance_to(from))
	await _stand(_field(0))
	var jug := _put("jug", _ground(_field(0) + Vector2(0, -1.4)))
	await _wait(0.4)
	await _look_at(jug.global_position + Vector3.UP * 0.12)
	await _wait(0.1)
	check(_hud.take.visible and _hud.take.text == "Take", "a jug under the crosshair can be taken (\"%s\")" % _hud.take.text)
	_hud.take_pressed.emit()
	await _wait(0.1)
	check(Inventory.current.slots.has(jug) and not jug.is_inside_tree(), "and then it is in the bag, and no longer on the ground")
	Inventory.current.select(Inventory.current.slots.find(jug))
	await _wait(0.4)
	check(jug.look.get_parent() == _player.model.right_hand, "the hand holds it")
	check(_hud.act.visible and _hud.act.text == "Put down", "an empty jug can be put down (\"%s\")" % _hud.act.text)
	_hud.act_pressed.emit()
	await _wait(0.6)
	check(jug.is_inside_tree() and jug.global_position.distance_to(_player.global_position) < 1.3, "and it stands in front of them again")
	Matter.current.remove(jug)


func _book() -> void:
	await _stand(_field(1))
	var book := Items.make("book")
	_town.add_child(book)
	Inventory.current.take(book)
	Inventory.current.select(Inventory.current.slots.find(book))
	await _wait(0.4)
	check(_hud.act.text == "Open", "the book in the hand can be opened (\"%s\")" % _hud.act.text)
	_hud.act_pressed.emit()
	await _wait(1.0)
	check(_hud.book != null and _player.busy and Matter.current.paused, "it covers the screen, and the world waits")
	var open := _hud.book
	var first := open.turned
	open.turn(1)
	await _wait(1.2)
	check(open.turned == first + 1, "a leaf turns (%d, then %d)" % [first, open.turned])
	open.turn(-1)
	await _wait(1.2)
	check(open.turned == first, "and back")
	open.closed.emit()
	await _wait(0.8)
	check(_hud.book == null and not _player.busy and not Matter.current.paused, "shut again, the game goes on")
	Inventory.current.lose(book)


func _building() -> void:
	var door := _a_door()
	var those: DoorsAndWindows = door.leaf.building
	check(those.use(door.leaf as DoorsAndWindows.Leaf, _player), "a door opens")
	await _wait(1.2)
	check(is_equal_approx((door.leaf as DoorsAndWindows.Leaf).swung, 1.0), "all the way")
	check(those.use(door.leaf as DoorsAndWindows.Leaf, _player) and await _until(func() -> bool: return (door.leaf as DoorsAndWindows.Leaf).swung == 0.0, 2.0), "and shuts")
	var window: DoorsAndWindows.Leaf = null
	for one in DoorsAndWindows.all:
		for leaf in one.leaves:
			if leaf.tags.has("glass") and window == null:
				window = leaf
	var middle := window.building.middle_of(window)
	var near := DoorsAndWindows.panes_near(middle, 0.3)
	check(not near.is_empty() and near[0] == window, "the pane at a place is found by where it is")
	window.building.break_pane(window, middle + Vector3.FORWARD * 2.0)
	check(window.is_broken and not DoorsAndWindows.panes_near(middle, 0.05).has(window), "and once it is broken it isn't there to break")
	var candle := _piece("altar_candle")
	check(candle != null and candle.lit, "the candles on the altar burn")
	Matter.current.doused.emit(candle.wick(), 0.2)
	await _wait(0.2)
	check(not candle.lit, "water puts one out")
	Matter.current.heated.emit(candle.wick())
	await _wait(0.2)
	check(candle.lit, "and a flame lights it again")


## Beside every piece of furniture, the camera has to stay on this side of the windows.
func _camera() -> void:
	var arm := _player.arm()
	_player.set_physics_process(false)
	arm.set_physics_process(false)
	var glass: Array[PackedVector3Array] = []
	var around: Array[AABB] = []
	for part: MeshInstance3D in _town.find_children("*_glass", "MeshInstance3D", true, false):
		glass.append(part.global_transform * part.mesh.get_faces())
		around.append((part.global_transform * part.get_aabb()).grow(4.0))
	for open: bool in [false, true]:
		_open_windows(open)
		await _wait(1.0)
		var tried := 0
		var outside: Array[String] = []
		for body in Furnishings.all:
			for piece in body.pieces:
				var spot: Dictionary = body.spot(piece, 0) if piece.facts.spots else {}
				if spot.get("pose", "") != "stand":
					continue
				_player.global_position = spot.at
				for quarter in 4:
					_turn_camera(quarter * PI / 2.0 + 0.2, -0.16)
					arm.force_update_transform()
					var lift := arm._best_lift()
					# As far as this into the window's frame it may go.
					var eye := arm.global_transform * (Vector3(0, sin(lift), cos(lift)) * (arm._room_behind(lift) - 0.1))
					tried += 1
					for n in glass.size():
						if around[n].has_point(spot.at as Vector3) and _is_through(glass[n], arm.global_position, eye):
							outside.append(piece.id)
		check(tried > 2000 and outside.is_empty(), "the camera stays in the room with the windows %s (%d tried, outside by %s)" % ["open" if open else "shut", tried, outside.slice(0, 5)])
	_open_windows(false)
	await _wait(1.0)
	arm.set_physics_process(true)
	_player.set_physics_process(true)
	# On the market, and in a narrow passage of the castle.
	var hiding: Array[bool] = []
	for place: Vector3 in [Vector3(312, 8.8, -30), Vector3(391.25, 18.21, -103.88)]:
		_player.global_position = place
		_turn_camera(2.5, -0.6)
		await _wait(0.5)
		hiding.append(_player.get_viewport().use_occlusion_culling)
	check(hiding == [true, false], "what is behind a wall isn't drawn, but from a camera in the wall itself everything is")


func _open_windows(open: bool) -> void:
	for body in DoorsAndWindows.all:
		for leaf in body.leaves:
			if leaf.kind == "window":
				leaf.is_open = open
		body.set_physics_process(true)


func _is_through(faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	for n in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[n], faces[n + 1], faces[n + 2]) != null:
			return true
	return false


func _fire() -> void:
	await _stand(_field(2))
	var at := _ground(_field(2) + Vector2(0, -2.5))
	var candle := _put("candle", at)
	Matter.current.heat_spot(_on_earth(at + Vector3(0.05, 0, 0)))
	check(await _until(func() -> bool: return candle.lit, 2.0), "a fire lights a candle that stands in it")
	check(not Matter.current.blazes.is_empty(), "and burns on the grass")
	Matter.current.water.pour(at + Vector3.UP * 1.2, at, 4.0)
	check(await _until(func() -> bool: return Matter.current.blazes.all(func(blaze: Blaze) -> bool: return blaze.global_position.distance_to(at) > 0.6 or not blaze.is_burning()), 4.0), "water puts it out")
	candle.light_up()
	Matter.current.douse_near(at, 0.5)
	check(not candle.lit, "and the candle too")
	Matter.current.remove(candle)
	await _wait(1.0)
	var besom := _put("besom", _ground(_field(3)))
	besom.catch_fire()
	check(besom.burning >= 0.0, "a besom catches fire")
	var there := _things("besom")
	check(await _until(func() -> bool: return _things("besom") < there, 40.0), "and burns up")


func _water() -> void:
	var water := Matter.current.water
	var pail := _put("pail", _ground(_field(4)))
	await _wait(0.4)
	water.pour(pail.global_position + Vector3.UP * 1.4, pail.global_position + Vector3.UP * 0.2, 3.0)
	check(await _until(func() -> bool: return pail.litres > 2.4, 3.0), "a pail catches what is poured into it (%.1f litres)" % pail.litres)
	var before := _litres()
	var at := _ground(_field(5))
	water.pour(at + Vector3.UP, at, 14.0)
	await _wait(1.5)
	check(absf(_litres() - before - 14.0) < 0.1, "no water is lost or made (%.2f of 14 litres)" % (_litres() - before))
	check(_wet_at(at) > 6, "it lies on the ground (in %d of 24 places)" % _wet_at(at))
	Matter.current.freeze_near(at, 0.8, 20.0)
	check(_hard_at(at) > 6, "in the cold it freezes (in %d of 24 places)" % _hard_at(at))
	water.melt(at, 0.8)
	await _wait(1.0)
	check(_hard_at(at) == 0, "and thaws")
	var there := _ground(_field(8))
	water.pour(there + Vector3.UP, there, 14.0)
	await _wait(0.8)
	water.stir_soil(there, 1.0, 0.7)
	await _wait(0.8)
	check(_wet_at(there, true) > 6, "with soil in it, it is mud (in %d of 24 places)" % _wet_at(there, true))
	await _stand(_field(8) + Vector2(0, 1.6))
	await _walk(Vector3.FORWARD, 1.4, 0.5)
	check(water.get_children().any(func(node: Node) -> bool: return node is MudPrints and (node as MudPrints).multimesh.visible_instance_count > 0), "and keeps the detective's footprints")
	Matter.current.remove(pail)


func _wind() -> void:
	await _stand(_field(6))
	var at := _ground(_field(6) + Vector2(0, -2.0))
	var candle := _put("candle", at)
	candle.lit = true
	var jug := _put("jug", at + Vector3(0.4, 0, 0))
	var leaf := _put("leaf", at + Vector3(-0.3, 0, 0))
	await _wait(0.5)
	var lay := leaf.global_position
	var stood := jug.global_position
	for n in 30:
		Matter.current.blow_along(at + Vector3(0, 0.2, 1.5), at + Vector3(0, 0.2, -1.5), 0.8, 4.0)
		await physics_frame
	check(not candle.lit, "a gust blows a candle out")
	await _wait(0.4)
	var went := leaf.global_position.distance_to(lay)
	check(went > 0.4, "and carries a dry leaf off (%.2f m)" % went)
	check(jug.global_position.distance_to(stood) < 0.4, "but not a jug")
	for thing: Thing in [candle, jug]:
		Matter.current.remove(thing)
	var light := _piece("altar_candle")
	Matter.current.blow_along(light.wick() + Vector3(0, 0, 0.6), light.wick() + Vector3(0, 0, -0.6), 0.5, 4.0)
	check(not light.lit, "a gust in the church blows out a candle on the altar")


func _hard_at(at: Vector3) -> int:
	return _round(at).filter(func(place: Vector3) -> bool: return Matter.current.water.is_frozen(place)).size()

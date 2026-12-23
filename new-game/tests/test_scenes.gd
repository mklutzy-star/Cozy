extends SceneTree
## Plays what the magic has to be able to do: seventeen small scenes in the real town, with
## pages from the real book and the real Cast button, and checks what comes of each.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd            all of them
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd -- 4 13    only these two
##
## Pages are written as in DebugMenu.PAGES: "push@0" is at the top inside the ring, and
## "area@180out" at the bottom outside it. The test writes into the book, as playing does,
## so give it a home of its own: set XDG_DATA_HOME to an empty folder first.

const SQUARE := Vector2(290, -8)
const MEADOW := Vector2(326, -126)
## The edge of the quay, the church porch, the nuns' front door and the beach by the boat yard.
const QUAY := Vector3(252, 2.35, 104)
const PORCH := Vector2(248, -117)
const NUNS := Vector2(281.6, -133.3)
const NUNS_DOOR := Vector2(285.1, -133.3)
const BEACH := Vector2(156, 136)

var _scenes: Array[Array] = [
	["Fire, water and steam", _fire_and_water],
	["A wall that stops you, and a wall that burns", _walls],
	["Up to the roof", _up_to_the_roof],
	["Through a keyhole into a locked house", _keyhole],
	["Eight ways at once", _every_way],
	["The broken jug is whole again", _jug],
	["Ink for the bottle", _ink],
	["Footprints, and who left them", _footprints],
	["All eight never go out", _all_eight],
	["Never more than forty", _forty],
	["The lamplighter", _lamplighter],
	["Every candle at once", _every_candle],
	["A bridge from the quay", _bridge],
	["A lighthouse", _lighthouse],
	["Shields that turn round you", _shields],
	["A walk along the sea bed", _sea_bed],
	["Whatever their shapes, two spells set each other off", _reactions],
]
var _bad := 0
var _checks := 0

var _town: Node3D
var _player: Player
var _hud: Hud
var _pages: PageCaster
var _island: Island


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for n in _scenes.size():
		if only.is_empty() or only.has(str(n + 1)):
			await _open_town()
			print("%d. %s" % [n + 1, _scenes[n][0]])
			await _scenes[n][1].call()
			_town.queue_free()
			await process_frame
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("   %s  %s" % ["ok    " if ok else "FAILED", what])


# --- The scenes -------------------------------------------------------------------------

func _fire_and_water() -> void:
	await _stand(MEADOW)
	var spot := _ground(MEADOW + Vector2(0, -4))
	var paper := _put("paper", spot)
	await _cast("fire push@0", paper.middle(), 0.0)
	check(await _until(func() -> bool: return is_instance_valid(paper) and paper.burning >= 0.0, 3.0), "a ball of fire lights a paper")
	await _wait(4.0)
	check(not is_instance_valid(paper), "the paper burns away")
	var chair := _put("chair", spot)
	await _cast("fire push@0", chair.middle(), 0.0)
	check(await _until(func() -> bool: return chair.burning >= 0.0, 3.0), "it lights a chair")
	await _cast("water push@0", chair.middle(), 0.0)
	check(await _until(func() -> bool: return chair.burning < 0.0, 3.0), "a ball of water puts the chair out")
	Matter.current.remove(chair)
	await _cast("fire stasis@180", spot + Vector3.UP)
	await _cast("water push@0", spot + Vector3.UP, 0.0)
	await _wait(2.0)
	check(_balls().size() == 1 and _balls()[0].ball.can("steam"), "water thrown into a hanging fire makes one ball of steam")


func _walls() -> void:
	await _stand(MEADOW)
	var spot := _ground(MEADOW + Vector2(0, -4))
	await _cast("earth spread@90 stasis@180 raise@315", spot)
	await _wait(1.5)
	await _walk(Vector3.FORWARD, 2.5)
	check(_player.global_position.z > spot.z, "nobody walks through a wall of stone (stopped %.1f m before it)" % (_player.global_position.z - spot.z))
	await _stop_all()
	await _stand(MEADOW)
	await _cast("fire spread@90 stasis@180 raise@315", spot)
	await _wait(1.5)
	var paper := _throw("paper", spot + Vector3(0, 1.0, 2.5), Vector3(0, 2.0, -8.0))
	check(await _until(func() -> bool: return not is_instance_valid(paper) or paper.lit or paper.burning > 0.0, 2.0), "a paper thrown through a wall of fire burns")


func _up_to_the_roof() -> void:
	await _stand(MEADOW)
	var low := _player.global_position.y
	await _cast("earth nature enlarge@0 raise@315", _player.global_position + Vector3(0, 0, -0.3))
	await _wait(3.0)
	var high := _player.global_position.y - low
	check(high > 6.0, "a pillar of rock lifts them %.1f m, as high as a roof" % high)


func _keyhole() -> void:
	var is_shut := func(leaf: DoorsAndWindows.Leaf) -> bool: return not leaf.is_open
	check(_leaves_at(NUNS_DOOR).all(is_shut), "the nuns' front door is shut")
	await _stand(NUNS, -PI / 2.0)
	await _cast("space small@90 push@0 push@180 enlarge@0out stasis@180out", Vector3(NUNS_DOOR.x, _player.global_position.y + 1.1, NUNS_DOOR.y))
	await _wait(2.0)
	check(SpellDoor.all.size() == 2, "a marble of space flies through the keyhole, and there are two ends of a way through")
	for n in 14:
		var near: Array[SpellDoor] = SpellDoor.all.filter(func(d: SpellDoor) -> bool: return d.number == 1)
		if near.is_empty() or _player.global_position.x > NUNS_DOOR.x:
			break
		await _walk(_level(near[0].global_position - _player.global_position), 0.4)
	check(_player.global_position.x > NUNS_DOOR.x, "they walk into the end behind them and stand in the hall")
	check(_leaves_at(NUNS_DOOR).all(is_shut), "the front door is still shut")


func _every_way() -> void:
	await _stand(MEADOW)
	await _cast("fire push@0 push@45 push@90 push@135 push@180 push@225 push@270 push@315", _ground(MEADOW + Vector2(0, -8)), 0.45)
	var balls := _balls()
	check(balls.size() == 8, "eight balls fly (%d)" % balls.size())
	var ways: Array[int] = []
	for ball in balls:
		var off := ball.global_position - _player.global_position
		ways.append(wrapi(roundi(atan2(off.x, -off.z) / (PI / 4.0)), 0, 8))
	ways.sort()
	check(ways == [0, 1, 2, 3, 4, 5, 6, 7], "each goes its own way")


func _jug() -> void:
	var piece := _thing("shard_1")
	await _stand(Vector2(piece.global_position.x, piece.global_position.z + 1.6))
	await _cast("earth pull@180", piece.middle())
	check(await _until(func() -> bool: return _thing("jug") != null, 6.0), "earth and Pull put the jug together")
	check(_thing("shard_1") == null and _thing("shard_4") == null, "no piece is left over")


func _ink() -> void:
	await _stand(SQUARE)
	var bottle := _put("ink", _ground(SQUARE + Vector2(0, -3.5)))
	bottle.dips = 2
	await _cast("water dark push@0", bottle.middle())
	await _wait(1.5)
	check(bottle.dips == Items.ITEMS.ink.dips, "water and dark fill the bottle (%d dips)" % bottle.dips)


func _footprints() -> void:
	await _stand(SQUARE)
	await _walk(Vector3.BACK, 2.0)
	await _walk(Vector3.RIGHT, 1.5)
	var steps := PastSteps.all[0]
	var prints := steps.footprints.duplicate()
	check(prints.size() > 6, "walking leaves %d footprints that nobody sees" % prints.size())
	var middle: Vector3 = prints[prints.size() / 2].origin
	check(Shine.on(middle) == 0.0, "none of them show")
	await _wait(7.0)
	await _stand(Vector2(middle.x, middle.z - 4.0), PI)
	await _cast("light push@0", middle)
	await _wait(1.0)
	check(Shine.on(middle) > 0.3, "in the light of a spell they do")
	await _stop_all()
	await _cast("light dark push@0", middle)
	await _wait(1.5)
	var walkers := _all(func(n: Node) -> bool: return n is Echo and not (n as Echo).is_going())
	check(not walkers.is_empty(), "light and dark show the detective, walking there again")


func _all_eight() -> void:
	await _stand(MEADOW)
	await _cast("fire water earth wind nature light dark space stasis@180", _ground(MEADOW + Vector2(0, -5)))
	await _wait(1.0)
	check(LastingSpell.all.size() == 1 and LastingSpell.all[0].left() == INF, "its clock has no end")
	await _wait(60.0)
	check(_balls().size() == 1, "a minute later it still hangs there")


func _forty() -> void:
	await _stand(MEADOW)
	await _cast("earth spread@45 spread@90 spread@0 spread@315 raise@180 raise@200 raise@160 raise@220 stasis@270", _ground(MEADOW + Vector2(0, -9)))
	await _wait(2.5)
	var many := _balls().size()
	check(many > 10 and many <= PagePlan.MOST_BALLS, "four Spreads and four Raises make %d balls" % many)


func _lamplighter() -> void:
	await _stand(PORCH)
	var lit := _burning_lamps()
	await _cast("fire homing@0 homing@90 homing@270")
	await _until(func() -> bool: return _burning_lamps() >= lit + 3, 20.0)
	check(_burning_lamps() == lit + 3, "it finds its own way into the church and lights %d candles there" % (_burning_lamps() - lit))


func _every_candle() -> void:
	await _stand(SQUARE)
	var middle := _ground(SQUARE + Vector2(0, -5))
	var candles: Array[Thing] = []
	for n in 6:
		candles.append(_put("candle", middle + Vector3(1.6, 0, 0).rotated(Vector3.UP, TAU * n / 6.0)))
	await _wait(0.5)
	await _cast("fire push@0 area@180out", middle)
	await _wait(2.0)
	var burn := candles.filter(func(candle: Thing) -> bool: return candle.lit).size()
	check(burn == 6, "Area lights every candle in a circle, %d of 6" % burn)


func _bridge() -> void:
	await _stand(Vector2(QUAY.x, QUAY.z), PI, QUAY.y)
	await _cast("earth laser@0", QUAY + Vector3(0, -0.1, 14))
	await _wait(3.0)
	var bars := _all(func(n: Node) -> bool: return n is SpellLaser)
	check(bars.size() == 1 and (bars[0] as SpellLaser).length > 6.0, "a bar of stone grows %.0f m out over the water" % ((bars[0] as SpellLaser).length if bars else 0.0))
	await _walk(Vector3.BACK, 3.0)
	var at := _player.global_position
	check(at.z > QUAY.z + 5.0 and at.y > 0.5, "they walk %.1f m out along it, %.1f m above the sea" % [at.z - QUAY.z, at.y])


func _lighthouse() -> void:
	await _stand(MEADOW)
	await _cast("light laser@0 orbit@90 stasis@180", _ground(MEADOW + Vector2(0, -6)))
	await _wait(1.5)
	var beams := _all(func(n: Node) -> bool: return n is SpellLaser)
	check(beams.size() == 1, "there is one beam")
	if beams:
		var beam: SpellLaser = beams[0]
		var turned := 0.0
		var last := beam.way()
		for n in 20:
			await _wait(0.2)
			turned += _level(last).angle_to(_level(beam.way()))
			last = beam.way()
		check(turned > PI, "in 4 seconds it sweeps %d degrees round" % roundi(rad_to_deg(turned)))


func _shields() -> void:
	await _stand(MEADOW)
	var before := await _pelt()
	await _cast("space orbit@90")
	await _wait(0.8)
	var after := await _pelt()
	check(before > 5, "without a shield %d of 8 candles hit" % before)
	check(after == 0, "with one %d of 8 do" % after)


func _sea_bed() -> void:
	await _stand(BEACH, -PI / 2.0)
	await _cast("space wind enlarge@0")
	await _wait(1.0)
	check(_player.bubble != null, "they have air round them")
	for n in 16:
		await _walk(Vector3.RIGHT, 1.0)
		if _player.global_position.y < -3.0:
			break
	var deep := Matter.current.water_top(_player.global_position) - _player.global_position.y
	check(deep > 2.5, "they walk down the beach until the sea is %.1f m deep over their feet" % deep)
	var was := _player.global_position
	await _walk(Vector3.RIGHT, 2.0)
	check(_player.global_position.distance_to(was) > 1.5, "they go on along the bottom")
	await _stop_all()
	await _wait(3.0)
	check(_player.global_position.y > -1.0, "without their air they come up on the shore")


## A fire burns there, and water comes to it in every way that a page can send it. Then
## the other way about, with walls. Each time what was there has both in it afterwards.
func _reactions() -> void:
	await _stand(MEADOW)
	var aim := _ground(MEADOW + Vector2(0, -5)) + Vector3.UP
	var ways := {
		"thrown": "water push@0",
		"shot as an arrow": "water bolt@0",
		"sent as a zap": "water zap@0",
		"shone as a beam": "water laser@0",
		"put down in the same place": "water stasis@180",
		"sent out as a ring": "water stasis@180 area@180out",
	}
	for how: String in ways:
		await _cast("fire stasis@180", aim)
		var fire := _balls()[0]
		var said := _hud._title.text
		_hud._title.text = ""
		await _cast(ways[how], fire.global_position + (Vector3(1.5, 0, 0) if how.ends_with("ring") else Vector3.ZERO), 0.0)
		var is_both := func() -> bool: return is_instance_valid(fire) and not fire._is_gone and fire.ball.can("steam")
		check(await _until(is_both, 5.0), "water %s turns a fire that burns there to steam" % how)
		check(_hud._title.text == "Fire and water", "and they are told: \"%s\"" % _hud._title.text)
		_hud._title.text = said
		await _stop_all()
	# What goes round them, into what stands in its way.
	await _cast("fire enlarge@0 stasis@180", _ground(MEADOW + Vector2(0, -2.6)))
	var stands := _balls()[0]
	await _cast("water orbit@90")
	check(await _until(func() -> bool: return stands.ball.can("steam"), 6.0), "water that circles them goes into a fire that stands in its way")
	await _stop_all()
	# A wall, and what comes to it.
	var foot := _ground(MEADOW + Vector2(0, -5))
	await _cast("water wind spread@90 stasis@180 raise@315", foot)
	await _wait(1.0)
	var ice := _balls()
	check(ice.size() > 3 and ice.all(func(ball: SpellBall) -> bool: return ball.ball.can("chill") and is_instance_valid(ball.wall)), "a wall of ice stands in %d pieces" % ice.size())
	await _cast("fire zap@0", ice[0].global_position, 0.0)
	await _wait(1.5)
	check(_standing(ice) == ice.size() - 1, "a zap of fire melts one piece out of it (%d left)" % _standing(ice))
	await _cast("fire push@0 area@180out", foot + Vector3(0, 0, 1.2))
	await _wait(2.5)
	check(_standing(ice) < ice.size() / 2.0, "a ring of fire that runs over it melts most of it (%d left)" % _standing(ice))
	await _stop_all()
	await _cast("fire spread@90 stasis@180 raise@315", foot)
	await _wait(1.0)
	var flames := _balls()
	await _cast("earth spread@90 stasis@180 raise@315", foot)
	await _wait(4.0)
	var molten := flames.filter(func(ball: Variant) -> bool: return is_instance_valid(ball) and not (ball as SpellBall)._is_gone and (ball as SpellBall).ball.can("molten")).size()
	check(molten > flames.size() / 2.0, "a wall of stone put where a wall of fire stands melts into it (%d of %d pieces)" % [molten, flames.size()])
	check(_balls().size() <= flames.size() + 2, "and the two walls are one (%d pieces, where each had %d)" % [_balls().size(), flames.size()])


## How many of these pieces still stand in their wall.
func _standing(pieces: Array[SpellBall]) -> int:
	return pieces.filter(func(piece: Variant) -> bool: return is_instance_valid(piece) and not (piece as SpellBall)._is_gone and is_instance_valid((piece as SpellBall).wall)).size()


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


## Casts a page with the Cast button, at a place or at nothing in particular, and waits
## until their hands are free again, or only until so many seconds after it is there.
func _cast(line: String, at := Vector3.INF, seconds := -1.0) -> void:
	var page := BookPages.Page.new()
	page.marks = DebugMenu.marks_of(line)
	page.close_ring()
	_pages.put_in_reach(page)
	await physics_frame
	var button := _hud.act.get_global_rect().get_center()
	_touch(button, true)
	await _wait(0.1)
	if at.is_finite():
		await _look_at(at)
	await _wait(0.2)
	var before := _balls()
	_touch(button, false)
	await physics_frame
	if seconds >= 0.0:
		await _until(func() -> bool: return _balls().any(func(ball: SpellBall) -> bool: return not before.has(ball)), 3.0)
		await _wait(seconds)
	else:
		await _until(func() -> bool: return not _player.busy, 6.0)
	Inventory.current.lose(PageCaster.item_of(page))


func _touch(at: Vector2, is_down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = is_down
	root.push_input(touch, true)


func _walk(way: Vector3, seconds: float) -> void:
	_turn_camera(atan2(-way.x, -way.z), -0.2)
	await physics_frame
	Input.action_press("walk_forward", 0.8)
	await _wait(seconds)
	Input.action_release("walk_forward")
	await _wait(0.15)


func _stop_all() -> void:
	for spell: LastingSpell in LastingSpell.all.duplicate():
		spell.stop()
	await _wait(1.0)


## Eight candles thrown at them, one after another, from all round. How many hit?
func _pelt() -> int:
	var hits := 0
	for n in 8:
		var turn := TAU * n / 8.0 + 0.1 * n
		var candle := _throw("candle", _player.global_position + Vector3(0, 1, -6).rotated(Vector3.UP, turn), Vector3(0, 1.2, 14).rotated(Vector3.UP, turn))
		var least := INF
		for k in 50:
			await physics_frame
			var off := candle.global_position - _player.global_position
			least = minf(least, Vector2(off.x, off.z).length())
		hits += int(least < 0.6)
		Matter.current.remove(candle)
	return hits


# --- The town --------------------------------------------------------------------------------

func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _island.height_at(at.x, at.y), at.y)


func _put(id: String, at: Vector3) -> Thing:
	return _throw(id, at + Vector3.UP * 0.02, Vector3.ZERO)


func _throw(id: String, from: Vector3, speed: Vector3) -> Thing:
	var thing := Items.make(id)
	_town.add_child(thing)
	thing.global_position = from
	thing.linear_velocity = speed
	thing.reset_physics_interpolation()
	return thing


func _thing(id: String) -> Thing:
	for thing in Matter.current.things:
		if thing.id == id and thing.is_inside_tree():
			return thing
	return null


func _balls() -> Array[SpellBall]:
	return SpellBall.all.filter(func(ball: SpellBall) -> bool: return not ball._is_gone)


## Every node in the town that is like this and isn't on its way out.
func _all(fits: Callable) -> Array[Node]:
	return _town.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion() and fits.call(node))


func _burning_lamps() -> int:
	var many := 0
	for house in Furnishings.all:
		many += house.pieces.filter(func(piece: Furnishings.Piece) -> bool: return piece.lit).size()
	return many


func _leaves_at(at: Vector2) -> Array[DoorsAndWindows.Leaf]:
	var those: Array[DoorsAndWindows.Leaf] = []
	for body in DoorsAndWindows.all:
		for leaf in body.leaves:
			var middle := body.global_transform * (leaf.hinge + leaf.across / 2.0)
			if leaf.kind != "window" and Vector2(middle.x, middle.z).distance_to(at) < 0.6:
				those.append(leaf)
	return those


static func _level(way: Vector3) -> Vector3:
	return Vector3(way.x, 0, way.z).normalized()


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

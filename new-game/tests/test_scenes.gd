extends SceneTree
## Plays what the seven elements have to be able to do alone: small scenes in the real town,
## with pages from the real book and the real Cast button, and checks what comes of each.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd            all of them
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd -- 4 9     only these two
##
## A line is written as its marks, as in DebugMenu.PAGES: "throw fire stronger". The test
## writes into the book, as playing does, so give it a home of its own: set XDG_DATA_HOME to
## an empty folder first.

const MEADOW := Vector2(326, -126)
## The edge of the quay, and the beach by the boat yard.
const QUAY := Vector3(252, 2.35, 104)
const BEACH := Vector2(156, 136)

var _scenes: Array[Array] = [
	["Fire lights what burns, and water puts it out", _fire],
	["Water: five, fifteen and forty litres", _water],
	["Air moves things, and throws you up", _air],
	["Ice: frost, crystals to stand on, and the sea", _ice],
	["Lightning finds iron, jumps on, and takes you along", _lightning],
	["Nature: flowers, bushes and a tree", _nature],
	["Earth: a step, a wall, and up to a window", _earth],
	["Throw: a fan of three, five times over, and straight", _throws],
	["Touch that goes on, and two elements a beat apart", _touches],
	["On yourself: a ring of flame, soaked, and leaves", _on_self],
	["On yourself: ice under your feet", _ice_feet],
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

func _fire() -> void:
	await _stand(MEADOW)
	var near := _ground(MEADOW + Vector2(0, -2))
	var paper := _put("paper", near)
	await _wait(0.5)
	await _cast("touch fire", paper.middle())
	check(await _until(func() -> bool: return not is_instance_valid(paper) or paper.burning >= 0.0, 2.0), "fire by touch lights a paper")
	var candle := _put("candle", near + Vector3(0.6, 0, 0))
	await _wait(0.5)
	await _cast("touch fire", candle.middle())
	check(await _until(func() -> bool: return candle.lit, 2.0), "and a candle")
	# Thrown, it burns on the ground where it lands.
	var far := _ground(MEADOW + Vector2(0, -8))
	var before := Matter.current.blazes.size()
	await _cast("throw fire", far)
	check(await _until(func() -> bool: return Matter.current.blazes.size() > before, 3.0), "thrown fire burns on the ground where it lands")
	var blaze: Blaze = Matter.current.blazes[-1] if Matter.current.blazes.size() > before else null
	check(blaze != null and blaze.global_position.distance_to(far) < 1.2, "which is where it was aimed (%.1f m off)" % (blaze.global_position.distance_to(far) if blaze else -1.0))
	await _wait(8.5)
	check(blaze != null and is_instance_valid(blaze) and blaze.is_burning(), "on bare ground it goes on for twenty seconds, not seven")
	await _cast("throw water", far)
	check(blaze != null and await _until(func() -> bool: return not is_instance_valid(blaze) or not blaze.is_burning(), 3.5), "thrown water puts it out")
	# Stronger, it lights wet things too.
	var wet := _put("paper", near + Vector3(-0.7, 0, 0))
	await _wait(0.5)
	wet.wet()
	await _cast("touch fire", wet.middle())
	await _wait(1.2)
	check(is_instance_valid(wet) and wet.burning < 0.0, "fire only dries a wet paper")
	wet.wet()
	await _cast("touch fire stronger", wet.middle())
	check(await _until(func() -> bool: return not is_instance_valid(wet) or wet.burning >= 0.0, 2.0), "stronger fire lights it, wet as it is")
	# Stronger twice, it melts stone.
	var molten := func() -> bool: return Mound.all.any(func(heap: Mound) -> bool: return heap.is_molten)
	check(not molten.call(), "nothing is molten before")
	await _cast("touch fire fire fire", _ground(MEADOW + Vector2(1.5, -2)))
	check(await _until(molten, 2.0), "fire that is stronger twice melts the ground")


func _water() -> void:
	await _stand(MEADOW)
	var near := _ground(MEADOW + Vector2(0, -2))
	var pail := _put("pail", near)
	await _wait(0.6)
	await _cast("touch water", pail.middle())
	check(await _until(func() -> bool: return pail.litres > 3.0, 2.0), "water by touch fills a pail (%.1f litres in it)" % pail.litres)
	Matter.current.remove(pail)
	for line: Array in [["throw water", 5.0], ["throw water stronger", 15.0], ["throw water water water", 40.0]]:
		var water := Matter.current.water
		var before := water.litres_on_ground() + water.litres_in_air() + water.soaked
		await _cast(line[0], _ground(MEADOW + Vector2(0, -7)))
		await _wait(2.5)
		var came := water.litres_on_ground() + water.litres_in_air() + water.soaked - before
		check(absf(came - (line[1] as float)) < 0.6, "\"%s\" is %d litres (%.1f came)" % [line[0], line[1], came])
	# A bottle of ink is filled from water at their feet.
	await _stand(MEADOW + Vector2(6, 0))
	var ink := _put("ink", _ground(MEADOW + Vector2(6, 0)))
	var inventory := Inventory.current
	inventory.take(ink)
	ink.dips = 3
	var hold_ink := func() -> void:
		if inventory.held() != ink:
			inventory.select(inventory.slots.find(ink))
	hold_ink.call()
	await _wait(0.3)
	check(_hud.act.text != "Fill", "on dry ground a bottle of ink can't be filled (the button says \"%s\")" % _hud.act.text)
	await _cast("touch water", _ground(MEADOW + Vector2(6, -0.7)))
	hold_ink.call()
	check(await _until(func() -> bool: return _hud.act.text == "Fill", 3.0), "with water at their feet it can")
	var button := _hud.act.get_global_rect().get_center()
	_touch(button, true)
	await _wait(0.1)
	_touch(button, false)
	await _wait(0.2)
	check(ink.dips == int(ink.facts.dips), "and then it holds all %d dips again (%d)" % [int(ink.facts.dips), ink.dips])
	inventory.lose(ink)


func _air() -> void:
	# What each wind takes along: leaves at 5 m/s, papers and a chair at 10.
	for line: Array in [["throw air", "leaf", true], ["throw air", "chair", false], ["throw air stronger", "paper", true], ["throw air stronger", "chair", true], ["throw air air air", "fire_basket", false]]:
		await _stand(MEADOW)
		var thing := _put(line[1], _ground(MEADOW + Vector2(0, -4)))
		await _wait(0.8)
		var was := thing.global_position
		await _cast(line[0], was)
		await _wait(3.0)
		var went := thing.global_position.distance_to(was)
		check((went > 0.4) == (line[2] as bool), "\"%s\" %s a %s (%.1f m)" % [line[0], "takes along" if line[2] else "leaves", thing.facts.name.to_lower(), went])
		Matter.current.remove(thing)
	await _stand(MEADOW)
	var candle := _put("candle", _ground(MEADOW + Vector2(0, -2)))
	await _wait(0.5)
	candle.light_up()
	await _cast("touch air", candle.middle())
	check(await _until(func() -> bool: return not candle.lit, 2.0), "air by touch blows a candle out")
	# A light wind feeds a fire, and a hard one blows it out.
	var fire := Matter.current.heat_spot(_ground(MEADOW + Vector2(1.5, -2.5)), Vector3.UP, "soil", 1.0, "", 60.0)
	await _wait(0.5)
	await _cast("touch air", fire.global_position)
	await _wait(1.0)
	check(is_instance_valid(fire) and fire.is_burning() and fire.size > 1.0, "a light wind feeds a fire on the ground")
	await _cast("throw air stronger", fire.global_position)
	await _wait(1.5)
	check(not is_instance_valid(fire) or not fire.is_burning() or Matter.current.blazes.size() > 1, "a hard one blows it out, or drives it on")
	# On yourself it throws you up.
	for line: Array in [["self air", 2.5], ["self air stronger", 4.5], ["self air air air", 8.0]]:
		await _stand(MEADOW)
		var floor_at := _player.global_position.y
		await _cast(line[0])
		var top := floor_at
		for n in 240:
			await physics_frame
			top = maxf(top, _player.global_position.y)
		check(absf(top - floor_at - (line[1] as float)) < 0.45, "\"%s\" is a leap of %s m (%.1f m)" % [line[0], line[1], top - floor_at])
	# Holding Cast, they come down slowly.
	await _stand(MEADOW)
	await _cast("self air air air", Vector3.INF, 2.6)
	check(_player.gliding == false and _player.velocity.y < -3.0 or _player.is_on_floor(), "once Cast is let go they fall as usual")
	await _until(func() -> bool: return _player.is_on_floor(), 4.0)
	await _stand(MEADOW)
	var button := _hud.act.get_global_rect().get_center()
	_pages.put_in_reach(BookPages.made_of(_marks("self air air air")))
	await _wait(0.1)
	_touch(button, true)
	var slowest := 0.0
	for n in 200:
		await physics_frame
		slowest = minf(slowest, _player.velocity.y)
	_touch(button, false)
	check(slowest > -Player.GLIDES - 0.3, "while Cast is held they never fall faster than %.1f m/s (%.1f)" % [Player.GLIDES, -slowest])


func _ice() -> void:
	await _stand(MEADOW)
	var near := _ground(MEADOW + Vector2(0, -2))
	var pail := _put("pail", near)
	pail.set_water(2.0)
	await _wait(0.6)
	await _cast("touch ice", pail.middle())
	check(await _until(func() -> bool: return pail.frozen > 0.0, 2.0), "ice by touch freezes the water in a pail")
	Matter.current.remove(pail)
	var side := _ground(MEADOW + Vector2(1.6, -2))
	await _cast("touch ice", side)
	check(await _until(func() -> bool: return Frost.all.any(func(frost: Frost) -> bool: return frost.global_position.distance_to(side) < 0.6), 2.0), "and lays frost on the ground")
	check(not Mound.all.any(func(heap: Mound) -> bool: return heap is Crystal), "but no crystals")
	# Stronger: crystals to stand on.
	var other := _ground(MEADOW + Vector2(-1.8, -2))
	await _cast("touch ice stronger", other)
	await _wait(1.0)
	var crystals := Mound.all.filter(func(heap: Mound) -> bool: return heap is Crystal)
	check(crystals.size() == 1, "stronger ice makes crystals (%d)" % crystals.size())
	if crystals.size() == 1:
		var crystal: Crystal = crystals[0]
		check(absf(crystal.top - other.y - Crystal.TALL) < 0.1, "1.2 metres tall (%.2f)" % (crystal.top - other.y))
		_player.global_position = Vector3(other.x, crystal.top + 0.3, other.z)
		_player.velocity = Vector3.ZERO
		await _wait(0.8)
		check(absf(_player.global_position.y - crystal.top) < 0.12, "and they hold somebody up (feet %.2f m over the top)" % (_player.global_position.y - crystal.top))
		await _stand(MEADOW)
		await _cast("touch fire", other + Vector3.UP * 0.6)
		check(await _until(func() -> bool: return not is_instance_valid(crystal) or not Mound.all.has(crystal), 3.0), "fire thaws them at once")
	# The sea.
	await _stand(Vector2(QUAY.x, QUAY.z - 1.5), PI, QUAY.y + 0.1)
	var sea := Vector3(QUAY.x, Matter.current.water_top(QUAY + Vector3(0, 0, 6)), QUAY.z + 6.0)
	await _cast("throw ice", sea)
	await _wait(2.0)
	check(Ice.current == null, "ice alone doesn't freeze the sea")
	await _cast("throw ice ice ice", sea)
	check(await _until(func() -> bool: return Ice.current != null and Ice.holds(sea), 4.0), "ice that is stronger twice freezes it thick enough to walk on")


func _lightning() -> void:
	await _stand(MEADOW)
	var lanterns: Array[Thing] = []
	for n in 4:
		lanterns.append(_put("lantern", _ground(MEADOW + Vector2(-2.0 + n * 2.0, -2.2))))
	await _wait(0.8)
	var charged := func() -> int: return lanterns.filter(func(one: Thing) -> bool: return Charge.is_in(one)).size()
	await _cast("touch lightning", _ground(MEADOW + Vector2(0.6, -2.0)))
	await _wait(1.0)
	check(charged.call() == 1 and Charge.is_in(lanterns[1]), "lightning takes the nearest iron and no other (%d struck)" % charged.call())
	await _wait(4.5)
	check(charged.call() == 0, "it stays in the iron for five seconds")
	await _cast("touch lightning stronger", lanterns[0].middle())
	await _wait(1.2)
	check(charged.call() == 4, "stronger, it jumps on three times (%d struck)" % charged.call())
	for one in lanterns:
		Matter.current.remove(one)
	# Of two pieces of iron it takes the taller, even if the other is nearer.
	var low := _put("lantern", _ground(MEADOW + Vector2(0.4, -2.2)))
	var tall := _put("fire_basket", _ground(MEADOW + Vector2(-1.6, -2.6)))
	await _wait(0.8)
	await _cast("touch lightning", _ground(MEADOW + Vector2(0.2, -2.0)))
	await _wait(0.8)
	check(Charge.is_in(tall) and not Charge.is_in(low), "of two pieces of iron it takes the taller")
	Matter.current.remove(low)
	Matter.current.remove(tall)
	# On yourself it is a dash.
	for line: Array in [["self lightning", 6.0], ["self lightning stronger", 12.0], ["self lightning lightning lightning", 18.0]]:
		await _stand(MEADOW)
		var from := _player.global_position
		await _cast(line[0])
		await _wait(0.9)
		var went := Vector2(_player.global_position.x - from.x, _player.global_position.z - from.z)
		check(absf(went.length() - (line[1] as float)) < 0.9 and went.y < 0.0, "\"%s\" is a dash of %s m (%.1f m)" % [line[0], line[1], went.length()])
	# Not through walls.
	await _stand(MEADOW)
	var wall := _ground(MEADOW + Vector2(0, -2.4))
	await _cast("touch earth stronger", wall)
	await _wait(1.5)
	await _cast("self lightning")
	await _wait(0.9)
	check(_player.global_position.z > wall.z + 0.5, "a wall stops it (%.1f m before the middle of the wall)" % (_player.global_position.z - wall.z))


func _nature() -> void:
	await _stand(MEADOW)
	var near := _ground(MEADOW + Vector2(0, -2))
	await _cast("touch nature", near)
	check(await _until(func() -> bool: return Growth.at_spot(near) != null, 2.0), "nature by touch makes the meadow flower")
	check(Shrub.all.is_empty(), "and nothing bigger")
	var left := _ground(MEADOW + Vector2(-1.6, -1.5))
	await _cast("touch nature stronger", left)
	await _wait(1.0)
	check(Shrub.near(left, 0.5, "bush") == 1 and Shrub.near(left, 3.0, "tree") == 0, "stronger, a bush comes up (%d)" % Shrub.near(left, 0.5, "bush"))
	var right := _ground(MEADOW + Vector2(1.7, -1.5))
	await _cast("touch nature nature nature", right)
	await _wait(2.6)
	check(Shrub.near(right, 0.5, "tree") == 1, "stronger twice, a tree (%d)" % Shrub.near(right, 0.5, "tree"))
	# Its trunk is in the way.
	_player.global_position = right + Vector3(0.05, 0.05, 2.0)
	_turn_camera(0.0, -0.2)
	await physics_frame
	Input.action_press("walk_forward", 0.8)
	var nearest := INF
	for n in 100:
		await physics_frame
		nearest = minf(nearest, Vector2(_player.global_position.x - right.x, _player.global_position.z - right.z).length())
	Input.action_release("walk_forward")
	check(nearest > Shrub.TRUNK * 0.8 + 0.25, "nobody walks through its trunk (%.2f m from its middle at the nearest)" % nearest)
	# A tree that comes up where they stand lets them step out of it, and is solid after that.
	await _stand(MEADOW + Vector2(12, 0))
	await _cast("touch nature nature nature", _ground(MEADOW + Vector2(12, -0.4)))
	await _wait(2.8)
	var own: Shrub = null
	for shrub in Shrub.all:
		if shrub.kind == "tree" and shrub.global_position.distance_to(_player.global_position) < 0.8:
			own = shrub
	check(own != null, "touched at their own feet, a tree comes up where they stand")
	if own:
		var trunk := own.global_position
		_player.model.rotation.y = atan2(trunk.x - _player.global_position.x, trunk.z - _player.global_position.z) + PI
		await _walk(_player.global_position.direction_to(trunk) * Vector3(-1, 0, -1), 1.0)
		check(_player.global_position.distance_to(trunk) > 1.5, "they can step out of its trunk (%.1f m off)" % _player.global_position.distance_to(trunk))
		Input.action_press("walk_back", 0.8)
		nearest = INF
		for n in 100:
			await physics_frame
			nearest = minf(nearest, Vector2(_player.global_position.x - trunk.x, _player.global_position.z - trunk.z).length())
		Input.action_release("walk_back")
		check(nearest > Shrub.TRUNK * 0.8 + 0.25 and nearest < 0.75, "and then it is solid for them too (%.2f m from its middle at the nearest)" % nearest)
	# Fire burns a bush down.
	await _stand(MEADOW)
	await _cast("touch fire", left + Vector3.UP * 0.3)
	check(await _until(func() -> bool: return Shrub.near(left, 1.0, "bush") == 0, 6.0), "fire burns the bush down")
	# A plant in a pot flowers, once it has water.
	var pot := _put("plant", _ground(MEADOW + Vector2(0.9, -1.6)))
	await _wait(0.6)
	await _cast("touch nature", pot.middle())
	await _wait(1.0)
	check(not pot.bloomed, "a plant in dry soil doesn't flower")
	await _cast("touch water", pot.middle())
	await _wait(1.5)
	await _cast("touch nature", pot.middle())
	check(await _until(func() -> bool: return pot.bloomed, 2.5), "watered first, it does")


func _earth() -> void:
	for line: Array in [["touch earth", 0.6], ["touch earth stronger", 1.6], ["touch earth earth earth", 3.0]]:
		await _stand(MEADOW)
		var near := _ground(MEADOW + Vector2(0, -2.2))
		var before := Mound.all.size()
		await _cast(line[0], near)
		await _wait(1.6)
		var heap: Mound = Mound.all[-1] if Mound.all.size() > before else null
		check(heap != null and absf(heap.top - near.y - (line[1] as float)) < 0.1, "\"%s\" brings the ground up %s m (%.2f)" % [line[0], line[1], heap.top - near.y if heap else 0.0])
		if heap:
			heap.sink()
		await _wait(0.3)
	for line: Array in [["self earth", 0.6], ["self earth stronger", 1.6], ["self earth earth earth", 3.0]]:
		await _stand(MEADOW + Vector2(6, 0))
		var floor_at := _player.global_position.y
		await _cast(line[0])
		await _wait(1.8)
		check(absf(_player.global_position.y - floor_at - (line[1] as float)) < 0.15, "\"%s\" lifts them %s m (%.2f)" % [line[0], line[1], _player.global_position.y - floor_at])
		for heap: Mound in Mound.all.duplicate():
			heap.sink()
		await _wait(2.2)


func _throws() -> void:
	await _stand(MEADOW)
	var far := _ground(MEADOW + Vector2(0, -9))
	var before := Mound.all.size()
	await _cast("throw wider earth", far)
	await _wait(2.5)
	var heaps := Mound.all.slice(before)
	check(heaps.size() == 3, "thrown wider, three go off at once (%d)" % heaps.size())
	if heaps.size() == 3:
		check((heaps[0] as Mound).global_position.distance_to((heaps[1] as Mound).global_position) > 1.5 and (heaps[1] as Mound).global_position.distance_to((heaps[2] as Mound).global_position) > 3.0, "in a fan")
	for heap: Mound in Mound.all.duplicate():
		heap.sink()
	# Thrown longer, it goes off five times where it landed.
	var water := Matter.current.water
	var was := water.litres_on_ground() + water.litres_in_air() + water.soaked
	await _cast("throw longer water", far)
	await _wait(3.0)
	var early := water.litres_on_ground() + water.litres_in_air() + water.soaked - was
	check(early > 8.0 and early < 12.0, "thrown longer, it has gone off twice after three seconds (%.1f litres)" % early)
	await _wait(8.5)
	var came := water.litres_on_ground() + water.litres_in_air() + water.soaked - was
	check(absf(came - 25.0) < 1.5, "and five times in all (%.1f litres)" % came)
	# What flies leaves from the hand, and leaves nothing behind the detective.
	await _stand(MEADOW)
	var page := BookPages.made_of(_marks("throw air"))
	_pages.put_in_reach(page)
	await _wait(0.1)
	await _look_at(_ground(MEADOW + Vector2(0, -12)))
	var button := _hud.act.get_global_rect().get_center()
	_touch(button, true)
	await _wait(0.25)
	_touch(button, false)
	var flight: Flight = null
	var left_from := Vector3.ZERO
	var hand_off := 0.0
	var strays := 0.0
	var is_down := [false]
	var flew := false
	for n in 90:
		await process_frame
		if not flew:
			for child in Matter.current.get_children():
				if child is Flight:
					flight = child
					flew = true
					flight.landed.connect(func(_hit: Dictionary, _way: Vector3) -> void: is_down[0] = true)
					left_from = LineCast.muzzle(_player)
					hand_off = _player.model.right_hand.global_position.distance_to(left_from)
		elif is_instance_valid(flight) and not is_down[0]:
			strays = maxf(strays, flight.tail().distance_to(left_from))
	check(flew and hand_off < 0.2, "what is thrown leaves from the hand (%.2f m from it)" % hand_off)
	check(flew and is_down[0] and strays < 0.05, "and its trail begins there, not behind the detective (%.2f m off at the most)" % strays)
	Inventory.current.lose(PageCaster.item_of(page))
	await _wait(1.0)
	# Thrown stronger, it flies straight and fast, and further.
	var off := _ground(MEADOW + Vector2(0, -32))
	var blazes := Matter.current.blazes.size()
	await _cast("throw stronger fire", off)
	check(await _until(func() -> bool: return Matter.current.blazes.size() > blazes, 1.6), "thrown stronger, fire is 32 m off in a second and a half")
	await _stand(MEADOW)
	blazes = Matter.current.blazes.size()
	await _cast("throw fire", off)
	await _wait(4.0)
	var landed: Blaze = Matter.current.blazes[-1] if Matter.current.blazes.size() > blazes else null
	check(landed != null and landed.global_position.distance_to(_player.global_position) < 27.0, "without it, it comes down 25 m off (%.1f m)" % (landed.global_position.distance_to(_player.global_position) if landed else -1.0))


func _touches() -> void:
	await _stand(MEADOW)
	var near := _ground(MEADOW + Vector2(0, -2))
	var water := Matter.current.water
	var was := water.litres_on_ground() + water.litres_in_air() + water.soaked
	await _cast("touch longer water", near, 2.5)
	var came := water.litres_on_ground() + water.litres_in_air() + water.soaked - was
	check(came > 14.0, "held, a touch of water goes on (%.1f litres in two and a half seconds)" % came)
	await _wait(1.5)
	var later := water.litres_on_ground() + water.litres_in_air() + water.soaked - was
	check(absf(later - came) < 5.5, "and stops when Cast is let go (%.1f litres more)" % (later - came))
	# Two elements, a beat apart: the water is there first, and then it freezes.
	await _stand(MEADOW + Vector2(8, 0))
	var there := _ground(MEADOW + Vector2(8, -2))
	var hard := func() -> int:
		var count := 0
		for n in 24:
			if water.is_frozen(there + Vector3(0.2 + 0.15 * (n % 3), 0, 0).rotated(Vector3.UP, TAU * n / 24.0)):
				count += 1
		return count
	var page := BookPages.made_of(_marks("touch water water ice"))
	_pages.put_in_reach(page)
	await _wait(0.1)
	await _look_at(there)
	var button := _hud.act.get_global_rect().get_center()
	var before := water.litres_on_ground() + water.litres_in_air() + water.soaked
	_touch(button, true)
	# The water leaves the hand first, and the ice a beat after it.
	await _wait(LineCast.GATHERS + SpellLine.BEAT * 0.5)
	_touch(button, false)
	var poured := water.litres_on_ground() + water.litres_in_air() + water.soaked - before
	check(poured > 10.0 and hard.call() == 0 and Frost.all.is_empty(), "water, then ice: the water is there first (%.0f litres, and none of it hard)" % poured)
	await _wait(1.5)
	check(hard.call() >= 8 and Frost.all.size() == 1, "and a beat later it sets hard (in %d of 24 places round it)" % hard.call())
	Inventory.current.lose(PageCaster.item_of(page))


func _on_self() -> void:
	await _stand(MEADOW)
	var candle := _put("candle", _ground(MEADOW + Vector2(0.9, 0.2)))
	await _wait(0.5)
	await _cast("self fire")
	check(await _until(func() -> bool: return OnSelf.going.has("fire"), 1.5), "fire on yourself is a ring of flame")
	check(await _until(func() -> bool: return candle.lit, 2.0), "which lights a candle beside you")
	check(LastingSpell.all.any(func(spell: LastingSpell) -> bool: return spell.element == "fire" and is_equal_approx(spell.lasts, 10.0)), "it shows as a dial, for ten seconds")
	check(Matter.current.blazes.is_empty(), "and sets nothing on fire")
	await _wait(10.5)
	check(not OnSelf.going.has("fire"), "after that it is gone")
	Matter.current.remove(candle)
	# Soaked.
	var blaze := Matter.current.heat_spot(_ground(MEADOW + Vector2(1.6, 0)), Vector3.UP, "soil", 1.0, "", 60.0)
	await _wait(0.5)
	await _cast("self water")
	await _wait(1.0)
	check(_player.soaked > 15.0, "water on yourself soaks you for twenty seconds (%.0f left)" % _player.soaked)
	check(is_instance_valid(blaze) and blaze.is_burning(), "a fire 1.6 m off burns on")
	await _cast("self water stronger")
	check(await _until(func() -> bool: return not is_instance_valid(blaze) or not blaze.is_burning(), 2.0), "stronger, it puts out every fire within 2 m")
	await _stop_all()
	check(_player.soaked == 0.0, "tapping its dial ends it")
	# Leaves.
	await _cast("self nature")
	await _wait(1.0)
	check(_player.hidden == 1 and _player.is_unseen(), "leaves hide whoever stands still")
	Input.action_press("walk_forward", 0.3)
	await _wait(0.8)
	check(not _player.is_unseen(), "but not once they walk")
	Input.action_release("walk_forward")
	await _stop_all()
	check(_player.hidden == 0, "and not once the leaves are gone")
	await _cast("self nature stronger")
	await _wait(1.0)
	Input.action_press("walk_forward", 0.3)
	await _wait(0.8)
	check(_player.is_unseen(), "stronger, also while they walk slowly")
	Input.action_release("walk_forward")
	Input.action_press("walk_forward", 1.0)
	await _wait(1.2)
	check(not _player.is_unseen(), "but not while they run")
	Input.action_release("walk_forward")


func _ice_feet() -> void:
	await _stand(BEACH)
	var sea := Matter.current.water_top(_ground(BEACH + Vector2(0, 30)))
	# Which way the sea is from this beach.
	var way := Vector3.ZERO
	for turn in 16:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0)
		var spot := _player.global_position + out * 14.0
		if _island.height_at(spot.x, spot.z) < sea - 1.0:
			way = out
			break
	check(way != Vector3.ZERO, "the sea is near this beach")
	await _cast("self ice")
	await _wait(0.8)
	await _walk(way, 6.0)
	var feet := _player.global_position
	check(_island.height_at(feet.x, feet.z) < sea - 0.8, "they have walked out over deep water (%.1f m deep)" % (sea - _island.height_at(feet.x, feet.z)))
	check(Ice.current != null and feet.y > sea - 0.2, "on ice that formed under their feet (%.2f m over the sea)" % (feet.y - sea))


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


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _island.height_at(at.x, at.y), at.y)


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

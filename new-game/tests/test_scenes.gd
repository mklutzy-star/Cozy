extends "res://tests/in_town.gd"
## Plays what the seven elements have to be able to do alone: small scenes in the real town,
## with pages from the real book and the real Cast button, and checks what comes of each.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd            all of them
## godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd -- 4 9     only these two
##
## A line is written as its marks, as in DebugMenu.PAGES: "throw fire stronger".

var _scenes: Array[Array] = [
	["Fire lights what burns, and water puts it out", _fire],
	["Water: five, fifteen and forty litres", _water],
	["Air moves things, and throws you up", _air],
	["Ice: frost, crystals to stand on, and the sea", _ice],
	["Lightning finds iron, jumps on, and takes you along", _lightning],
	["Nature: flowers, bushes and a tree", _nature],
	["Earth: a step, a wall, and up to a window", _earth],
	["Throw: a fan of three, five times over, and straight", _throws],
	["Touch that goes on, and two elements that gather and land as one", _touches],
	["On yourself: a ring of flame, soaked, and leaves", _on_self],
	["On yourself: ice under your feet", _ice_feet],
	["Joined: whatever is in the line, one shot leaves the hand", _one_shot],
	["Mixes with fire: steam, meltwater, lava, blast, fire wave, wildfire", _mixes_of_fire],
	["Mixes with water: rain, a beanstalk, live water, an ice sheet, mud", _mixes_of_water],
	["Mixes with air and ice: storms, snow, pollen, winter sleep, floating iron, split stone", _mixes_of_air_and_ice],
	["Mixes with lightning, nature and earth: mushrooms, a magnet stone, a living wall", _mixes_of_the_ground],
	["What is there already meets what comes", _meetings],
	["What a mix has left does what is written for it", _leftovers],
	["What a mix has left does what is written for it, on wet ground", _wet_leftovers],
	["What stands there counts by its tags: a tree, herbs, a tub, a grate, a lamp", _by_tags],
	["Fire and lightning on what is left: lava bombs, brick, a wall of glass, a bridge, a rainbow", _fire_on_what_is_left],
	["Ice and lightning on what is left: a rail, footprints, a lamp, gold shells, fairy lights", _ice_and_lightning_on_what_is_left],
	["The other four on what is left: a geyser, a whirlwind, sails, a compass", _wind_and_water_on_what_is_left],
	["Nature on what is left: mushroom steps, and a door of leaves through a wall", _nature_on_what_is_left],
	["Lava meets the other elements: it boils over, sparks, black stone, black glass, black soil, a volcano", _on_lava],
	["Mud meets the other elements: a bog, dust, hard ground, a root of glass, a field", _on_mud],
	["A sheet of ice meets the other elements: a flood, thick ice, a sweep, frost flowers, grit", _on_an_ice_sheet],
	["Snow meets the other elements: a blizzard, blocks, snowdrops, a snowball", _on_snow],
	["Live water and steam meet the other elements: arcs, reeds that glow, a hot draught, warm rain, fog, a hothouse", _on_live_water_and_steam],
	["A rain cloud meets the other elements, and is aimed at in the sky: a cloudburst, on its way, petals, mud", _on_a_rain_cloud],
	["A storm meets the other elements: fire, live rain, hail on a window, the great strike, a ring, a stone", _on_a_storm_cloud],
	["A whirl of sand meets the other elements: wide, still, dry lightning, a dune, buried", _on_a_sandstorm],
	["A magnet stone meets the other elements: it lets go, whirls, hovers, pulls twice as far, holds fast, pushes away", _on_a_magnet_stone],
	["Iron in the air meets the other elements: it drops, is iced over, stays, is shot, comes along, slams down", _on_floating_iron],
]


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
	# Wind that comes to a fire on the ground takes it along: air and fire are a wave of flame.
	var fire := Matter.current.heat_spot(_on_earth(_ground(MEADOW + Vector2(1.0, -2.0))), 1.0, "", 60.0)
	var ahead := _put("paper", _ground(MEADOW + Vector2(1.0, -2.0) + Vector2(1.0, -2.0).normalized() * 5.0))
	await _wait(0.5)
	await _cast("touch air", fire.global_position)
	check(await _until(func() -> bool: return not is_instance_valid(ahead) or ahead.burning >= 0.0, 2.0), "wind on a fire on the ground rolls it on, and it lights a paper 5 m further")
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
					flight.landed.connect(func(_met: Dictionary, _way: Vector3) -> void: is_down[0] = true)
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
	# Two elements gather one after the other, and land in the same moment.
	await _stand(MEADOW + Vector2(8, 0))
	var there := _ground(MEADOW + Vector2(8, -2))
	var page := BookPages.made_of(_marks("touch water water ice"))
	_pages.put_in_reach(page)
	await _wait(0.1)
	await _look_at(there)
	var button := _hud.act.get_global_rect().get_center()
	var before := _litres()
	_touch(button, true)
	await _wait(LineCast.GATHERS + SpellLine.BEAT * 0.5)
	_touch(button, false)
	check(_litres() - before < 0.1 and Frost.all.is_empty(), "water, then ice: while the ice gathers, the water waits in the hand (%.1f litres)" % (_litres() - before))
	await _wait(SpellLine.BEAT * 0.5 + 0.2)
	check(_litres() - before > 10.0, "then both land at once (%.0f litres)" % (_litres() - before))
	await _wait(1.3)
	check(_hard_at(there) >= 8, "and that is a sheet of ice (in %d of 24 places round it)" % _hard_at(there))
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
	var blaze := Matter.current.heat_spot(_on_earth(_ground(MEADOW + Vector2(1.6, 0))), 1.0, "", 60.0)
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


# --- Two elements and more -------------------------------------------------------------------

func _one_shot() -> void:
	await _stand(_field(0))
	var far := _ground(_field(0) + Vector2(0, -7))
	var was := _litres()
	var flown := await _flown("throw fire water", far)
	check(flown.size() == 1 and flown[0].element == "fire" and flown[0].with == ["water"], "fire and water leave the hand as one shot, which shows both: %s" % [flown])
	check(await _until(func() -> bool: return _cloud_at(far) == "steam", 3.0), "and that is steam where it lands")
	check(Matter.current.blazes.is_empty() and _litres() - was < 0.1, "with no fire and no water left over (%d fires, %.1f litres)" % [Matter.current.blazes.size(), _litres() - was])
	# Lightning has no way of its own.
	await _stand(_field(1))
	far = _ground(_field(1) + Vector2(0, -7))
	flown = await _flown("throw lightning water", far)
	check(flown.size() == 1 and flown[0].element == "water" and flown[0].with == ["lightning"], "lightning rides on the water: %s" % [flown])
	check(await _until(func() -> bool: return LiveWater.at_spot(far) != null, 4.0), "and the water that lands is live")
	# Wider: three shots, and each is the whole mix.
	await _stand(_field(2))
	far = _ground(_field(2) + Vector2(0, -6))
	flown = await _flown("throw wider water earth", far)
	check(flown.size() == 3 and flown.all(func(one: Dictionary) -> bool: return one.with == ["earth"]), "thrown wider, three shots leave, each with both in it (%d)" % flown.size())
	await _wait(2.5)
	var muddy := 0
	for turn: float in [-LineCast.FAN_TURN, 0.0, LineCast.FAN_TURN]:
		var from := LineCast.muzzle(_player)
		var out := from + (far - from).rotated(Vector3.UP, turn)
		muddy += int(_wet_at(_ground(Vector2(out.x, out.z)), true) > 0)
	check(muddy == 3, "and each makes mud (%d of 3)" % muddy)
	# Longer: the whole mix goes off again and again.
	await _stand(_field(3))
	far = _ground(_field(3) + Vector2(0, -7))
	var times: int = Cards.how("throw").time.again
	var bangs := [0]
	var count := func(_centre: Vector3, _near: float, wind: Vector3) -> void: bangs[0] += int(wind.y > 5.0)
	Matter.current.blown.connect(count)
	await _cast("throw longer fire lightning", far)
	await _wait(times * SpellLine.AGAIN_EVERY + 1.5)
	Matter.current.blown.disconnect(count)
	check(bangs[0] == times, "thrown longer, the whole mix goes off five times (%d)" % bangs[0])
	# Three elements: one shot, and where it lands the steps come one after the other.
	await _stand(_field(4))
	far = _ground(_field(4) + Vector2(0, -7))
	flown = await _flown("throw fire earth water", far)
	check(flown.size() == 1 and flown[0].with == ["earth", "water"], "three elements are one shot too: %s" % [flown])
	check(await _until(func() -> bool: return Mound.molten_at(far) != null, 3.0), "first there is lava")
	check(await _until(func() -> bool: return Mound.molten_at(far) == null and _cloud_at(far) == "steam", 1.0), "and a moment later it is stone, in a cloud of steam")
	# On yourself: one thing, once.
	await _stand(_field(5))
	await _cast("self fire water")
	await _wait(0.4)
	check(_cloud_at(_player.global_position) == "steam" and OnSelf.going.is_empty(), "on yourself, fire and water are steam round you and nothing else")
	Input.action_press("walk_forward", 1.0)
	await _wait(0.2)
	check(_player.is_unseen(), "which hides you, even as you run")
	await _wait(1.6)
	Input.action_release("walk_forward")
	check(not _player.is_unseen(), "until you are out of it")


func _mixes_of_fire() -> void:
	# Steam.
	var at := await _mix(0, "touch fire water")
	check(_cloud_at(at) == "steam", "Steam: a white cloud")
	check(await _until(func() -> bool: return Cloud.over(at) == null, 9.5), "which is gone after eight seconds")
	# Meltwater.
	var was := _litres()
	at = await _mix(1, "touch fire ice")
	await _wait(0.6)
	check(absf(_litres() - was - 5.0) < 0.6, "Meltwater: the ice of the spell comes down as warm water (%.1f litres)" % (_litres() - was))
	at = await _mix(2, "touch ice stronger")
	await _wait(0.6)
	var crystal := Mound.at_spot(at)
	check(crystal is Crystal, "crystals stand there")
	await _cast("touch fire ice", at)
	await _wait(0.6)
	check(Mound.at_spot(at) == null, "and it takes those too")
	# Lava.
	await _stand(_field(3))
	at = _ground(_field(3) + Vector2(0, -2))
	var paper := _put("paper", at + Vector3(0.75, 0, 0))
	await _wait(0.4)
	await _cast("touch fire earth", at)
	check(await _until(func() -> bool: return Mound.molten_at(at) != null, 1.0), "Lava: the ground melts")
	check(await _until(func() -> bool: return not is_instance_valid(paper) or paper.burning >= 0.0, 3.0), "and lights a paper that lies in it")
	await _wait(10.0)
	check(Mound.molten_at(at) == null and Mound.at_spot(at) != null, "ten seconds later it is stone")
	# Blast.
	await _stand(_field(4))
	at = _ground(_field(4) + Vector2(0, -2.2))
	var pail := _put("pail", at + Vector3(1.1, 0, -0.4))
	var jug := _put("jug", at + Vector3(-1.0, 0, -0.6))
	jug.facts.tags = jug.facts.tags + ["cracked"]
	await _wait(0.6)
	var stood := pail.global_position
	await _cast("touch fire lightning", at)
	await _wait(1.5)
	check(pail.global_position.distance_to(stood) > 1.0, "Blast: it throws a pail off (%.1f m)" % pail.global_position.distance_to(stood))
	check(not is_instance_valid(jug) or jug.is_queued_for_deletion(), "it breaks a jug that has a crack in it")
	check(Acts.burning_at(at, 0.6) != null, "and the ground burns for a moment")
	await _wait(3.5)
	check(Acts.burning_at(at, 0.6) == null, "for four seconds, not for twenty")
	var door := _a_door()
	var spot := Acts.Spot.new().put({position = door.at})
	spot.world = _town
	spot.caster = _player
	spot.of.assign(["fire", "lightning"])
	Acts.react(Seven.mixes().Blast, spot)
	check(door.leaf.is_open, "a door beside it flies open")
	# Fire wave.
	await _stand(_field(5))
	at = _ground(_field(5) + Vector2(0, -2))
	paper = _put("paper", _ground(_field(5) + Vector2(0, -8)))
	var beside := _put("paper", _ground(_field(5) + Vector2(3, -6)))
	var behind := _put("paper", _ground(_field(5) + Vector2(0, 2.2)))
	await _wait(0.4)
	await _cast("touch fire air", at)
	check(await _until(func() -> bool: return not is_instance_valid(paper) or paper.burning >= 0.0, 2.0), "Fire wave: it rolls on and lights a paper 6 m further")
	await _wait(0.6)
	check(is_instance_valid(beside) and beside.burning < 0.0 and is_instance_valid(behind) and behind.burning < 0.0, "and none that lies beside its way, or behind you")
	# Wildfire, where something grows and where nothing does.
	await _stand(_field(6))
	at = _ground(_field(6) + Vector2(0, -2))
	for off: Vector3 in [Vector3.ZERO, Vector3(2.0, 0, -0.6), Vector3(-1.6, 0, -1.8)]:
		await _cast("touch nature", at + off)
	await _wait(1.5)
	var grew := Growth.around(at, 3.0).size()
	await _cast("touch fire nature", at)
	await _wait(4.0)
	check(grew == 3 and Growth.around(at, 3.0).is_empty(), "Wildfire: it runs from plant to plant until none is left (%d before, %d after)" % [grew, Growth.around(at, 3.0).size()])
	check(Cover.at_spot(at, "ash") != null, "and leaves ash")
	at = await _mix(7, "touch nature fire")
	check(await _until(func() -> bool: return Growth.at_spot(at) != null, 0.5) and await _until(func() -> bool: return Growth.at_spot(at) == null, 3.0), "on bare ground its own plants come up and burn")


func _mixes_of_water() -> void:
	# Rain.
	await _stand(_field(0))
	var at := _ground(_field(0) + Vector2(0, -2.3))
	var fire := Matter.current.heat_spot(_on_earth(at + Vector3(1.0, 0, 0)), 1.0, "", 60.0)
	await _wait(0.3)
	await _cast("touch water air", at)
	check(_cloud_at(at) == "rain cloud", "Rain: a cloud hangs over it")
	var was := _litres()
	await _wait(3.0)
	check(_litres() - was > 2.0 and _litres() - was < 4.0, "it rains a litre a second (%.1f in three)" % (_litres() - was))
	check(not is_instance_valid(fire) or not fire.is_burning(), "and puts out a fire")
	var cloud := Cloud.all[0]
	var from := cloud.global_position
	await _wait(3.0)
	check(cloud.global_position.x - from.x > 0.7, "the wind takes it along (%.1f m in three seconds)" % (cloud.global_position.x - from.x))
	# A beanstalk on soil, great leaves on water, and the plants in pots.
	at = await _mix(1, "touch water nature")
	await _wait(3.0)
	var stalk := Beanstalk.at_spot(at)
	check(stalk != null and absf(stalk.up - 7.0) < 0.5, "Beanstalk: a stalk of 7 m (%.1f)" % (stalk.up if stalk else 0.0))
	await _stand(_field(2))
	at = _ground(_field(2) + Vector2(0, -2))
	var pot := _put("plant", at)
	await _wait(0.6)
	await _cast("touch water nature", pot.middle())
	check(await _until(func() -> bool: return pot.bloomed, 2.5), "a plant in a pot flowers at once, dry as it was")
	# Live water.
	await _stand(_field(3))
	at = _ground(_field(3) + Vector2(0, -2))
	var lantern := _put("lantern", at + Vector3(0.25, 0, 0))
	await _wait(0.5)
	await _cast("touch water lightning", at)
	await _wait(1.6)
	check(LiveWater.at_spot(at) != null, "Live water: the lightning stays in it")
	check(Charge.is_in(lantern), "and in the iron that stands in it")
	await _wait(10.5)
	check(LiveWater.at_spot(at) == null and _litres_at(at) > 1.0, "ten seconds later it is plain water (%.1f litres)" % _litres_at(at))
	# An ice sheet.
	at = await _mix(4, "touch water ice")
	await _wait(1.6)
	check(_hard_at(at) >= 6, "Ice sheet: the water sets hard (in %d of 24 places)" % _hard_at(at))
	check(not Mound.at_spot(at) is Crystal, "flat, without crystals")
	# Mud.
	at = await _mix(5, "touch water earth")
	await _wait(1.5)
	check(_wet_at(at, true) >= 6, "Mud: soil in water (in %d of 24 places)" % _wet_at(at, true))
	_player.global_position = at + Vector3(0, 0.05, 1.1)
	_turn_camera(0.0, -0.2)
	await _walk(Vector3(0, 0, -1), 4.5, 0.3)
	await _walk(Vector3(0, 0, 1), 4.5, 0.3)
	var kept := 0
	for child in Matter.current.water.get_children():
		if child is MudPrints:
			kept += (child as MudPrints).multimesh.visible_instance_count
	check(kept >= 2, "and it keeps footprints (%d)" % kept)
	# On the sea.
	await _stand(Vector2(QUAY.x, QUAY.z - 1.5), PI, QUAY.y + 0.1)
	var sea := Vector3(QUAY.x, Matter.current.water_top(QUAY + Vector3(0, 0, 6)), QUAY.z + 6.0)
	await _cast("throw water ice", sea)
	check(await _until(func() -> bool: return Ice.current != null and Ice.holds(sea), 4.0), "thrown on the sea, water and ice freeze it thick enough to walk on")
	await _stop_all()
	sea.z += 3.0
	await _cast("throw nature water", sea)
	await _wait(2.5)
	var leaf := Matter.current.ray(sea + Vector3(0, 2, 0) + Vector3(cos(sea.x), 0, sin(sea.x)) * 1.2, sea + Vector3(0, -0.5, 0) + Vector3(cos(sea.x), 0, sin(sea.x)) * 1.2, Matter.GROUND)
	check(leaf and absf(leaf.position.y - sea.y) < 0.15, "and nature and water are leaves there that carry a person")


func _mixes_of_air_and_ice() -> void:
	# A thunderstorm.
	await _stand(_field(0))
	var at := _ground(_field(0) + Vector2(0, -2.3))
	var basket := _put("fire_basket", at + Vector3(1.2, 0, -0.5))
	await _wait(0.5)
	await _cast("touch air lightning", at)
	check(_cloud_at(at) == "storm cloud", "Thunderstorm: a dark cloud")
	check(await _until(func() -> bool: return Charge.is_in(basket), 2.0), "which strikes the tallest iron under it")
	Matter.current.remove(basket)
	# A sandstorm.
	await _stand(_field(1))
	at = _ground(_field(1) + Vector2(0, -2.3))
	var leaf := _put("leaf", at + Vector3(0.5, 0, 0))
	await _wait(0.4)
	var lay := leaf.global_position
	await _cast("touch air earth", at)
	check(_cloud_at(at) == "sandstorm", "Sandstorm: a whirl of sand")
	await _wait(2.0)
	check(not is_instance_valid(leaf) or leaf.global_position.distance_to(lay) > 0.3, "it takes a leaf round with it")
	_player.global_position = at + Vector3.UP * 0.1
	await _wait(0.3)
	check(_player.is_unseen(), "and nobody sees who stands in it")
	check(await _until(func() -> bool: return Cover.at_spot(at, "dust") != null, 13.0), "it settles as dust")
	# Snow.
	await _stand(_field(2))
	at = _ground(_field(2) + Vector2(0, -2.3))
	var fire := Matter.current.heat_spot(_on_earth(at + Vector3(0.7, 0, 0)), 1.0, "", 60.0)
	await _wait(0.3)
	await _cast("touch air ice", at)
	await _wait(2.0)
	var snow := Cover.at_spot(at, "snow")
	check(snow != null, "Snow: it lies on the ground")
	check(not is_instance_valid(fire) or not fire.is_burning(), "and puts out a fire")
	_player.global_position = at + Vector3(0, 0.05, 1.1)
	await _walk(Vector3(0, 0, -1), 2.4, 0.3)
	var pressed := 0
	for x in Cover.SIDE:
		for y in Cover.SIDE:
			pressed += int(snow != null and snow._picture.get_pixel(x, y).r < 0.5)
	check(pressed > 20, "it keeps footprints (%d squares pressed down)" % pressed)
	# Pollen.
	await _stand(_field(3))
	at = _ground(_field(3) + Vector2(0, -2.3))
	var candle := _put("candle", at + Vector3(0.3, 0, 0))
	await _wait(0.4)
	await _cast("touch air nature", at)
	check(_cloud_at(at) == "pollen", "Pollen: gold dust in the air")
	await _wait(1.0)
	check(Stuck.is_on(candle, "gold"), "which sticks to a candle")
	# Winter sleep.
	at = await _mix(4, "touch ice nature")
	await _wait(1.6)
	var plants := Growth.around(at, 0.4)
	check(not plants.is_empty() and plants.all(func(plant: Growth) -> bool: return plant.asleep), "Winter sleep: its plants stop, white all over (%d)" % plants.size())
	# Floating iron.
	await _stand(_field(5))
	at = _ground(_field(5) + Vector2(0, -2.3))
	var lantern := _put("lantern", at)
	var chair := _put("chair", at + Vector3(1.0, 0, 0))
	await _wait(0.6)
	lay = lantern.global_position
	var chair_lay := chair.global_position
	await _cast("touch ice lightning", lantern.middle())
	await _wait(2.5)
	check(absf(lantern.global_position.y - lay.y - 1.0) < 0.15, "Floating iron: a lantern hangs a metre up (%.2f)" % (lantern.global_position.y - lay.y))
	check(chair.global_position.distance_to(chair_lay) < 0.2, "and a wooden chair stays where it is")
	await _wait(19.0)
	check(lantern.global_position.y - lay.y < 0.1, "twenty seconds later it is down again (%.2f)" % (lantern.global_position.y - lay.y))
	# Split stone, and what happens where there is no stone.
	at = await _mix(6, "touch earth stronger")
	await _wait(1.4)
	var before := Mound.all.size()
	await _cast("touch ice earth", at + Vector3.UP * 0.8)
	await _wait(1.2)
	var halves := Mound.all.filter(func(half: Mound) -> bool: return Vector2(half.global_position.x - at.x, half.global_position.z - at.z).length() < 1.2)
	check(Mound.all.size() == before + 1 and halves.size() == 2, "Split stone: a stone is two halves (%d)" % halves.size())
	if halves.size() == 2:
		check(halves.all(func(half: Mound) -> bool: return absf(half.global_position.y - at.y) < 0.15), "both stand as high as the stone did")
		check((halves[0] as Mound).global_position.distance_to((halves[1] as Mound).global_position) > 0.6, "with a gap between them (%.2f m from middle to middle)" % (halves[0] as Mound).global_position.distance_to((halves[1] as Mound).global_position))
	at = await _mix(7, "touch ice earth")
	await _wait(1.2)
	check(not Frost.all.filter(func(frost: Frost) -> bool: return frost.global_position.distance_to(at) < 1.0).is_empty() and Mound.at_spot(at) != null, "on bare ground there is nothing to split, so the frost comes and the ground rises, each alone")


func _mixes_of_the_ground() -> void:
	# Mushrooms.
	var at := await _mix(0, "touch lightning nature")
	await _wait(1.5)
	var ring := Mushrooms.at_spot(at)
	check(ring != null and ring.many >= 5, "Mushrooms: five or six (%d)" % (ring.many if ring else 0))
	_player.global_position = at + Vector3.UP * 3.0
	_player.velocity = Vector3.ZERO
	var thrown := 0.0
	for n in 150:
		await physics_frame
		thrown = maxf(thrown, _player.velocity.y)
	check(thrown > 6.0, "whoever comes down on one is thrown up (%.1f m/s)" % thrown)
	# A magnet stone.
	await _stand(_field(1))
	at = _ground(_field(1) + Vector2(0, -2.3))
	var lantern := _put("lantern", at + Vector3(2.4, 0, -1.0))
	var besom := _put("besom", at + Vector3(-1.8, 0, -0.8))
	await _wait(0.6)
	var lay := besom.global_position
	await _cast("touch lightning earth", at)
	await _wait(3.0)
	var stone := Mound.at_spot(at)
	check(stone != null and stone.what == "magnet stone", "Magnet stone: a stone comes up")
	check(Vector2(lantern.global_position.x - at.x, lantern.global_position.z - at.z).length() < 1.1, "iron from 2.6 m off comes to it (%.1f m)" % Vector2(lantern.global_position.x - at.x, lantern.global_position.z - at.z).length())
	check(besom.global_position.distance_to(lay) < 0.2, "and a besom of wood and straw doesn't")
	await _stop_all()
	check(stone.what == "earth" and not lantern.freeze, "when its time is up it is a plain stone and lets go")
	# A living wall.
	at = await _mix(2, "touch nature earth")
	await _wait(2.2)
	stone = Mound.at_spot(at)
	var on_it := Growth.around(at + Vector3.UP * 0.4, 0.9).filter(func(plant: Growth) -> bool: return plant.holds_wall)
	check(stone != null and stone.what == "living wall" and on_it.size() >= 2, "Living wall: a stone with plants all over (%d patches)" % on_it.size())
	for n in Mound.MOST + 2:
		var more := Mound.new()
		more.position = _ground(_field(3) + Vector2(n * 0.1, 0))
		_town.add_child(more)
	await _wait(2.0)
	check(Mound.all.has(stone), "and it stays for good, however many come after it")


func _meetings() -> void:
	# Two casts, one after the other: the second meets what the first has left.
	var at := await _mix(0, "touch water")
	await _wait(0.8)
	await _cast("touch lightning", at)
	await _wait(0.5)
	check(LiveWater.at_spot(at) != null, "lightning on wet ground is live water")
	await _cast("touch earth", at)
	await _wait(0.6)
	check(LiveWater.at_spot(at) == null and _litres_at(at) > 1.0, "earth takes the lightning out of it, and the water stays")
	at = await _mix(1, "touch nature")
	await _wait(1.5)
	await _cast("touch ice", at)
	await _wait(1.0)
	check(Growth.at_spot(at) != null and Growth.at_spot(at).asleep, "ice on flowers puts them to sleep")
	await _cast("touch fire", at)
	await _wait(1.5)
	check(Growth.at_spot(at) != null and not Growth.at_spot(at).asleep, "and fire wakes them")
	at = await _mix(2, "touch fire earth")
	await _wait(0.6)
	await _cast("touch water", at)
	await _wait(1.0)
	check(Mound.molten_at(at) == null and Mound.at_spot(at) != null and _cloud_at(at) == "steam", "water on lava: stone at once, and steam")
	# What a mix leaves meets what was there before it.
	at = await _mix(3, "touch water water")
	await _wait(0.8)
	var was := _litres_at(at)
	await _cast("touch fire lightning", at)
	await _wait(0.8)
	check(_cloud_at(at) == "steam" and _litres_at(at) < was - 2.0, "a blast on a puddle: the fire that it leaves makes steam of the water (%.1f litres before, %.1f after)" % [was, _litres_at(at)])
	# Lightning goes through the whole of a puddle, and into the iron at its far end.
	at = await _mix(4, "touch water water")
	await _wait(1.2)
	var far_end := at
	for place in Matter.current.water.pool(at):
		if place.distance_to(at) > far_end.distance_to(at):
			far_end = place
	var lantern := _put("lantern", far_end)
	await _wait(0.5)
	await _cast("touch lightning", at)
	await _wait(1.2)
	check(far_end.distance_to(at) > 1.0 and Charge.is_in(lantern), "lightning runs through all of a puddle, into a lantern %.1f m off" % far_end.distance_to(at))


## The leftovers' own lines that are in the game.
func _leftovers() -> void:
	var at := await _mix(4, "touch water ice")
	await _wait(1.4)
	await _cast("touch ice", at)
	await _wait(0.8)
	check(Mound.at_spot(at) is Crystal, "Crystals: ice on a sheet of ice")
	at = await _mix(5, "touch air ice")
	await _wait(3.5)
	var was := _litres_at(at)
	await _cast("touch fire", at)
	await _wait(1.6)
	check(Cover.at_spot(at, "snow") == null and _litres_at(at) > was + 2.0, "Thaw: fire on snow leaves water (%.1f litres)" % (_litres_at(at) - was))
	at = await _mix(6, "touch air ice")
	await _wait(3.5)
	await _cast("touch water", at)
	await _wait(1.6)
	check(_hard_at(at) >= 6, "Ice crust: water on snow sets hard (in %d of 24 places)" % _hard_at(at))
	at = await _mix(7, "touch water air")
	await _cast("touch ice", at)
	await _wait(0.3)
	check(_cloud_at(at) == "snow", "Snow cloud: ice in a rain cloud")
	at = await _mix(8, "touch water air")
	await _cast("touch lightning", at)
	await _wait(0.3)
	check(_cloud_at(at) == "storm cloud", "Thunder: lightning in a rain cloud")
	at = await _mix(9, "touch fire water")
	await _cast("touch lightning", at)
	await _wait(0.3)
	check(_cloud_at(at) == "storm cloud", "Thunderhead: lightning in steam")
	at = await _mix(10, "touch fire water")
	await _cast("touch ice", at)
	await _wait(1.8)
	check(Cover.at_spot(at, "snow") != null, "Snowfall: ice in steam")
	at = await _mix(13, "touch water nature")
	await _wait(2.6)
	await _cast("touch water", at)
	await _wait(3.0)
	var stalk := Beanstalk.at_spot(at)
	check(stalk != null and stalk.up > 11.0, "Up and up: a beanstalk that is watered (%.1f m)" % (stalk.up if stalk else 0.0))
	at = await _mix(14, "touch lightning nature")
	await _wait(1.4)
	await _cast("touch water", at)
	await _wait(1.6)
	check(Mushrooms.at_spot(at) != null and Mushrooms.at_spot(at).many == 1 and Mushrooms.at_spot(at).tall > 4.5, "Tall as a house: one mushroom of 5 m")


func _wet_leftovers() -> void:
	var at := await _mix(11, "touch air earth")
	await _cast("touch water", at)
	await _wait(1.2)
	check(_wet_at(at, true) >= 4, "Falls as mud: water in a sandstorm (in %d of 24 places)" % _wet_at(at, true))
	at = await _mix(12, "touch water earth")
	await _wait(1.2)
	var was := _litres_at(at)
	await _cast("touch earth", at)
	await _wait(0.6)
	check(was > 2.0 and _litres_at(at) < 0.4, "Firm ground: earth on mud dries it (%.1f litres before, %.1f after)" % [was, _litres_at(at)])
	at = await _mix(15, "touch water lightning")
	await _wait(1.2)
	var pail := _put("pail", at + Vector3(1.2, 0, -0.5))
	await _wait(0.4)
	var stood := pail.global_position
	await _cast("touch fire", at)
	await _wait(1.2)
	check(pail.global_position.distance_to(stood) > 0.6 and _cloud_at(at) == "steam", "Hot bang: fire on live water (a pail flies %.1f m)" % pail.global_position.distance_to(stood))
	at = await _mix(16, "touch water lightning")
	await _wait(1.2)
	await _cast("touch air", at)
	await _wait(0.4)
	check(_cloud_at(at) == "storm cloud" and LiveWater.at_spot(at) == null, "Storm rising: air on live water")
	at = await _mix(17, "touch water lightning")
	await _wait(1.2)
	was = _litres_at(at)
	await _cast("touch water", at)
	await _wait(1.0)
	check(LiveWater.at_spot(at) != null and _litres_at(at) > was + 2.0, "Runs on: more water, and all of it live")


## Nothing in here asks what a thing is called. Whatever is a plant is Nature, whatever
## burns is Fire, whatever holds water is Water, and all the rest is nothing.
func _by_tags() -> void:
	var tree := _hit_on_island(true)
	check(await _makes("fire", tree) == "Wildfire" and Acts.burning_at(tree.position, 0.4) != null, "fire on a tree is a wildfire, and the tree burns where it was hit")
	await _tidy()
	check(await _makes("air", tree) == "Pollen", "wind in a tree is pollen")
	await _tidy()
	check(await _makes("lightning", tree) == "Mushrooms" and not _nodes_of(Mushrooms).is_empty() and (_nodes_of(Mushrooms)[0] as Node3D).global_position.y < tree.position.y, "lightning in a tree brings mushrooms up at its foot")
	await _tidy()
	check(await _makes("earth", tree) == "Living wall" and Mound.all.size() == 1, "earth on a tree is one living wall (%d stones)" % Mound.all.size())
	await _tidy()
	var herbs := _hit_on("herb_bed")
	check(await _makes("fire", herbs) == "Wildfire" and Acts.burning_at(herbs.position, 0.4) != null, "a bed of herbs burns too")
	await _tidy()
	check(await _makes("water", herbs) == "Beanstalk" and Beanstalk.at_spot(herbs.position) != null, "and with water a beanstalk grows out of it")
	await _tidy()
	var tub := _hit_on("washtub")
	check(await _makes("fire", tub) == "Steam", "fire on a tub of water is steam")
	await _tidy()
	check(await _makes("lightning", tub) == "Live water" and LiveWater.at_spot(tub.position) != null, "lightning in it makes that water live")
	await _tidy()
	# A grate has a fire in it that runs with the wind. A lamp has a small flame.
	var grate := _hit_on("grate")
	check(await _makes("air", grate) == "Fire wave", "wind in a grate drives its fire out")
	await _tidy()
	check(await _makes("water", grate) == "Steam" and _piece("grate").lit == false, "water in it is steam, and it is out")
	await _tidy()
	var candles := _hit_on("candle_standard")
	_light("candle_standard")
	check(await _makes("air", candles) == "" and not _piece("candle_standard").lit, "wind blows candles out, and that is all")
	_light("candle_standard")
	check(await _makes("water", candles) == "Steam", "but a candle is fire, and water on it is steam")
	await _tidy()
	_light("wall_lamp")
	check(await _makes("air", _hit_on("wall_lamp")) == "" and _piece("wall_lamp").lit, "a lamp with glass round its flame burns on in the wind")
	# What is none of the seven.
	var nothing := {
		"a boulder": _hit_on_island(false),
		"a wooden chair": _hit_on("chair"),
		"the roof of a house": _hit_on_block("clay"),
	}
	for what: String in nothing:
		var mixed := Seven.elements().filter(func(_element: String) -> bool: return Acts.there(_spot(nothing[what])) != "")
		check(not (nothing[what] as Dictionary).is_empty() and mixed.is_empty(), "%s counts as nothing %s" % [what, Matter.current.tags_on(nothing[what])])
	# A chair that is loose and on fire is a thing, and no fire to make steam of.
	await _stand(MEADOW)
	var chair := _put("chair", _ground(MEADOW + Vector2(0, -2)))
	await _wait(0.5)
	Matter.current.heat(chair)
	Matter.current.heat(chair)
	check(chair.burning >= 0.0 and Acts.there(_spot({position = chair.middle(), normal = Vector3.UP, collider = chair})) == "", "a loose chair that burns counts as nothing either")
	Matter.current.remove(chair)
	# Ground that comes up through boards is earth under them.
	var boards := _hit_on_block("wood")
	check(Matter.current.tags_on(boards) == ["wood"] and await _makes("earth", boards) == "", "a jetty is wood, and earth comes up through it")
	var up := _hit(boards.position + Vector3.UP * 3.0, boards.position)
	check(Acts.there(_spot(up)) == "earth" and await _makes("fire", up) == "Lava", "and that is earth now: fire on it is lava")


func _fire_on_what_is_left() -> void:
	var at := await _mix(0, "touch fire earth")
	await _wait(1.2)
	await _cast("touch lightning", at)
	await _wait(2.4)
	var hole := Left.at_spot(at, "hole") as Crater
	var fires := Matter.current.blazes.filter(func(one: Blaze) -> bool: return one.is_burning() and one.global_position.distance_to(at) < 9.0).size()
	check(Mound.molten_at(at) == null and fires >= 5, "Lava bombs: the pool flies apart and lights %d fires" % fires)
	check(hole != null and hole.deep > 0.3, "and leaves a hole")
	await _stand(Vector2(at.x, at.z))
	check(_player.model.position.y < -0.2, "whoever stands in it stands %.2f m lower" % -_player.model.position.y)
	at = await _mix(2, "touch water earth")
	await _wait(1.4)
	# Somebody has walked through it.
	for n in 4:
		Matter.current.water.tread(at + Vector3((n % 2) * 0.24 - 0.12, 0.0, 0.2 - 0.14 * n), Basis.IDENTITY, n % 2)
	await _wait(0.1)
	await _cast("touch fire", at)
	await _wait(0.6)
	var slab := Left.at_spot(at, "brick") as BrickSlab
	var tiles := Matter.current.things.filter(func(one: Thing) -> bool: return one.id == "print_in_brick")
	check(slab != null and not Matter.current.water.is_mud(at), "Brick: the mud has baked hard")
	check(slab != null and slab.steps.size() >= 1 and tiles.size() == 1, "with %d footprints in it, and one more on a loose tile (%d)" % [slab.steps.size() if slab else 0, tiles.size()])
	if tiles:
		Inventory.current.take(tiles[0])
		check(Inventory.current.find("print_in_brick") != null, "which can be taken along")
	at = await _mix(4, "touch air earth")
	await _wait(1.0)
	await _cast("touch fire", at + Vector3(0, 0.5, 0))
	await _wait(1.0)
	var pane: GlassWall = null
	for one in Left.all:
		pane = one as GlassWall if one is GlassWall else pane
	check(pane != null and _cloud_at(at) == "", "A wall of glass: the sandstorm has gone into it")
	if pane:
		var out := pane.global_basis.z
		await _stand(Vector2(pane.global_position.x + out.x * 1.6, pane.global_position.z + out.z * 1.6))
		await _walk(-out, 1.6)
		check((pane.global_transform.affine_inverse() * _player.global_position).z > 0.25, "nobody walks through it")
	at = await _mix(12, "touch water nature")
	await _wait(3.0)
	await _cast("touch fire", at + Vector3(0, 0.8, 0.2))
	var stalk: Beanstalk = Beanstalk.all[0]
	check(await _until(func() -> bool: return stalk._lies, 4.0), "Timber: a beanstalk burns through at its foot and falls")
	var along := stalk.to_global(stalk.middle(5.0)) - stalk.to_global(stalk.middle(1.5))
	await _stand(Vector2(stalk.to_global(stalk.middle(1.5)).x, stalk.to_global(stalk.middle(1.5)).z), 0.0, stalk.to_global(stalk.middle(1.5)).y + 0.4)
	await _walk(along, 1.2)
	var walked := _player.global_position - stalk.to_global(stalk.middle(1.5))
	check(walked.length() > 2.0 and _player.global_position.y > _ground(Vector2(_player.global_position.x, _player.global_position.z)).y + 0.15, "one can walk along it, %.1f m so far" % walked.length())
	at = await _mix(16, "touch water air")
	await _wait(1.0)
	await _cast("touch fire", at)
	await _wait(0.4)
	var bow: Rainbow = null
	for one in Left.all:
		bow = one as Rainbow if one is Rainbow else bow
	check(bow != null and _cloud_at(at) == "rain cloud", "A rainbow: and the rain goes on")
	var found := Hidden.nearest(at)
	check(bow != null and not found.is_empty() and bow.ends_at.distance_to(found.at) < 0.5, "it ends at what is hidden, %.0f m away" % (bow.ends_at.distance_to(at) if bow else 0.0))


func _ice_and_lightning_on_what_is_left() -> void:
	var at := await _mix(0, "touch water ice wider wider")
	await _wait(1.4)
	var pail := _put("pail", at + Vector3(0.4, 0.1, 0.1))
	await _wait(0.4)
	await _cast("touch lightning", at)
	var hangs := Lifted.of(pail)
	check(hangs != null and hangs.glides, "Rail of ice: iron on the ice comes up and hangs over it")
	await _wait(1.0)
	var was := pail.global_position
	pail.apply_central_impulse(Vector3(-1.2, 0, 0) * pail.mass)
	await _wait(2.5)
	check(was.distance_to(pail.global_position) > 1.0, "one push sends it to the other end (%.1f m)" % was.distance_to(pail.global_position))
	at = await _mix(2, "touch air ice")
	await _wait(1.8)
	for n in 5:
		Cover.tread(at + Vector3((n % 2) * 0.24 - 0.12, 0.0, 0.6 - 0.3 * n), Basis.IDENTITY)
	await _cast("touch lightning", at + Vector3(0.3, 0, 0))
	var snow := Cover.at_spot(at, "snow")
	check(snow != null and snow._glows_for > 10.0 and await _until(func() -> bool: return snow._lit >= 5, 2.0), "Glowing tracks: the footprints in the snow light up one after the other")
	at = await _mix(4, "touch water lightning")
	await _wait(1.0)
	await _cast("touch ice", at)
	await _wait(0.6)
	check(Left.at_spot(at, "lit ice") != null and LiveWater.at_spot(at) == null, "Lightning in ice: the water is hard, and the lightning stays in it")
	await _cast("touch fire", at)
	check(await _until(func() -> bool: return LiveWater.at_spot(at) != null, 4.0), "until fire lets it out again")
	at = _ground(_field(12) + Vector2(0, -2.3))
	var jug := _put("jug", at + Vector3(0.5, 0.05, 0.0))
	await _mix(12, "touch air nature")
	await _stand(Vector2(at.x + 0.2, at.z + 0.4))
	check(await _until(func() -> bool: return Stuck.is_on(_player, "gold") and Stuck.is_on(jug, "gold"), 4.0), "Pollen sticks to a jug and to the detective")
	await _cast("self ice", _player.global_position)
	await _wait(1.4)
	var shells := Left.all.filter(func(one: Left) -> bool: return one is GoldShell)
	check(shells.size() == 2 and not Stuck.is_on(_player, "gold"), "Gold shells: both keep their shape in gold (%d)" % shells.size())
	await _walk(Vector3(-1, 0, 0), 1.0)
	var off := _player.global_position.x - at.x
	await _walk(Vector3(1, 0, 0), 2.0)
	check(off < -0.8 and _player.global_position.x < at.x, "the detective steps out of theirs, and can't walk through it again (%.1f and %.1f m)" % [off, _player.global_position.x - at.x])
	at = await _mix(14, "touch nature stronger")
	await _wait(2.0)
	await _cast("touch ice nature", at)
	await _wait(0.8)
	await _cast("touch lightning", at)
	await _wait(0.4)
	var hung := func() -> int: return Left.all.filter(func(one: Left) -> bool: return one is FairyLights).size()
	check(hung.call() > 0, "Fairy lights: a bush that sleeps in snow is hung with them")
	for shrub in Shrub.around(at, 2.0):
		shrub.wake()
	for growth in Growth.around(at, 2.0):
		growth.wake()
	check(await _until(func() -> bool: return hung.call() == 0, 3.0), "and they go when it wakes")


func _wind_and_water_on_what_is_left() -> void:
	var at := await _mix(0, "touch fire water")
	await _wait(1.0)
	await _cast("touch earth", at)
	var geyser := Left.at_spot(at, "geyser") as Geyser
	check(geyser != null, "Geyser: earth over steam bursts open")
	await _wait(0.6)
	_player.global_position = at + Vector3.UP * 0.1
	check(await _until(func() -> bool: return _player.global_position.y > at.y + 2.4, 6.0), "it carries whoever stands on it up (%.1f m)" % (_player.global_position.y - at.y))
	await _walk(Vector3(1, 0, 0), 1.2)
	check(geyser != null and _litres_at(at) > 0.0, "and the ground round it is wet")
	at = await _mix(2, "touch air lightning")
	await _wait(0.6)
	var pail := _put("pail", at + Vector3(-0.6, 0.05, -0.2))
	var jug := _put("jug", at + Vector3(0.2, 0.05, 0.8))
	await _wait(0.3)
	await _cast("touch air", Cloud.all[0].global_position)
	check(await _until(func() -> bool: return pail.global_position.y > at.y + 0.9 and jug.global_position.y > at.y + 0.9, 4.0), "Whirlwind: what is loose comes up and goes round")
	check(await _until(func() -> bool: return _town.find_children("*", "Whirlwind", true, false).is_empty(), 9.0) and pail.gravity_scale > 0.9, "and is let go when it is over")
	Matter.current.remove(pail)
	Matter.current.remove(jug)
	at = _ground(_field(4) + Vector2(0, -2.3))
	var sails := _put("pail", at)
	await _stand(_field(4))
	await _cast("touch ice lightning", at)
	await _wait(1.6)
	var from := sails.global_position
	await _cast("touch air", sails.middle())
	await _wait(2.5)
	check(Lifted.is_on(sails) and from.distance_to(sails.global_position) > 3.0, "Sails: floating iron goes with the wind (%.1f m)" % from.distance_to(sails.global_position))
	Matter.current.remove(sails)
	at = await _mix(5, "touch lightning earth")
	await _wait(1.6)
	var hidden := _put("lantern", _ground(Vector2(at.x + 12.0, at.z - 45.0)) + Vector3.UP * 0.2)
	await _wait(1.0)
	await _cast("touch water", at + Vector3(0, 0.3, 0))
	check(Afloat.all.size() == 1, "Compass: water under a magnet stone lifts it")
	await _wait(4.0)
	if Afloat.all.is_empty():
		return
	var stone := Afloat.all[0]
	var to_it := hidden.global_position - stone.mound.global_position
	check(stone.mound.top > at.y + 0.3 and absf(angle_difference(stone.yaw, atan2(-to_it.x, -to_it.z))) < 0.12, "and it turns to the lantern behind the town wall (off by %.0f degrees)" % rad_to_deg(angle_difference(stone.yaw, atan2(-to_it.x, -to_it.z))))


func _nature_on_what_is_left() -> void:
	# The side of a plain house in the town.
	var normal := Vector3(0.754, 0.0, 0.657).normalized()
	var foot := _ground(Vector2(144.6 + normal.x * 1.7, 38.09 + normal.z * 1.7))
	await _stand(Vector2(foot.x + normal.x * 2.3, foot.z + normal.z * 2.3))
	await _cast("touch lightning nature", foot)
	await _wait(1.4)
	await _cast("touch nature", foot)
	var steps: MushroomSteps = null
	for left in Left.all:
		if left is MushroomSteps:
			steps = left
	check(steps != null and steps.places.size() >= 5, "Steps: mushrooms grow up the nearest wall")
	if steps:
		await _wait(2.0)
		_player.global_position = steps.stand_on(0) + normal * 0.5 - Vector3.UP * 0.4
		_player.velocity = Vector3.ZERO
		_turn_camera(atan2(normal.x, normal.z), -0.2)
		await physics_frame
		Input.action_press("walk_forward", 0.9)
		check(await _until(func() -> bool: return _player.global_position.y > steps.stand_on(steps.places.size() - 1).y - 0.1, 9.0), "and the detective hops up all of them (%.1f m)" % (_player.global_position.y - foot.y))
		Input.action_release("walk_forward")
		steps.finish()
		await _wait(1.0)
	await _through_a_wall("a plain house", Vector3(219.9, 13.6, -88.4), Vector3(-0.97, 0.0, 0.25).normalized())
	await _through_a_wall("the castle wall", Vector3(386.9, 17.6, -111.3), Vector3(-0.95, 0.0, -0.31).normalized())
	var at := await _mix(5, "touch nature earth")
	await _wait(2.4)
	await _cast("touch nature", at + Vector3(0, 0.4, 0))
	var arch := Left.at_spot(at, "living wall") as LeafDoor
	check(arch != null and arch.stone != null and not Mound.at_spot(at), "Leaf door: a living stone grows into an arch")
	if arch == null:
		return
	await _wait(1.8)
	var gets := await _go_through(arch)
	check(gets > 1.6, "the detective walks through it (%.1f m)" % gets)
	await _step_back(arch)
	check(arch._open == 0.0, "and it shuts behind them")
	await _cast("touch fire", arch.to_global(Vector3(0.0, 1.0, 0.0)))
	await _wait(2.2)
	check(arch.what == "bare stones" and arch._curtains.is_empty(), "fire takes the leaves, and the stones stay")


func _through_a_wall(whose: String, on: Vector3, normal: Vector3) -> void:
	await _stand(Vector2(on.x + normal.x * 2.0, on.z + normal.z * 2.0), 0.0, on.y - 1.2)
	await _cast("touch nature earth", on)
	await _wait(1.6)
	var beside: Array[Vector3] = []
	for side: float in [-1.6, -1.0, 1.0, 1.6]:
		for up: float in [-0.7, 0.4, 1.4]:
			beside.append(on + Vector3.UP.cross(normal) * side + Vector3.UP * up)
	var look := func(at: Vector3) -> Array:
		var there := _hit(at + normal * 0.6, at - normal * 0.4)
		return Matter.current.tags_on(there) if there else []
	var before := beside.map(look)
	await _cast("touch nature", on)
	var door := Left.at_spot(on, "living wall") as LeafDoor
	check(door != null and door.hole != null, "Leaf door: one opens in %s" % whose)
	if door == null:
		return
	check(await _until(func() -> bool: return door.hole.is_through, 5.0), "it goes right through (%.1f m)" % door.hole.deep)
	check(beside.map(look) == before, "what is left of the wall has the tags that it had")
	await _wait(0.6)
	var gets := await _go_through(door)
	check(gets > minf(door.hole.deep + 0.4, 3.0), "the detective walks in at one side and on (%.1f m)" % gets)
	await _step_back(door)
	await _cast("touch fire", door.to_global(Vector3(0.0, 1.0, 0.0)))
	check(await _until(func() -> bool: return Left.at_spot(on) == null and WallHole.all.is_empty() and WallHole._meshes.is_empty(), 6.0), "fire takes it, and the wall is whole again")
	var hit := _hit(on + normal * 0.9, on - normal * 0.5)
	check(not hit.is_empty(), "nobody gets through there any more")


## In front of a door of leaves again, too far off for it to open.
func _step_back(door: LeafDoor) -> void:
	var there := door.to_global(Vector3(0.0, 0.3, -2.3))
	await _stand(Vector2(there.x, there.z), atan2(-door.global_basis.z.x, -door.global_basis.z.z), there.y)
	await _wait(1.0)


## Walks at a door of leaves from its near side, and says how far in the detective gets.
func _go_through(door: LeafDoor) -> float:
	_player.global_position = door.to_global(Vector3(0.0, 0.15, -2.2))
	_player.velocity = Vector3.ZERO
	await _walk(door.global_basis.z, 2.6, 0.7)
	return door.to_local(_player.global_position).z


func _on_lava() -> void:
	var at := await _mix(0, "touch fire earth")
	await _wait(1.0)
	var before := Mound.molten_at(at).wide
	check(_lands("fire", at) == "Boils over", "Lava and fire: it boils over")
	await _wait(1.6)
	check(Mound.molten_at(at) != null and Mound.molten_at(at).wide > before * 1.6, "the pool is twice as wide (%.1f m, then %.1f m)" % [before, Mound.molten_at(at).wide if Mound.molten_at(at) else 0.0])
	at = await _mix(1, "touch fire earth")
	await _wait(1.0)
	check(_lands("water", at) == "Black stone", "Lava and water: black stone")
	await _wait(0.6)
	check(Mound.molten_at(at) == null and Mound.at_spot(at) != null and Mound.at_spot(at).tags().has("stone"), "nothing of it is melted any more, and it is stone")
	at = await _mix(2, "touch fire earth")
	await _wait(1.0)
	var fires := Matter.current.blazes.size()
	check(_lands("air", at) == "Sparks", "Lava and air: sparks")
	await _wait(2.6)
	var lit := Matter.current.blazes.slice(fires)
	check(lit.size() >= 3 and lit.all(func(one: Blaze) -> bool: return (one.global_position - at).dot(Cloud.WIND) > 0.0 and one.global_position.distance_to(at) < 9.0), "they light the meadow downwind of it, and nowhere else (%d fires)" % lit.size())
	for blaze: Blaze in Matter.current.blazes.duplicate():
		blaze.put_out()
	at = await _mix(3, "touch fire earth")
	await _wait(1.0)
	check(_lands("ice", at) == "Black glass", "Lava and ice: black glass")
	await _wait(1.0)
	var glass := Left.at_spot(at, "black glass")
	check(glass != null and Mound.molten_at(at) == null, "it stands there, and no lava is left")
	if glass:
		var face := glass.to_global(Vector3(0.0, 0.9, 0.0))
		var hit := _hit(face + glass.global_basis.z * 0.6, face - glass.global_basis.z * 0.6)
		check(not hit.is_empty() and Matter.current.tags_on(hit).has("glass"), "it is solid, and it is glass")
	at = await _mix(4, "touch fire earth")
	await _wait(1.0)
	check(_lands("nature", at) == "Black soil", "Lava and nature: black soil")
	await _wait(3.6)
	check(Mound.molten_at(at) == null and Cover.bigger_at(at) == 2.0, "the lava has gone into the ground, and what grows there gets twice as big")
	for blaze: Blaze in Matter.current.blazes.duplicate():
		blaze.put_out()
	await _wait(0.4)
	_lands("nature", at)
	await _wait(0.4)
	check(Growth.at_spot(at) != null and Growth.at_spot(at).bigger == 2.0, "flowers that are sown there do")
	at = await _mix(5, "touch fire earth")
	await _wait(1.0)
	fires = Matter.current.blazes.size()
	check(_lands("earth", at) == "Little volcano", "Lava and earth: a little volcano")
	await _wait(4.2)
	var cone: Volcano = null
	for mound in Mound.all:
		if mound is Volcano:
			cone = mound
	check(cone != null and cone.tall > 0.6 and cone.is_molten, "it stands there, and there is lava in it")
	check(Matter.current.blazes.size() > fires, "what it spits out lights the grass (%d fires)" % (Matter.current.blazes.size() - fires))
	if cone:
		_lands("water", cone.global_position)
		await _wait(0.6)
		check(not cone.is_molten, "water puts it out")


func _on_mud() -> void:
	var at := await _mix(6, "touch water earth")
	await _wait(1.6)
	check(_wet_at(at, true) >= 20, "Mud lies in one piece (in %d of 24 places)" % _wet_at(at, true))
	var jug := _put("jug", at + Vector3(0.5, 0.0, -0.4))
	await _wait(0.4)
	var lay := jug.global_position.y
	check(_lands("water", at) == "Bog", "Mud and water: a bog")
	await _wait(3.4)
	check(Left.at_spot(at, "bog") != null and jug.global_position.y < lay - 0.1, "a jug goes down in it (%.2f m)" % (lay - jug.global_position.y))
	_player.global_position = at + Vector3(-0.4, 0.1, 0.4)
	_player.velocity = Vector3.ZERO
	await _wait(2.8)
	check(Bog.depth_at(_player.global_position) > 0.35, "and so does whoever stands in it (%.2f m)" % Bog.depth_at(_player.global_position))
	var stood := _player.global_position
	await _walk(Vector3(0, 0, 1), 0.7)
	var went := stood.distance_to(_player.global_position)
	check(went > 0.05 and went < 0.9, "who gets on slowly (%.2f m)" % went)
	check(_lands("earth", at) == "Firm ground", "Bog and earth: firm ground")
	await _wait(1.6)
	check(Left.at_spot(at, "bog") == null and jug.global_position.y > lay - 0.06 and not jug.freeze, "everything is up again (%.2f m)" % (jug.global_position.y - lay))
	Matter.current.remove(jug)
	at = await _mix(7, "touch water earth")
	await _wait(1.6)
	check(_lands("air", at) == "Dry dust", "Mud and air: dry dust")
	await _wait(1.0)
	check(_wet_at(at, true) == 0, "nothing of the mud is left (in %d of 24 places)" % _wet_at(at, true))
	at = await _mix(8, "touch water earth")
	await _wait(1.6)
	check(_lands("ice", at) == "Hard ground", "Mud and ice: hard ground")
	await _wait(1.0)
	check(Matter.current.water.is_hard_mud(at) and not Frost.slippery(at), "it has frozen, and nobody slips on it")
	at = await _mix(9, "touch water earth")
	await _wait(1.6)
	check(_lands("lightning", at) == "Glass root", "Mud and lightning: a root of glass")
	await _wait(0.6)
	var roots := Matter.current.things.filter(func(thing: Thing) -> bool: return thing.id == "glass_root")
	check(roots.size() == 1 and (roots[0] as Thing).freeze and (roots[0] as Thing).facts.tags.has("glass"), "it is in the ground")
	if roots:
		var its: Thing = roots[0]
		Inventory.current.take(its)
		check(Inventory.current.slots.has(its) and not its.freeze, "and comes out when it is taken")
		Inventory.current.lose(its)
	at = await _mix(10, "touch water earth")
	await _wait(1.6)
	check(_lands("nature", at) == "Field", "Mud and nature: a field")
	await _wait(1.0)
	var field := Growth.at_spot(at)
	check(field != null and field.rows == 3 and field.grown_tags().has("food") and _wet_at(at, true) == 0, "three rows of what can be eaten stand where the mud was")


func _on_an_ice_sheet() -> void:
	var at := await _mix(0, "touch water ice")
	await _wait(1.4)
	check(_lands("fire", at) == "Flood", "Ice sheet and fire: a flood")
	await _wait(1.4)
	check(_hard_at(at) == 0 and _wet_at(at) > 4, "all of it is water (%d hard, %d wet)" % [_hard_at(at), _wet_at(at)])
	at = await _mix(1, "touch water ice")
	await _wait(1.4)
	check(_lands("water", at) == "Thick ice", "Ice sheet and water: thick ice")
	await _wait(0.8)
	check(_hard_at(at) == 24, "it is hard all over (in %d of 24 places)" % _hard_at(at))
	at = await _mix(2, "touch water ice")
	await _wait(1.4)
	var jug := _put("jug", at + Vector3(0.1, 0.0, -0.3))
	await _wait(0.4)
	var lay := jug.global_position
	check(_lands("air", at) == "Swept clean", "Ice sheet and air: swept clean")
	await _wait(1.6)
	check(not GroundActs.is_over_ice(jug.global_position) and lay.distance_to(jug.global_position) > 0.6, "a jug slides off it (%.1f m)" % lay.distance_to(jug.global_position))
	check(jug.physics_material_override.friction > 0.1, "and lies on the grass as before")
	Matter.current.remove(jug)
	at = await _mix(3, "touch water ice")
	await _wait(1.4)
	check(_lands("nature", at) == "Frost flowers", "Ice sheet and nature: frost flowers")
	await _wait(1.0)
	check(Left.at_spot(at, "frost flowers") != null, "they are open")
	at = await _mix(4, "touch water ice")
	await _wait(1.4)
	check(_lands("earth", at) == "Grit", "Ice sheet and earth: grit")
	await _wait(1.4)
	_player.global_position = at + Vector3(0.0, 0.1, 0.5)
	_player.velocity = Vector3.ZERO
	await _wait(0.3)
	await _walk(Vector3(0, 0, -1), 0.3)
	check(Cover.at_spot(at, "sand") != null and _hard_at(at) > 12 and _player.velocity.length() < 0.3, "sand lies on it, and who walks there stops at once (%.1f m a second)" % _player.velocity.length())


func _on_snow() -> void:
	var at := await _mix(5, "touch air ice")
	await _wait(3.4)
	_player.global_position = at + Vector3(0.0, 0.2, 0.9)
	await _walk(Vector3(0, 0, -1), 0.8, 0.5)
	var snow := Cover.at_spot(at, "snow")
	check(snow != null and not snow._steps.is_empty(), "Snow keeps footprints")
	check(_lands("air", at) == "Blizzard", "Snow and air: a blizzard")
	await _wait(0.4)
	check(Cloud.all.any(func(cloud: Cloud) -> bool: return cloud.what == "blizzard"), "it blows")
	snow = Cover.at_spot(at, "snow")
	check(snow != null and snow._steps.is_empty(), "the snow stays, and the footprints are gone")
	at = await _mix(6, "touch air ice")
	await _wait(3.4)
	check(_lands("ice", at) == "Snow blocks", "Snow and ice: snow blocks")
	await _wait(2.4)
	var blocks := Matter.current.things.filter(func(thing: Thing) -> bool: return thing.id == "snow_block")
	var high := 0.0
	for block: Thing in blocks:
		high = maxf(high, block.global_position.y - at.y)
	check(blocks.size() == 6 and high > 0.4 and Cover.at_spot(at, "snow") == null, "six of them, three high, out of the snow that lay there (%d, %.2f m)" % [blocks.size(), high])
	Matter.current.heat(blocks[0])
	await _wait(2.4)
	check(not is_instance_valid(blocks[0]) or not (blocks[0] as Thing).is_inside_tree(), "one melts by a fire")
	at = await _mix(7, "touch air ice")
	await _wait(3.4)
	check(_lands("nature", at) == "Snowdrops", "Snow and nature: snowdrops")
	await _wait(1.0)
	check(Growth.at_spot(at) != null and Cover.at_spot(at, "snow") != null, "they stand in the snow")
	at = await _mix(8, "touch air ice")
	await _wait(3.4)
	var jug := _put("jug", at + Vector3(0.0, 0.0, -1.7))
	await _wait(0.3)
	var lay := jug.global_position
	check(_lands("earth", at) == "Snowball", "Snow and earth: a snowball")
	await _wait(0.5)
	var balls := _town.find_children("*", "Snowball", true, false)
	check(balls.size() == 1 and Cover.at_spot(at, "snow") == null, "it has taken all the snow")
	await _wait(2.5)
	check(balls.size() == 1 and is_instance_valid(balls[0]) and (balls[0] as Node3D).global_position.distance_to(at) > 2.0, "it rolls off (%.1f m)" % ((balls[0] as Node3D).global_position.distance_to(at) if balls and is_instance_valid(balls[0]) else 0.0))
	check(lay.distance_to(jug.global_position) > 0.3 or not jug.is_inside_tree(), "and the jug that was in its way went with it, or was pushed off")


## Counts the bolts that there are in so many seconds.
func _bolts(seconds: float) -> int:
	var seen := [0]
	var watch := func(node: Node) -> void: seen[0] += int(node is Flecks and (node as Flecks).recipe.begins_with("bolt"))
	node_added.connect(watch)
	await _wait(seconds)
	node_added.disconnect(watch)
	return seen[0]


func _on_live_water_and_steam() -> void:
	var at := await _mix(0, "touch water lightning")
	await _wait(1.0)
	var lamp := _put("lantern", at + Vector3(1.6, 0.0, -1.2))
	_put("pail", at + Vector3(-1.9, 0.0, -1.3))
	await _wait(0.3)
	check(_lands("lightning", at) == "Arcs", "Live water and lightning: arcs")
	var first := await _bolts(0.6)
	var after := await _bolts(3.6)
	check(first == 2 and after >= 2, "one jumps to each piece of iron, and later more of them (%d, then %d)" % [first, after])
	check(lamp.lit, "a lamp is lit by it")
	at = await _mix(1, "touch water lightning")
	await _wait(1.0)
	check(_lands("nature", at) == "Glow reeds", "Live water and nature: reeds that glow")
	await _wait(1.8)
	var reeds := Growth.at_spot(at)
	check(reeds != null and reeds.glows and reeds.get_children().any(func(one: Node) -> bool: return one is Glow and (one as Glow).energy > 1.0), "they give light")
	check(LiveWater.at_spot(at) == null, "the water is safe")
	at = await _mix(2, "touch fire water")
	await _wait(1.2)
	var chair := _put("chair", at + Vector3(0.1, 0.2, 0.0))
	check(_lands("fire", at) == "Hot draught", "Steam and fire: a hot draught")
	_player.global_position = at + Vector3(0.0, 0.1, 0.3)
	_player.velocity = Vector3.ZERO
	var high := 0.0
	var chair_high := 0.0
	for n in 24:
		await _wait(0.1)
		high = maxf(high, _player.global_position.y - at.y)
		chair_high = maxf(chair_high, chair.global_position.y - at.y)
	check(high > 6.0 and high < 9.5, "who steps into it goes up to the roofs (%.1f m)" % high)
	check(chair_high > 3.0, "and so does a chair (%.1f m)" % chair_high)
	var fastest := [0.0]
	check(await _until(func() -> bool:
		fastest[0] = minf(fastest[0], _player.velocity.y)
		return _player.is_on_floor(), 13.0) and fastest[0] > -4.0, "and comes down softly (%.1f m a second at most)" % -fastest[0])
	at = await _mix(3, "touch fire water")
	await _wait(1.2)
	check(_lands("water", at) == "Warm rain", "Steam and water: warm rain")
	await _wait(3.0)
	check(_litres_at(at) > 6.0 and Cloud.over(at) == null, "it comes down, and then it is over (%.1f litres)" % _litres_at(at))
	at = await _mix(4, "touch fire water")
	await _wait(1.2)
	check(_lands("air", at) == "Drifting fog", "Steam and air: fog that goes where it is sent")
	await _wait(3.0)
	var fog: Cloud = Cloud.all[-1] if Cloud.all else null
	check(fog != null and fog.what == "steam" and at.z - fog.global_position.z > 3.0, "it is off that way (%.1f m)" % (at.z - fog.global_position.z if fog else 0.0))
	if fog:
		_player.global_position = _ground(Vector2(fog.global_position.x, fog.global_position.z)) + Vector3.UP * 0.1
		await _wait(0.1)
	check(_player.veiled > 0.0, "who walks in it isn't seen")
	at = await _mix(5, "touch fire water")
	await _wait(1.2)
	chair = _put("chair", at + Vector3(0.7, 0.0, -0.4))
	await _wait(0.3)
	check(_lands("nature", at) == "Hothouse", "Steam and nature: a hothouse")
	await _wait(1.0)
	var moss := Growth.at_spot(at)
	check(moss != null and moss.is_mossy and Stuck.is_on(chair, "moss"), "moss and ferns on the ground, and moss on what stands there")


func _on_a_rain_cloud() -> void:
	var at := await _mix(6, "touch water air")
	await _wait(1.0)
	var jug := _put("jug", at + Vector3(0.4, 0.0, -0.3))
	await _wait(0.3)
	var lay := jug.global_position
	var before := _litres()
	check(_lands("water", at) == "Cloudburst", "Rain cloud and water: a cloudburst")
	await _wait(2.6)
	check(_litres() - before > 34.0, "forty litres at once (%.0f)" % (_litres() - before))
	check(jug.global_position.distance_to(lay) > 0.25, "the wave takes a jug along (%.1f m)" % jug.global_position.distance_to(lay))
	# The crosshair on the cloud itself, with nothing but the sky behind it.
	at = await _mix(10, "touch water air")
	await _wait(0.4)
	await _stand(_field(10) + Vector2(0, 3.0))
	var cloud: Cloud = Cloud.all[-1]
	await _look_at(cloud.global_position + Vector3.UP * 3.0)
	var aim := Aim.from(_player)
	check(aim.cloud == cloud, "A cloud in the sky can be aimed at")
	var line := BookPages.made_of(_marks("throw air")).read()
	var hit: Dictionary = LineCast.look(line, _player, aim).lands[0].hit
	check(hit.has("up") and (hit.up as Vector3).y - at.y > 2.0 and Vector2(hit.position.x - cloud.global_position.x, hit.position.z - cloud.global_position.z).length() < 0.1, "what is thrown there goes in, and does its work under it")
	await _cast("throw air", cloud.global_position + Vector3.UP * 3.0)
	await _wait(1.6)
	cloud = Cloud.all[-1] if Cloud.all else null
	check(cloud != null and cloud.what == "rain cloud" and cloud.drift.z < -1.2 and cloud.seconds > 50.0, "Rain cloud and air: it is sent on its way for a minute")
	await _stop_all()
	at = await _mix(8, "touch water air")
	await _wait(6.4)
	var there := Cloud.all[-1].global_position
	check(_lands("nature", there) == "Flower rain", "Rain cloud and nature: flowers")
	await _wait(1.6)
	var wet := _litres()
	check(Growth._all.size() >= 2 and Growth.at_spot(there) != null, "they come up under it, and where it has been (%d beds)" % Growth._all.size())
	await _wait(1.0)
	check(_litres() <= wet + 0.1 and Cloud.over(there) == null, "it rains petals now, and nothing gets wet of them")
	at = await _mix(9, "touch water air")
	await _wait(1.0)
	check(_lands("earth", at) == "Mud rain", "Rain cloud and earth: mud")
	_player.global_position = at + Vector3(0.0, 0.1, 0.7)
	await _wait(3.4)
	check(_wet_at(at, true) > 12, "mud lies there (in %d of 24 places)" % _wet_at(at, true))
	check(Stuck.is_on(_player, "mud"), "and sticks to whoever stood in it")
	await _stand(_field(9) + Vector2(0, 2.5))
	await _cast("self water")
	await _wait(0.6)
	check(not Stuck.is_on(_player, "mud"), "until water washes it off")


func _on_a_storm_cloud() -> void:
	var at := await _mix(10, "touch air lightning")
	await _wait(0.2)
	var chair := _put("chair", at + Vector3(0.5, 0.0, -0.4))
	await _wait(0.2)
	check(_lands("fire", at) == "Fire strikes", "Storm and fire: it strikes with fire")
	await _wait(1.6)
	check(chair.lit or chair.burning >= 0.0, "the tallest thing that burns is alight")
	check(_cloud_at(at) == "storm cloud", "and it goes on")
	await _stop_all()
	at = await _mix(11, "touch air lightning")
	await _wait(0.2)
	check(_lands("water", at) == "Thunder rain", "Storm and water: live rain")
	await _wait(2.6)
	check(LiveWater.at_spot(at) != null and Cloud.over(at) == null, "its puddles are live")
	await _stop_all()
	at = await _mix(12, "touch air lightning")
	await _wait(0.2)
	var jug := _put("jug", at + Vector3(0.2, 0.0, -0.2))
	await _wait(0.2)
	check(_lands("ice", at) == "Hail", "Storm and ice: hail")
	await _wait(4.4)
	var up := (_nodes_of(Hail)[0] as Hail)._lumps.filter(func(lump: Hail.Lump) -> bool: return not lump.is_down)
	check(up.is_empty(), "every lump is down (%d are not)" % up.size())
	check(Frost.covers(at, 0.5) or jug.frozen > 0.0 or Matter.current.water.is_frozen(at), "and it is cold there")
	# At a house: the first window that hangs over open ground.
	var pane := _a_window()
	await _stand(Vector2(pane.at.x + pane.out.x * 1.4, pane.at.z + pane.out.z * 1.4), atan2(pane.out.x, pane.out.z), (pane.at as Vector3).y)
	await _cast("touch air lightning", pane.at)
	await _wait(0.2)
	_lands("ice", pane.at)
	await _wait(2.0)
	check((pane.leaf as DoorsAndWindows.Leaf).is_broken, "its lumps break a window")
	await _stop_all()
	at = await _mix(13, "touch air lightning")
	await _wait(0.2)
	check(_lands("lightning", at) == "The great strike", "Storm and lightning: the great strike")
	await _wait(0.8)
	check(Left.at_spot(at, "hole") != null and Cloud.over(at) == null, "all of it in one, and a hole in the ground")
	check(Matter.current.blazes.any(func(blaze: Blaze) -> bool: return blaze.is_burning() and blaze.global_position.distance_to(at) < 1.5), "that burns")
	at = await _mix(14, "touch air lightning")
	await _wait(0.2)
	check(_lands("nature", at) == "Mushroom ring", "Storm and nature: a ring of mushrooms")
	await _wait(7.6)
	var middle := Cloud.all[-1].global_position if Cloud.all else at
	var ring := Mushrooms.all.filter(func(one: Mushrooms) -> bool: return Vector2(one.global_position.x - middle.x, one.global_position.z - middle.z).length() < 4.5)
	check(ring.size() >= 3 and _cloud_at(middle) == "storm cloud", "one place after the other (%d so far)" % ring.size())
	await _stop_all()
	at = await _mix(15, "touch air lightning")
	await _wait(0.2)
	check(_lands("earth", at) == "Lightning stone", "Storm and earth: a lightning stone")
	await _wait(1.8)
	check(Mound.all.any(func(stone: Mound) -> bool: return stone.global_position.distance_to(at) < 2.5 and MagnetStone.on(stone) != null), "the stone that it struck is a magnet")


## A window that has open ground before it: {at, out, leaf}. `at` is on the ground, 1.3 m off.
func _a_window() -> Dictionary:
	for those in DoorsAndWindows.all:
		for leaf in those.leaves:
			if not Reactions.takes({do = "break", what = "glass"}, leaf.tags):
				continue
			var middle := those.middle_of(leaf)
			for side: float in [-1.0, 1.0]:
				var out := (those.global_basis * leaf.across.cross(Vector3.UP)).normalized() * side
				var under := _hit(middle + out * 1.3, middle + out * 1.3 + Vector3.DOWN * 2.6)
				if under and absf((under.position as Vector3).y - Matter.current.ground_height(under.position)) < 0.2 and _hit(middle + out * 0.4, middle + out * 6.0).is_empty() and _hit(middle + out * 1.3, middle + out * 1.3 + Vector3.UP * 12.0).is_empty():
					return {at = under.position, out = out, leaf = leaf}
	return {}


func _on_a_sandstorm() -> void:
	var at := await _mix(0, "touch air earth")
	await _wait(1.0)
	var wide := Cloud.over(at).reach
	check(_lands("air", at) == "Twice as wide", "Sandstorm and air: twice as wide")
	await _wait(0.3)
	check(is_equal_approx(Cloud.over(at).reach, minf(wide * 2.0, MoreActs.WIDEST)), "it reaches twice as far (%.1f m)" % Cloud.over(at).reach)
	at = await _mix(1, "touch air earth")
	await _wait(1.0)
	check(_lands("ice", at) == "Still sand", "Sandstorm and ice: the sand stands still")
	await _wait(0.5)
	check(Cloud.over(at) == null and Cover.at_spot(at, "sand") != null, "all of it lies there")
	at = await _mix(2, "touch air earth")
	await _wait(1.0)
	_put("pail", at + Vector3(0.6, 0.0, -0.4))
	await _wait(0.2)
	check(_lands("lightning", at) == "Dry lightning", "Sandstorm and lightning: dry lightning")
	var bolts := await _bolts(3.2)
	check(bolts >= 4 and Cloud.over(at) != null, "it flashes in the sand, and strikes the iron there (%d bolts)" % bolts)
	at = await _mix(3, "touch air earth")
	await _wait(1.0)
	check(_lands("nature", at) == "Dune", "Sandstorm and nature: a dune")
	await _wait(2.4)
	var dune := Mound.at_spot(at) as Dune
	check(dune != null and not dune.is_heap and dune.top - at.y > 0.3 and Growth._all.any(func(grass: Growth) -> bool: return grass.global_position.distance_to(at) < 1.0), "with grass on it (%.2f m high)" % (dune.top - at.y if dune else 0.0))
	check(_lands("fire", at) != "" or dune.what == "nature" or dune.what == "earth", "and counts as what it is")
	at = await _mix(4, "touch air earth")
	await _wait(1.0)
	var jug := _put("jug", at + Vector3(0.1, 0.0, -0.1))
	await _wait(0.3)
	check(_lands("earth", at) == "Buried", "Sandstorm and earth: a heap that buries what is there")
	await _wait(1.0)
	var heap := Mound.at_spot(at) as Dune
	check(heap != null and heap.is_heap and jug.freeze, "a jug lies still under it")
	_lands("air", at + Vector3.UP * 0.9)
	await _wait(1.4)
	check(not jug.freeze and _cloud_at(at) == "sandstorm" and Cover.at_spot(at, "sand") == null, "until the wind has the sand again")


## A magnet stone with a pail and a lantern on it: {at, stone, pail, lantern}.
func _a_magnet_stone(n: int) -> Dictionary:
	var at := await _mix(n, "touch lightning earth")
	await _wait(1.6)
	var pail := _put("pail", at + Vector3(1.0, 0.1, 0.5))
	var lantern := _put("lantern", at + Vector3(-0.5, 0.1, 1.1))
	await _until(func() -> bool: return MagnetStone.holding(pail) != null and MagnetStone.holding(lantern) != null, 4.0)
	return {at = at, pail = pail, lantern = lantern, stone = Mound.at_spot(at)}


## What the stone at a place counts as, whatever lies on it.
func _there(at: Vector3) -> String:
	return Acts.there(_spot(Matter.current.ray(at + Vector3.UP * 3.0, at + Vector3.DOWN * 0.5, Matter.GROUND | Matter.BIG)))


func _off(thing: Thing, at: Vector3) -> float:
	return thing.global_position.distance_to(at)


func _on_a_magnet_stone() -> void:
	var one := await _a_magnet_stone(0)
	var at: Vector3 = one.at
	var pail: Thing = one.pail
	var lantern: Thing = one.lantern
	check(MagnetStone.holding(pail) != null and MagnetStone.holding(lantern) != null, "A magnet stone holds a pail and a lantern")
	await _cast("touch fire", at + Vector3(0, 0.5, 0))
	await _wait(1.0)
	check(MagnetStone.on(one.stone as Mound) == null and MagnetStone.holding(pail) == null and not pail.freeze, "Magnet and fire: it lets go of all it held")
	check(_there(at) == "earth", "and is a plain stone from then on (%s)" % _there(at))
	one = await _a_magnet_stone(2)
	at = one.at
	pail = one.pail
	await _cast("touch air", at + Vector3(0, 0.5, 0))
	await _wait(1.4)
	var from := pail.global_position
	await _wait(0.3)
	check(from.distance_to(pail.global_position) > 0.5, "Magnet and air: what it held whirls round it (%.1f m in 0.3 s)" % from.distance_to(pail.global_position))
	await _stand(Vector2(at.x, at.z + 4.0))
	await _walk(Vector3(0, 0, -1), 2.0, 1.0)
	check(_player.global_position.distance_to(at) > 1.4, "and nobody comes near (%.1f m)" % _player.global_position.distance_to(at))
	check(await _until(func() -> bool: return MagnetStone.holding(pail) != null and MagnetStone.holding(pail).held().has(pail) and _off(pail, at) < 1.6, 14.0), "until it sticks to the stone again")
	one = await _a_magnet_stone(4)
	at = one.at
	pail = one.pail
	await _cast("touch ice", at + Vector3(0, 0.5, 0))
	await _wait(1.6)
	var hung := Afloat.on(one.stone as Mound)
	check(hung != null and hung.hovers and _there(at) == "floating iron", "Magnet and ice: it hovers, and counts as floating iron")
	await _stand(Vector2(at.x, at.z + 2.4))
	await _walk(Vector3(0, 0, -1), 0.6, 1.0)
	await _wait(0.8)
	var stone: Mound = one.stone
	check(stone.rider == _player and _player.is_on_floor() and _player.global_position.y > stone.global_position.y + stone.tall - 0.1, "whoever walks up to it hops on")
	await _cast("touch air", stone.global_position + Vector3.UP * stone.tall)
	await _wait(3.0)
	var went := Vector2(stone.global_position.x - at.x, stone.global_position.z - at.z).length()
	check(went > 4.0 and _player.global_position.distance_to(stone.global_position) < stone.tall + 0.9, "and rides on it before the wind (%.1f m)" % went)
	check(MagnetStone.holding(pail) != null and _off(pail, stone.global_position) < 1.6, "with the iron that sticks to it")
	one = await _a_magnet_stone(12)
	at = one.at
	var far := _put("pail", at + Vector3(6.0, 0.3, 1.0))
	await _wait(1.0)
	var was := _off(far, at)
	await _cast("touch lightning", at + Vector3(0, 0.5, 0))
	check(await _until(func() -> bool: return MagnetStone.holding(far) != null, 4.0), "Magnet and lightning: it pulls from twice as far (a pail that lay %.1f m off)" % was)
	one = await _a_magnet_stone(14)
	at = one.at
	pail = one.pail
	lantern = one.lantern
	await _cast("touch nature", at + Vector3(0, 0.5, 0))
	await _wait(1.4)
	check(pail.facts.has("rooted") and lantern.facts.has("rooted") and Left.all.any(func(left: Left) -> bool: return left is Roots), "Magnet and nature: roots close round what it holds")
	MagnetStone.on(one.stone as Mound).finish()
	await _wait(0.8)
	check(_off(pail, at) < 1.6 and pail.facts.has("rooted"), "and hold it when the magnet is over")
	_lands("fire", at)
	Matter.current.heat_spot(_on_earth(pail.middle()), 1.0)
	check(await _until(func() -> bool: return not pail.facts.has("rooted"), 5.0), "until fire burns them away")
	one = await _a_magnet_stone(16)
	at = one.at
	pail = one.pail
	lantern = one.lantern
	await _cast("touch earth", at + Vector3(0, 0.5, 0))
	await _wait(1.5)
	check(_off(pail, at) > 2.5 and _off(lantern, at) > 2.5, "Magnet and earth: it pushes the iron away (%.1f and %.1f m)" % [_off(pail, at), _off(lantern, at)])
	lantern.global_position = at + Vector3(2.4, 1.0, 1.2)
	lantern.linear_velocity = Vector3(-4.0, 1.0, -2.0)
	await _wait(1.2)
	check(_off(lantern, at) > 2.0, "and what comes flying at it (%.1f m)" % _off(lantern, at))
	# Before the watch house, whose door has iron on it.
	var door := _iron_door()
	for element: String in ["lightning", "earth"]:
		var before: Vector3 = door.at
		var leaf: DoorsAndWindows.Leaf = door.leaf
		await _stand(Vector2(before.x + (door.out as Vector3).x * 2.2, before.z + (door.out as Vector3).z * 2.2), atan2((door.out as Vector3).x, (door.out as Vector3).z), before.y + 0.1)
		await _cast("touch lightning earth", before)
		await _wait(1.6)
		check(not leaf.is_open and MagnetStone.all.size() > 0, "The door of the watch house is shut")
		_lands(element, before)
		await _wait(1.6)
		check(leaf.is_open and leaf.swung > 0.95, "and flies open for a magnet that met %s" % element)
		leaf.building.use(leaf, _player)
		await _wait(1.6)
		Mound.at_spot(before).sink()
		await _wait(1.6)


## The door with iron on it that opens on to a street: {at, out, leaf}. `at` is on the
## ground, 2 m off.
func _iron_door() -> Dictionary:
	for those in DoorsAndWindows.all:
		for leaf in those.leaves:
			if leaf.kind != "door" or not leaf.tags.has("iron") or leaf.is_open:
				continue
			var middle := those.middle_of(leaf)
			for side: float in [-1.0, 1.0]:
				var out := (those.global_basis * leaf.across.cross(Vector3.UP)).normalized() * side
				var under := _hit(middle + out * 2.0, middle + out * 2.0 + Vector3.DOWN * 2.6)
				if under and _hit(middle + out * 0.4, middle + out * 5.0).is_empty() and _hit(middle + out * 2.0, middle + out * 2.0 + Vector3.UP * 12.0).is_empty():
					return {at = under.position, out = out, leaf = leaf}
	return {}


## Something of iron that hangs in the air: the thing. It is cast at where it lay.
func _in_the_air(n: int, id: String) -> Thing:
	var at := _ground(_field(n) + Vector2(0, -2.0))
	var thing := _put(id, at)
	await _stand(_field(n))
	await _cast("touch lightning ice", thing.middle())
	await _wait(1.4)
	return thing


func _on_floating_iron() -> void:
	var thing := await _in_the_air(0, "lantern")
	var at := _ground(_field(0) + Vector2(0, -2.0))
	check(Lifted.is_on(thing) and thing.global_position.y > at.y + 0.8, "A lantern hangs in the air")
	await _cast("touch fire", thing.middle())
	await _wait(1.0)
	check(not Lifted.is_on(thing) and thing.global_position.y < at.y + 0.3, "Floating iron and fire: it drops")
	thing = await _in_the_air(2, "pail")
	await _cast("touch water", thing.middle())
	await _wait(0.4)
	check(IceCoat.on(thing) != null and thing.tags().has("frozen") and Lifted.of(thing).spell.left() > 35.0, "Floating iron and water: a coat of ice keeps it up (%.0f s)" % (Lifted.of(thing).spell.left() if Lifted.is_on(thing) else 0.0))
	await _cast("touch ice", thing.middle())
	check(Lifted.is_on(thing) and Lifted.of(thing).spell.left() > 55.0, "Floating iron and ice: another minute")
	await _cast("touch fire", thing.middle())
	await _wait(1.0)
	check(IceCoat.on(thing) == null and not Lifted.is_on(thing) and not thing.tags().has("frozen"), "fire takes the ice off it, and it falls")
	# At a window over open ground.
	var pane := _a_window()
	var out: Vector3 = pane.out
	at = (pane.at as Vector3) + out * 3.4
	at.y = Matter.current.ground_height(at)
	var shot := _put("lantern", at)
	await _stand(Vector2(at.x + out.x * 2.0, at.z + out.z * 2.0), atan2(out.x, out.z), at.y + 0.1)
	await _cast("touch lightning ice", shot.middle())
	await _wait(1.4)
	await _cast("touch lightning", shot.middle())
	check(await _until(func() -> bool: return (pane.leaf as DoorsAndWindows.Leaf).is_broken, 2.0), "Floating iron and lightning: it is shot through a window")
	await _wait(1.2)
	check(not Lifted.is_on(shot) and shot.gravity_scale > 0.9, "and lies where it fell")
	thing = await _in_the_air(4, "lantern")
	await _cast("touch nature", thing.middle())
	await _wait(1.6)
	check(Lifted.of(thing).spell.left() > 100.0 and thing.global_position.y - _player.global_position.y > 1.9, "Floating iron and nature: it goes up on a string (%.1f m)" % (thing.global_position.y - _player.global_position.y))
	var was := thing.global_position
	await _walk(Vector3(1, 0, 0.2).normalized(), 3.0, 1.0)
	await _wait(1.0)
	var flat := Vector2(thing.global_position.x - _player.global_position.x, thing.global_position.z - _player.global_position.z).length()
	check(was.distance_to(thing.global_position) > 5.0 and flat < 3.4, "and comes along like a balloon (%.1f m, and %.1f m behind)" % [was.distance_to(thing.global_position), flat])
	at = await _mix(14, "touch water ice")
	await _wait(2.4)
	var pail := _put("pail", at + Vector3(0, 0.1, 0))
	await _wait(0.8)
	await _stand(Vector2(at.x, at.z + 2.0), 0.0, at.y + 0.15)
	await _cast("touch lightning ice", pail.middle())
	await _wait(1.4)
	var ice := Matter.current.water.ice_near(at, 0.8).size()
	check(Lifted.is_on(pail) and ice > 40, "A pail hangs over an ice sheet (%d squares of ice)" % ice)
	await _cast("touch earth", pail.middle())
	await _wait(0.8)
	check(not Lifted.is_on(pail) and pail.global_position.y < at.y + 0.3, "Floating iron and earth: it slams down")
	var left := Matter.current.water.ice_near(at, 0.8).size()
	check(left < ice * 0.25, "and breaks the ice (%d squares of it are left)" % left)
	await _wait(2.0)
	check(Matter.current.water.ice_near(at, 0.8).size() < ice * 0.4, "which stays open")
	var one := await _a_magnet_stone(16)
	at = one.at
	await _cast("touch ice", at + Vector3(0, 0.5, 0))
	await _wait(1.4)
	var stone: Mound = one.stone
	var jug := _put("jug", at + Vector3(1.5, 0.05, 0.4))
	await _wait(0.6)
	var lay := jug.global_position.y
	_lands("earth", at + Vector3.UP * 1.0)
	var hopped := [0.0]
	for n in 60:
		await physics_frame
		hopped[0] = maxf(hopped[0] as float, jug.global_position.y - lay)
	check(Afloat.on(stone) == null and absf(stone.global_position.y - at.y) < 0.15 and (hopped[0] as float) > 0.08, "A stone that hovers slams down as well, and a jug beside it hops (%.2f m)" % (hopped[0] as float))

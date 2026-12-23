class_name Acts
extends RefCounted
## The few things that magic does to the world, each with its numbers. An element alone is
## a short list of them, and every mix and reaction will be one too, so that a new one is
## a line of data and not new code. `run` goes through such a list at one place.
##
## What is seen to fly and to hit is not in here. For an element alone LineCast plays
## that, and for the mixes it is in `plays` in elements.json.

## What each element does alone, over there. An act can carry numbers of its own. What it
## doesn't say comes from how strong, wide and long the place is.
const ALONE := {
	"fire": [{"do": "burn"}],
	"water": [{"do": "wet"}],
	"air": [{"do": "push"}],
	"ice": [{"do": "freeze"}],
	"lightning": [{"do": "strike"}],
	"nature": [{"do": "grow"}],
	"earth": [{"do": "raise"}],
}
## Litres that fire dries as it is. Hotter, it dries three and five times as much.
const DRIES := 3.0
## How many times as long iron stays hot in a hotter fire: it goes soft.
const SOFT := 3.0
## The most fires from one fire, and the most drops from one splash.
const MOST_FIRES := 6
## Fire that lands this near a fire feeds it, and is no fire of its own.
const SAME_FIRE := 0.3
const MOST_DROPS := 60
## Lightning looks for iron this far round, and jumps on this often when it is stronger.
const FINDS_IRON := 3.0
const JUMPS := 3
const JUMPS_AFTER := 0.09
## Iron whose top is no more than this much lower than the tallest counts as as tall.
const AS_TALL := 0.15
## Seconds that it stays in iron, and in water.
const IN_WATER := 10.0
## How fast what lightning splits flies apart, in metres a second.
const SPLITS := 3.0
## How tall crystals of ice are, and how many times wider frost lies than they stand.
const FROST_LIES := 1.6
## Bushes and trees over a place that reaches this far, and no fewer than one.
const BUSHES := 2.0
const TREES := 0.9
## Headroom for whoever stands on ground that comes up, in metres.
const HEADROOM := 1.95
## Seconds from the dust to the ground that comes up through it.
const RISES_AFTER := 0.1


## One place where something lands, with everything an act can ask about it.
class Spot:
	extends RefCounted
	var at := Vector3.ZERO
	var normal := Vector3.UP
	## The thing, wall or ground that it is on. Null in the air and on open water.
	var body: Object
	## What that is made of. "" in the air, and "water" on open water.
	var stuff := ""
	## How it was going, in metres a second, if it flew.
	var way := Vector3.ZERO
	## How far from the middle it works, in metres: half of how wide it is.
	var reach := 0.5
	## How many times stronger: 0, 1 or 2.
	var hard := 0
	## How many times as long whatever it leaves stays.
	var long := 1.0
	var caster: Player
	## Where what it makes goes, and who says what happened.
	var world: Node
	var hud: Hud
	## The clocks of this casting, by what they are for. All its places share them, so
	## that one spell shows as one dial.
	var clocks: Dictionary[String, LastingSpell] = {}

	## What a ray found: {position, normal, collider}. Empty for a place in the air.
	func put(hit: Dictionary, in_the_air := Vector3.ZERO) -> Spot:
		at = hit.position if hit else in_the_air
		normal = hit.normal if hit else Vector3.UP
		body = hit.collider if hit else null
		stuff = Matter.current.stuff_of(body, at) if hit else ""
		return self

	## The same numbers at another place.
	func moved(hit: Dictionary) -> Spot:
		var other := Spot.new()
		other.way = way
		other.reach = reach
		other.hard = hard
		other.long = long
		other.caster = caster
		other.world = world
		other.hud = hud
		other.clocks = clocks
		return other.put(hit)

	func thing() -> Thing:
		return body as Thing

	## It is on the ground, a floor, a wall or furniture, and not on something loose.
	func is_on_ground() -> bool:
		return body != null and not body is Thing

	func is_open_water() -> bool:
		return stuff == "water" and body == null

	## Every loose thing this near, but not through a wall.
	func things(near: float) -> Array[Thing]:
		var found: Array[Thing] = []
		var from := at + normal * 0.08
		for one in Matter.current.things:
			if not one.is_inside_tree():
				continue
			var middle := one.middle()
			if one == body or middle.distance_to(at) < near + one.half_size() * 0.7 and (near < 0.6 or Matter.current.ray(from, middle, Matter.GROUND).is_empty()):
				found.append(one)
		return found

	## The ground below, up to this far down: {position, normal, collider}, or empty.
	func below(deep: float) -> Dictionary:
		if normal.y > 0.7 and is_on_ground() and (body as CollisionObject3D).collision_layer & Matter.GROUND:
			return {position = at, normal = normal, collider = body}
		return Matter.current.ray(at + normal * 0.1, at + normal * 0.1 + Vector3.DOWN * deep, Matter.GROUND)

	## A clock for what stays this long. It shows as a dial, and tapping that ends it.
	func after(seconds: float, element: String) -> LastingSpell:
		var key := "%s %s" % [element, seconds]
		if not is_instance_valid(clocks.get(key)):
			var clock := LastingSpell.new()
			clock.element = element
			clock.lasts = seconds
			world.add_child(clock)
			clocks[key] = clock
		return clocks[key]

	func say(title: String, words := "") -> void:
		if hud:
			hud.say(title, words)

	func show(effect: Flecks) -> Flecks:
		world.add_child(effect)
		return effect


## Does everything in a list at one place.
static func run(list: Array, spot: Spot) -> void:
	for act: Dictionary in list:
		match act.do:
			"burn": burn(spot, act)
			"wet": wet(spot, act)
			"push": push(spot, act)
			"freeze": freeze(spot, act)
			"strike": strike(spot, act)
			"grow": grow(spot, act)
			"raise": raise(spot, act)
			_: push_error("Acts has no \"%s\"." % act.do)


## Where an element goes when it is sent to a place. Lightning takes the tallest iron
## that it finds near there, and everything else goes where it is sent.
static func drawn_to(element: String, spot: Spot) -> void:
	if element != "lightning":
		return
	var iron := _tallest_iron(spot.at, FINDS_IRON, [])
	if iron:
		spot.at = Matter.current.at_top(iron)
		spot.normal = Vector3.UP
		spot.body = iron
		spot.stuff = iron.facts.stuff


# --- Fire ---------------------------------------------------------------------------------

## It lights what burns, warms, and dries. Hotter, it lights wet things too and iron goes
## soft. Hotter still, it melts stone.
static func burn(spot: Spot, with: Dictionary) -> void:
	var matter := Matter.current
	var hard: int = with.get("hard", spot.hard)
	var stays: float = (with.get("stays", SpellLine.STAYS.fire) as float) * spot.long
	var on_ground := spot.is_on_ground()
	matter.warm(spot.at, spot.reach + 1.0, Matter.STRIKE_WARMS)
	for thing in spot.things(spot.reach + 0.3):
		# The first heat dries a thing, and the next lights it. So the hotter the fire, the
		# less it minds frost and damp. The fire on the ground heats what is in it once too.
		var times := 1 + hard - int(on_ground and thing.middle().distance_to(spot.at) < 0.35)
		for n in times:
			if thing.lit or thing.burning >= 0.0 or thing.is_queued_for_deletion():
				break
			matter.heat(thing)
		if hard >= 1 and thing.facts.stuff in Matter.METALS:
			thing.hot = maxf(thing.hot, Matter.STAYS_HOT * SOFT)
	for wick in Furnishings.wicks(spot.at, spot.reach + 0.35):
		matter.heated.emit(wick)
	var dried := matter.water.drink(spot.at, spot.reach + 0.3, (with.get("dries", DRIES) as float) * (1.0 + 2.0 * hard))
	if dried > 0.05:
		spot.show(Flecks.burst("hiss", spot.at + spot.normal * 0.1, clampf(dried / DRIES, 0.5, 1.5)))
	if Ice.current:
		Ice.current.melt_near(spot.at, spot.reach + 0.5)
	matter.water.melt(spot.at, spot.reach + 0.5)
	if not on_ground:
		return
	# Round melted rock the fires stand at its rim.
	var rim := 0.0
	if hard >= 2 and spot.stuff in ["stone", "soil"] and spot.normal.y > 0.6:
		rim = _melt_stone(spot) * 0.8 + 0.15
	# As many fires as it is wide and hard, side by side.
	var lie := Shapes.upright_on(spot.normal)
	var fires := clampi(roundi(spot.reach * 2.0) + hard, 1, MOST_FIRES)
	for n in fires:
		var off := Vector2.from_angle(n * 2.4) * (rim if rim > 0.0 else sqrt(float(n) / fires) * spot.reach)
		var under := {position = spot.at, normal = spot.normal, collider = spot.body}
		if off != Vector2.ZERO:
			var there := spot.at + lie * Vector3(off.x, 0, off.y)
			under = matter.ray(there + spot.normal * 0.5, there - spot.normal * 0.8, Matter.GROUND | Matter.BIG)
		if under.is_empty() or under.collider is Mound:
			continue
		var stuff := matter.stuff_of(under.collider, under.position)
		var size := clampf(0.8 + 0.35 * hard, 0.7, 1.7)
		var burns := maxf(Blaze.BURNS_FOR.get(stuff, 1.6), stays)
		# Fire on a fire is one fire, which burns on as the new one would have.
		var burning := _burning_at(under.position, SAME_FIRE)
		if burning:
			burning.feed(size, burns)
			matter.heated.emit(under.position)
		else:
			matter.heat_spot(under.position, under.normal, stuff, size, "", burns)


static func _burning_at(at: Vector3, near: float) -> Blaze:
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at) < near:
			return blaze
	return null


## Rock that has melted, which cools to stone. Returns how far it reaches.
static func _melt_stone(spot: Spot) -> float:
	var lump := Mound.new()
	lump.wide = clampf(spot.reach * 1.6, 0.7, 4.5)
	lump.tall = clampf(lump.wide * 0.28, 0.12, 0.6)
	lump.is_molten = true
	lump.rider = spot.caster
	lump.position = spot.at
	lump.set_meta("stuff", "stone")
	spot.world.add_child(lump)
	return lump.wide


# --- Water --------------------------------------------------------------------------------

## So many litres: it wets, fills what can hold it, and puts out what burns. A lot of it
## carries things off.
static func wet(spot: Spot, with: Dictionary) -> void:
	var matter := Matter.current
	var litres: float = with.get("litres", SpellLine.LITRES[spot.hard])
	matter.douse_near(spot.at, spot.reach + 0.5 * sqrt(litres / SpellLine.LITRES[0]))
	if spot.stuff == "vine" and Beanstalk.at_spot(spot.at):
		Beanstalk.at_spot(spot.at).drink(minf(litres, 12.0))
		return
	var left := matter.catch_water(spot.thing(), litres) if spot.thing() else litres
	if left <= 0.0:
		return
	var lie := Shapes.upright_on(spot.normal)
	var drops := clampi(roundi(left * 6.0), 1, MOST_DROPS)
	for n in drops:
		var out := Vector2.from_angle(randf() * TAU)
		var from := sqrt(randf()) * maxf(spot.reach - 0.2, 0.12)
		var fast := randf_range(0.2, 1.7)
		matter.water.add_drop(spot.at + lie * Vector3(out.x * from, 0.08 + randf() * 0.12, out.y * from), lie * Vector3(out.x * fast, randf_range(0.6, 2.4), out.y * fast), left / drops)
	if litres >= SpellLine.LITRES[2]:
		# A wave carries things off.
		for thing in spot.things(spot.reach + 1.5):
			var off := (thing.middle() - spot.at).normalized() + Vector3.UP * 0.2
			thing.sleeping = false
			thing.apply_central_impulse(off * minf(litres * 3.0, thing.mass * 4.0))


# --- Air ----------------------------------------------------------------------------------

## A wind of so many metres a second. Thrown at the ground it runs on over it. Anywhere
## else it goes outwards, all round. It stays nowhere.
static func push(spot: Spot, with: Dictionary) -> void:
	var gust := Gust.new()
	gust.speed = with.get("speed", SpellLine.WINDS[spot.hard])
	var on := spot.way.slide(spot.normal)
	if spot.way.length() > 3.0 and on.length() > spot.way.length() * 0.6:
		gust.way = on.normalized()
		gust.reach = 1.5 + gust.speed * 0.42 + spot.reach
		gust.wide = maxf(0.9, spot.reach)
	else:
		gust.reach = 1.5 + gust.speed * 0.25 + spot.reach
	gust.position = spot.at + spot.normal * 0.25
	spot.world.add_child(gust)
	if gust.way:
		# What it takes along is seen to run on with it.
		var gone := spot.show(Flecks.lasting("fly air", gust.position, 1.0 + 0.5 * spot.hard, gust.way))
		gone.going = gust.way * gust.speed * 1.6
		var runs := gone.create_tween()
		runs.tween_property(gone, "global_position", gust.position + gust.way * gust.reach, gust.reach / (gust.speed * 1.6))
		runs.tween_callback(gone.finish)


# --- Ice ----------------------------------------------------------------------------------

## Frost: fires go out, water sets hard, and things get frost on them. Harder, crystals
## come up to stand on, and iron goes brittle. Hardest, it freezes open water thick
## enough to walk on.
static func freeze(spot: Spot, with: Dictionary) -> void:
	var matter := Matter.current
	var hard: int = with.get("hard", spot.hard)
	var stays: float = (with.get("stays", SpellLine.STAYS.ice) as float) * spot.long
	var reach := maxf(spot.reach, 0.6) * (FROST_LIES if hard >= 1 else 1.0)
	if spot.thing() and spot.reach < 0.6:
		spot.thing().chill()
	matter.freeze_near(spot.at, reach + 0.3, stays)
	if hard >= 1:
		for thing in spot.things(reach + 0.3):
			if thing.facts.stuff in Matter.METALS:
				thing.set_meta("brittle", true)
				spot.show(Flecks.burst("glints", thing.middle(), 0.5))
	if spot.is_open_water():
		if hard < 2:
			spot.say("The water is too deep", "Ice that is stronger twice freezes it thick enough to walk on.")
			return
		if Ice.current == null or not is_instance_valid(Ice.current.spell):
			var ice := Ice.new()
			ice.player = spot.caster
			ice.spell = spot.after(stays, "ice")
			spot.world.add_child(ice)
		Ice.current.spread(spot.at, maxf(reach * 2.0, 2.4))
		spot.say("The water sets hard", "Ice keeps forming under your feet for as long as it lasts. It's slippery.")
		return
	if not spot.is_on_ground():
		return
	if spot.stuff != "ice" and not Frost.covers(spot.at, reach):
		var frost := Frost.new()
		frost.normal = spot.normal
		frost.reach = reach
		frost.spell = spot.after(stays, "ice")
		frost.position = spot.at
		spot.world.add_child(frost)
	if hard >= 1 and spot.normal.y > 0.6:
		var ground := spot.below(1.0)
		if ground:
			var crystal := Crystal.new()
			crystal.tall = _room_over(ground.position, Crystal.TALL, spot.caster, spot.reach)
			crystal.wide = spot.reach
			crystal.spell = spot.after(stays, "ice")
			crystal.rider = spot.caster
			crystal.position = ground.position
			if crystal.tall > 0.25:
				spot.world.add_child(crystal)
			else:
				crystal.free()


# --- Lightning ----------------------------------------------------------------------------

## It strikes, and stays a while in iron and in water. Stronger, it jumps on to the next
## iron, three times. Stronger still, it splits stone and wood.
static func strike(spot: Spot, with: Dictionary) -> void:
	var hard: int = with.get("hard", spot.hard)
	var stays: float = (with.get("stays", SpellLine.STAYS.lightning) as float) * spot.long
	var struck: Array[Thing] = []
	_strike_at(spot, hard, stays, struck)
	if hard < 1:
		return
	# It jumps on, to whatever iron is nearest each time.
	var from := spot.at
	for n in JUMPS:
		await spot.world.get_tree().create_timer(JUMPS_AFTER).timeout
		var next := _tallest_iron(from, FINDS_IRON, struck)
		if next == null or not is_instance_valid(spot.world):
			return
		var there := spot.moved({position = Matter.current.at_top(next), normal = Vector3.UP, collider = next})
		spot.show(Flecks.between("bolt", from, there.at))
		spot.show(Flecks.burst("hit lightning", there.at, 0.75))
		_strike_at(there, hard, stays, struck)
		from = there.at


static func _strike_at(spot: Spot, hard: int, stays: float, struck: Array[Thing]) -> void:
	var matter := Matter.current
	var hit := spot.thing()
	if hit:
		struck.append(hit)
		hit.sleeping = false
		hit.apply_central_impulse(Vector3.UP * hit.mass * 1.4)
		if hit.facts.has("wick"):
			hit.light_up()
		if hit.facts.stuff in Matter.METALS:
			Charge.put_in(hit, stays)
	for wick in Furnishings.wicks(spot.at, 0.3):
		matter.heated.emit(wick)
	# Where it is wet, it stays in the water.
	if spot.stuff == "water" or matter.water.depth_at(spot.at) > Water.FILM:
		var live := spot.show(Flecks.lasting("live water", spot.at + Vector3.UP * 0.03, clampf(spot.reach * 2.0, 1.0, 2.0)))
		live.create_tween().tween_callback(live.finish).set_delay(IN_WATER * spot.long)
	if hard < 2:
		return
	# Stone and wood split, and what lies there flies apart.
	if spot.is_on_ground() and spot.stuff in ["stone", "wood", "soil"]:
		spot.show(Flecks.burst("splits", spot.at, 1.0, spot.normal))
	for thing in spot.things(spot.reach + 0.6):
		var off := thing.middle() - spot.at
		thing.sleeping = false
		thing.apply_central_impulse((Vector3(off.x, 0, off.z).normalized() + Vector3.UP * 0.6) * thing.mass * SPLITS)
		if thing.facts.stuff == "wood" and thing.burning < 0.0:
			matter.heat(thing)


## The iron whose top is highest within reach of a spot, but for those struck already. Of
## several that are as tall, it is the nearest.
static func _tallest_iron(at: Vector3, reach: float, but: Array[Thing]) -> Thing:
	var irons: Array[Thing] = []
	var highest := -INF
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not but.has(thing) and thing.facts.stuff in Matter.METALS and thing.middle().distance_to(at) <= reach:
			irons.append(thing)
			highest = maxf(highest, Matter.current.at_top(thing).y)
	var best: Thing = null
	for thing in irons:
		if Matter.current.at_top(thing).y > highest - AS_TALL and (best == null or thing.middle().distance_to(at) < best.middle().distance_to(at)):
			best = thing
	return best


# --- Nature -------------------------------------------------------------------------------

## What belongs there grows: flowers on soil, ferns on paving, lilies on water. Stronger,
## bushes come up out of soil. Stronger still, a tree.
static func grow(spot: Spot, with: Dictionary) -> void:
	var hard: int = with.get("hard", spot.hard)
	var pots := spot.things(spot.reach + 0.5).filter(func(pot: Thing) -> bool: return pot.facts.has("soil") and not pot.bloomed)
	for pot: Thing in pots:
		_wake(pot, spot)
	if spot.thing():
		if pots.is_empty():
			_plant(spot, maxf(spot.reach, 0.6), spot.thing())
		return
	if not spot.is_on_ground() and not spot.is_open_water():
		return
	# One patch reaches only so far, so a wide place gets a ring of them as well.
	var reach := clampf(spot.reach, 0.6, Growth.WIDEST)
	_plant(spot, reach, null, hard >= 1)
	if spot.reach > Growth.WIDEST + 0.5:
		for n in 5:
			var out := Vector2.from_angle(TAU * n / 5.0) * (spot.reach - reach * 0.5)
			var under := Matter.current.ray(spot.at + Vector3(out.x, 1.5, out.y), spot.at + Vector3(out.x, -3.0, out.y), Matter.GROUND)
			if under:
				_plant(spot.moved(under), reach * 0.7, null, hard >= 1)
	if hard < 1 or spot.is_open_water():
		return
	if spot.stuff != "soil" or spot.normal.y < 0.6:
		spot.say("Only flowers grow here", "Bushes and trees need soil to stand in.")
		return
	var trees := clampi(roundi(spot.reach * TREES), 1, 5) if hard >= 2 else 0
	var bushes := clampi(roundi(spot.reach * BUSHES), 1, 10) - (1 if trees > 0 and spot.reach < 1.0 else 0)
	for n in trees + bushes:
		var is_tree := n < trees
		var out := Vector2.from_angle(n * 2.4 + spot.at.x) * sqrt(float(n) / (trees + bushes)) * spot.reach
		var under := Matter.current.ray(spot.at + Vector3(out.x, 1.5, out.y), spot.at + Vector3(out.x, -3.0, out.y), Matter.GROUND)
		if under.is_empty() or Matter.current.stuff_of(under.collider, under.position) != "soil":
			continue
		if is_tree and _room_over(under.position, 5.0, null, 0.0) < 5.0:
			spot.say("There's no room for a tree", "It needs open sky over it.")
			is_tree = false
		var shrub := Shrub.new()
		shrub.kind = "tree" if is_tree else "bush"
		shrub.size = randf_range(0.8, 1.05) if is_tree else randf_range(0.5, 0.75)
		shrub.position = under.position + Vector3.DOWN * (0.15 if is_tree else 0.0)
		shrub.rider = spot.caster
		spot.world.add_child(shrub)


## Something grows here, or on this thing. What comes up depends on what is there.
static func _plant(spot: Spot, reach: float, on: Thing, lush := false) -> void:
	var old := Growth.at_spot(spot.at, on)
	if old:
		old.refresh()
		return
	var growth := Growth.new()
	growth.player = spot.caster
	growth.host = on
	growth.normal = spot.normal
	growth.lush = lush
	if on:
		growth.stuff = on.facts.stuff
		growth.reach = maxf(on.half_size(), 0.16) * clampf(reach, 0.8, 1.6)
		growth.lush = lush or on.damp > 0.0
		growth.position = on.mesh.mesh.get_aabb().get_center()
		on.look.add_child(growth)
		return
	growth.stuff = spot.stuff
	growth.open_water = spot.is_open_water()
	growth.reach = clampf(reach, 0.45, Growth.WIDEST)
	growth.lush = lush or Matter.current.water.depth_at(spot.at) > 0.001
	# Things grow well in ash, and over the mark that a fire left.
	for blaze: Blaze in Matter.current.blazes.duplicate():
		if blaze.global_position.distance_to(spot.at) < 1.0 and not blaze.is_burning():
			growth.ash = growth.ash or blaze.stuff == "soil"
			blaze.heal()
	growth.position = spot.at
	spot.world.add_child(growth)


## A plant in a pot flowers, unless its soil is dry.
static func _wake(pot: Thing, spot: Spot) -> void:
	var sprout := func(amount: float) -> void: pot.skin.set_shader_parameter("sprout", amount)
	var come_up := pot.create_tween()
	if pot.wet_for <= 0.0:
		come_up.tween_method(sprout, 1.0, 1.18, 0.5).set_trans(Tween.TRANS_SINE)
		come_up.tween_interval(1.0)
		come_up.tween_method(sprout, 1.18, 1.06, 0.8)
		spot.say("It lifts its head a little", "The soil is dry. Water it first.")
		return
	come_up.tween_method(sprout, 1.0, 0.25, 0.25)
	come_up.tween_callback(func() -> void:
		pot.bloom()
		Inventory.current.changed.emit())
	come_up.tween_method(sprout, 0.25, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	spot.show(Flecks.burst("blooms", pot.middle() + Vector3.UP * 0.1, 0.5))
	spot.say("The plant lifts its head", "It has come into flower.")


# --- Earth --------------------------------------------------------------------------------

## The ground comes up so many metres, with whoever stands on it. It stays for good.
static func raise(spot: Spot, with: Dictionary) -> void:
	var ground := spot.below(5.0)
	if ground.is_empty():
		return
	var matter := Matter.current
	var wide := maxf(spot.reach, 0.5)
	var tall := _room_over(ground.position, with.get("tall", SpellLine.RISES[spot.hard]), spot.caster, wide)
	if tall < 0.25:
		spot.say("There's no room here", "The ground can't come up under a roof this low.")
		return
	var heap := Mound.new()
	heap.pillar = true
	heap.wide = wide
	heap.tall = tall
	heap.skin = matter.floor_skin(ground.position)
	heap.rider = spot.caster
	heap.position = ground.position
	heap.set_meta("stuff", matter.stuff_of(ground.collider, ground.position))
	# The dust is first, and the ground comes up through it.
	await spot.world.get_tree().create_timer(RISES_AFTER).timeout
	if not is_instance_valid(spot.world):
		heap.free()
		return
	spot.world.add_child(heap)
	if spot.caster:
		spot.caster.arm().shake(clampf(0.03 * tall * wide, 0.02, 0.1))


## How high something can come up here before it meets a roof. Whoever stands on it needs
## room for their head as well.
static func _room_over(at: Vector3, tall: float, rider: Player, wide: float) -> float:
	var rides := rider != null and Vector2(rider.global_position.x - at.x, rider.global_position.z - at.z).length() < wide
	var need := tall + (HEADROOM if rides else 0.1)
	var roof := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.UP * (need + 0.3), Matter.GROUND)
	return tall if roof.is_empty() else minf(tall, roof.position.y - at.y - (HEADROOM if rides else 0.1))

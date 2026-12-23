class_name MoreActs
extends RefCounted
## The nine building blocks that only the mixes need, and the words that the first seven
## have learned for them. Each takes a place and an act with its numbers worked out, and
## gives back whether it found anything to do. See Acts.
##
## Where an act works on something that isn't there, and the spell has that element in it,
## the spell brings it: a line with fire and ice in it leaves warm water also where no ice
## was. Two acts never do that, `lift` and `break`: iron and stone have to be there.

## Seconds that the leaves of the file stay if it has no number for it.
const USUAL := 20.0
## A whirl of sand that takes in more is never wider than this, in metres, nor drawn bigger, and
## no cloud that is gone sooner than this many seconds has a dial.
const WIDEST := 4.5
const BIGGEST := 3.0
const SHORT := 4.0
## Steam takes this much water with it, and rain, in litres.
const TAKES := 5.0
## Plants up to this far from where a fire began catch from it.
const FIRE_GOES := 7.0
## The plants that a spell brought have come up by then, in seconds, and can burn.
const COME_UP := 0.55
## Seconds that the fire stays where it began to run through the plants.
const BEGAN := 4.0
## Lava runs downhill in lumps: so many more, this many seconds apart, each so much smaller.
const RUNS_DOWN := 2
const RUNS_AFTER := 1.3
const SMALLER := 0.8
## Ground that slopes less than this is level for it.
const LEVEL := 0.04
## The halves of a split stone move this far apart, in metres, and lean this much.
const APART := 0.42
const LEANS := 0.2
## Stones that a spell brings to make something of, in metres.
const STONE := 0.6
## Mushrooms come up at the foot of what is no higher than this over the ground, in metres.
const FOOT := 4.0
## Litres that every crop gets with the water of a spell.
const SOAKS := 0.6
## What is as tall as a person already gets no more than so many times as big in good soil.
const MOST_BIGGER := 1.5
## Mud this near to the fire is baked with it, in metres.
const BAKES := 1.5


## Seconds that what a line leaves stays: what the act says, or else what the file says for
## it, times Longer.
static func stays(spot: Acts.Spot, with: Dictionary) -> float:
	if with.has("stays"):
		return spot.lasts(with)
	var left: Dictionary = Seven.leftovers().get(spot.rule.get("leaves", ""), {})
	var seconds: Variant = left.get("seconds", USUAL)
	return INF if seconds is String else (seconds as float) * spot.long


# --- In the air ---------------------------------------------------------------------------

## Makes a cloud over a place, or makes the one that is there into this.
static func cloud(spot: Acts.Spot, with: Dictionary) -> bool:
	return new_cloud(spot, with) != null


## The same, for whoever wants to do more with it. `looks` is an effect that it is drawn as, if
## that isn't the one of its name.
static func new_cloud(spot: Acts.Spot, with: Dictionary) -> Cloud:
	var what: String = with.what
	var matter := Matter.current
	var ground := spot.below(9.0)
	var at: Vector3 = ground.position if ground else spot.at
	at.y = maxf(at.y, matter.water_top(at))
	var made := Cloud.new()
	made.what = what
	# Steam that somebody sends off goes low over the ground, as a bank of fog.
	made.looks = with.get("looks", "fog" if what == "steam" and with.get("way", "") == "aim" else "")
	made.reach = with.get("reach", maxf(spot.reach, 1.0))
	made.big = spot.big_of(made.looks if made.looks and made.looks != "fog" else what) * clampf(1.0 + (spot.reach - Cards.REACH) * 0.3, 1.0, 1.8)
	var there := Cloud.over(spot.at) if Cloud.IS.has(what) or what == "downpour" else null
	if there:
		at = there.global_position
		made.reach = with.get("reach", there.reach)
		if with.has("wider"):
			made.reach = minf(there.reach * (with.wider as float), WIDEST)
			made.big = minf(there.big * made.big, BIGGEST)
		there.finish(true)
	elif with.has("wider"):
		made.free()
		return null
	made.seconds = stays(spot, with) if what != "snow cloud" or with.has("stays") else 3.0 * spot.long
	if what == "blizzard":
		# It is as wide as what it hides.
		made.big = maxf(made.big, made.reach / Cloud.STORM_IS_WIDE)
	if with.has("way"):
		var speed := (with.far as float) / made.seconds if with.has("far") else with.get("goes", Cloud.DRIFTS) as float
		made.drift = (SkyActs.sent(spot) if with.way == "aim" else Cloud.WIND) * minf(speed, Cloud.FASTEST)
	made.hard = spot.hard
	made.caster = spot.caster
	made.hud = spot.hud
	# What only pours for a moment has no dial.
	made.spell = spot.after_line(made.seconds) if made.seconds > SHORT else null
	made.position = at
	match what:
		"steam":
			# The fire goes out at the hit, and the water goes up in it. Lava is stone at once.
			matter.douse_near(spot.at, maxf(spot.reach, 0.6))
			matter.water.drink(spot.at, made.reach, TAKES)
			var lava := Mound.molten_at(spot.at)
			if lava:
				lava.quench()
			spot.show(Flecks.burst("hiss", spot.at + spot.normal * 0.1, Acts.BIG[spot.hard]))
		"rain cloud":
			matter.water.drink(spot.at, made.reach, TAKES)
		"storm cloud":
			var live := LiveWater.at_spot(spot.at)
			if live:
				live.finish()
		"sandstorm":
			# A dune that nothing holds goes up in it again.
			var dune := Mound.at_spot(spot.at) as Dune
			if dune:
				dune.blow_away()
	spot.world.add_child(made)
	if with.get("way", "") == "aim":
		SkyActs.see_off(made)
	return made


## Lays snow, ash, dust or sand on the ground, which comes from the middle outwards. With
## "nothing" it takes away what lies there.
static func cover(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.what == "nothing":
		return GroundActs.uncover(spot)
	if with.get("thick", 0.0) >= Dune.HEAPS:
		return Dune.bury(spot, with)
	var ground := spot.below(6.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var what: String = with.what
	var reach := maxf(with.get("reach", maxf(spot.reach, 1.0)), 0.6)
	if spot.raised is Dune:
		# It lies round the foot of it as well.
		reach = maxf(reach, spot.raised.wide + 0.6)
	if what == "snow":
		for blaze in Matter.current.blazes:
			if blaze.is_burning() and blaze.global_position.distance_to(ground.position) < reach:
				blaze.put_out()
	Cover.lay(ground.position, what, with.get("thick", 0.02), reach, with.get("over", 1.0), (Cover.STAYS[what] as float) * spot.long)
	return true


# --- On the ground ------------------------------------------------------------------------

## Lightning stays in the water, and runs through all that touches it. For no time at all,
## it is gone from there.
static func charge(spot: Acts.Spot, with: Dictionary) -> bool:
	var seconds := stays(spot, with)
	if seconds <= 0.0:
		var there := LiveWater.at_spot(spot.at)
		if there:
			there.finish()
		return there != null
	if seconds == INF:
		# Only ice keeps it for good.
		return LitIce.keep(spot)
	if spot.rule.get("on", "") == "storm cloud":
		return SkyActs.puddles_live(spot, seconds)
	if not Acts.is_there("water", spot) and not Acts.is_there("mud", spot):
		if not spot.brings("water"):
			return false
		Acts.wet(spot, Acts.usual("wet", spot))
		later(spot, Acts.WATER_LANDS, func(now: Acts.Spot) -> void: _electrify(now, seconds))
		return true
	_electrify(spot, seconds)
	return true


static func _electrify(spot: Acts.Spot, seconds: float) -> void:
	LiveWater.make(spot, maxf(spot.reach, 0.6), seconds, spot.big_of("live water"))


## All the ice within reach is water at once, and what slept under it wakes.
static func melt(spot: Acts.Spot, with: Dictionary) -> bool:
	var matter := Matter.current
	var reach: float = with.get("reach", maxf(spot.reach, 1.0) + 0.3)
	if with.get("what", "") == "all":
		reach = maxf(reach, GroundActs.whole_sheet(spot) + 0.5)
	var over: float = with.get("over", 0.85)
	var had := matter.water.is_frozen(spot.at)
	matter.water.melt(spot.at, reach)
	matter.warm(spot.at, reach + 0.5, over + 0.5)
	if Ice.current and Ice.holds(spot.at):
		had = true
		Ice.current.melt_near(spot.at, reach + 0.6)
	for frost: Frost in Frost.all.duplicate():
		if frost.global_position.distance_to(spot.at) < reach + frost.reach * 0.5:
			had = true
			frost.melt()
	for mound: Mound in Mound.all.duplicate():
		if mound is Crystal and mound.global_position.distance_to(spot.at) < reach + mound.wide * 0.5:
			had = true
			mound.sink()
	var snow := Cover.at_spot(spot.at, "snow")
	if snow:
		had = true
		snow.melt(over)
	for growth in Growth.around(spot.at, reach):
		if growth.asleep:
			had = true
			growth.wake()
	for shrub in Shrub.around(spot.at, reach, true):
		had = true
		shrub.wake()
	for thing in spot.things(reach):
		if thing.frozen > 0.0 or thing.cold > 0.0:
			had = true
			thing.thaw()
			thing.cold = minf(thing.cold, 0.05)
	if had:
		return true
	if spot.brings("ice") or spot.brings("water"):
		# The ice of the spell itself has gone to warm water.
		return Acts.wet(spot, Acts.usual("wet", spot))
	return false


## The ground melts, glows, and runs downhill for as long as it is hot. Then it is stone. On
## open water it is that at once, and stands out of it.
##
## With `wider` the lava that is there already spreads. At the top of a volcano that an act
## before this has made, it keeps that going.
static func heat(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.get("at", "") == "top":
		var cone := spot.raised as Volcano
		if cone:
			cone.spits_for = stays(spot, with)
		return cone != null
	if with.has("wider"):
		return GroundActs.boil_over(spot, with)
	if spot.is_open_water():
		return GroundActs.stepping_stone(spot)
	var ground := spot.below(5.0)
	if ground.is_empty():
		return false
	var at := spot.moved(ground)
	var wide := maxf(with.get("reach", 0.9), 0.5)
	for mound in raised_near(at, 0.3):
		mound.sink()
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at.at) < wide:
			blaze.put_out()
	var hot_for := stays(spot, with)
	_pool_of_lava(at, wide, with.get("deep", 0.12), hot_for)
	var downhill := Vector3(at.normal.x, 0.0, at.normal.z)
	if downhill.length() > LEVEL:
		for n in RUNS_DOWN:
			_run_down(at, downhill.normalized(), wide, with.get("deep", 0.12), n + 1, hot_for)
	return true


static func _pool_of_lava(spot: Acts.Spot, wide: float, deep: float, hot_for: float) -> void:
	var lump := Acts.melt_stone(spot, wide, maxf(deep, 0.08))
	lump.cools_in = hot_for
	lump.bubbles = spot.show(Flecks.lasting("lava", spot.at + Vector3.UP * deep * 0.6, spot.big_of("lava") * clampf(wide / 0.9, 0.75, 1.5)))


## The next lump of it comes out further down the slope.
static func _run_down(spot: Acts.Spot, way: Vector3, wide: float, deep: float, nth: int, hot_for: float) -> void:
	await spot.world.get_tree().create_timer(RUNS_AFTER * nth, false).timeout
	if not is_instance_valid(spot.world):
		return
	var from := spot.at + way * wide * 1.1 * nth + Vector3.UP * 0.8
	var under := Matter.current.ray(from, from + Vector3.DOWN * 2.6, Matter.GROUND)
	if under and under.position.y < spot.at.y + 0.1:
		_pool_of_lava(spot.moved(under), wide * pow(SMALLER, nth), deep, maxf(hot_for - RUNS_AFTER * nth, 1.0))


## What was there becomes something else, in the same place.
static func turn(spot: Acts.Spot, with: Dictionary) -> bool:
	match with.into:
		"living wall":
			return _living_wall(spot, with)
		"winter sleep":
			return _winter_sleep(spot, with)
		"magnet stone":
			return _magnet_stone(spot, with)
		"brick":
			return BrickSlab.bake(spot, maxf(with.get("reach", spot.reach), BAKES))
		"black stone":
			return GroundActs.black_stone(spot)
		"black glass":
			return BlackGlass.set_hard(spot)
		"black soil":
			return GroundActs.black_soil(spot, with)
		"bog":
			return Bog.open(spot, with)
	return false


## The stones here to make something of: the one that the act before this has brought up, or
## those that stand here already.
static func _stones_at(spot: Acts.Spot) -> Array[Mound]:
	if not is_instance_valid(spot.raised):
		return raised_near(spot, 0.4).filter(func(one: Mound) -> bool: return not one is Dune)
	var stones: Array[Mound] = [spot.raised]
	return stones


## A stone that plants grow all over. Their roots hold it for good. On the wall of a house
## the plants grow, and the wall stays what it is.
static func _living_wall(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = with.get("reach", 1.5)
	var arch := Left.at_spot(spot.at, "bare stones") as LeafDoor
	if arch:
		arch.grow_again()
		return true
	if spot.raised == null and absf(spot.normal.y) < 0.5 and spot.is_on_ground():
		var over := Growth.at_spot(spot.at)
		if over == null:
			Acts.plant(spot, reach, null, true)
			over = Growth.at_spot(spot.at)
		if over:
			over.holds_wall = true
		return over != null
	var stones := _stones_at(spot)
	if stones.is_empty():
		if not spot.brings("earth"):
			return false
		var stone := Acts.new_mound(spot, Acts.usual("raise", spot))
		if stone == null:
			return false
		stones.append(stone)
	var turned := false
	for stone in stones:
		if stone.what == "living wall":
			continue
		var magnet := MagnetStone.on(stone)
		if magnet:
			magnet.finish()
		stone.what = "living wall"
		_grow_over(stone, spot)
		turned = true
	return turned


## Once the stone is up, plants come out on top of it and on two of its sides.
static func _grow_over(stone: Mound, spot: Acts.Spot) -> void:
	await spot.world.get_tree().create_timer(Acts.RISES_AFTER + stone.rises_in + 0.05, false).timeout
	if not is_instance_valid(stone) or not stone.is_inside_tree():
		return
	var foot := Vector3(stone.global_position.x, stone.top - stone.tall, stone.global_position.z)
	var sides := [[foot + Vector3.UP * stone.tall, Vector3.UP, stone.wide * 0.75]]
	var turned := Vector3(spot.way.x, 0.0, spot.way.z).normalized() if Vector2(spot.way.x, spot.way.z).length() > 0.1 else Vector3.FORWARD
	for side: Vector3 in [-turned, turned]:
		sides.append([foot + side * stone.wide * 0.85 + Vector3.UP * stone.tall * 0.35, (side + Vector3.UP * 0.12).normalized(), clampf(stone.tall * 0.7, 0.45, 1.2)])
	for side: Array in sides:
		var growth := Growth.new()
		growth.player = spot.caster
		growth.normal = side[1]
		growth.tags = ["stone"]
		growth.lush = true
		growth.reach = side[2]
		growth.position = side[0]
		growth.holds_wall = true
		growth.tree_exited.connect(stone.lose_plant)
		spot.world.add_child(growth)


## What grows there stops as it is, white all over.
static func _winter_sleep(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = with.get("reach", 1.0)
	var asleep := 0
	for growth in Growth.around(spot.at, reach):
		growth.sleep()
		asleep += 1
	for shrub in Shrub.around(spot.at, reach):
		shrub.sleep()
		asleep += 1
	if asleep > 0:
		return true
	if not spot.brings("nature") or not spot.is_on_ground():
		return false
	# The spell has the plants in it.
	Acts.plant(spot, maxf(reach, 0.6), null)
	later(spot, COME_UP * 1.6, func(now: Acts.Spot) -> void:
		for growth in Growth.around(now.at, 0.4):
			growth.sleep())
	return true


## The stone that is there becomes a magnet. The spell brings one if none is.
static func _magnet_stone(spot: Acts.Spot, with: Dictionary) -> bool:
	var stones := _stones_at(spot)
	var stone: Mound = stones[0] if not stones.is_empty() else null
	var before := MagnetStone.on(stone) if stone else null
	if before:
		before.finish()
	if stone == null:
		if not spot.brings("earth"):
			return false
		stone = Acts.new_mound(spot, {tall = STONE * Cards.step_of(spot.hard)})
		if stone == null:
			return false
	var magnet := MagnetStone.new()
	magnet.mound = stone
	magnet.reach = 4.0 + maxf(spot.reach - 0.5, 0.0)
	magnet.kilos = 40.0 * Cards.step_of(spot.hard)
	magnet.spell = spot.after_line(stays(spot, with))
	magnet.position = Vector3(stone.position.x, spot.at.y, stone.position.z)
	_when_up(magnet, stone, spot)
	return true


static func _when_up(magnet: MagnetStone, stone: Mound, spot: Acts.Spot) -> void:
	if not stone.is_inside_tree():
		await spot.world.get_tree().create_timer(Acts.RISES_AFTER + 0.1, false).timeout
	if not is_instance_valid(stone) or not stone.is_inside_tree():
		magnet.free()
		return
	magnet.position.y = stone.top - stone.tall * 0.5
	spot.world.add_child(magnet)


# --- What stands there --------------------------------------------------------------------

## Every piece of iron within reach weighs nothing for a while.
static func lift(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.what == "this":
		return IronActs.lift_this(spot, with)
	var count := 0
	for thing in spot.things(with.get("reach", maxf(spot.reach, 0.5) + 1.0)):
		if Reactions.takes(with, thing.facts.tags) and not thing.facts.has("rooted"):
			var lifted := Lifted.lift(thing, with.get("high", 1.0), spot.after_line(stays(spot, with)))
			if with.has("glides"):
				lifted.point_along(spot.way if Vector2(spot.way.x, spot.way.z).length() > 0.1 or spot.caster == null else spot.caster.facing())
			count += 1
	return count > 0


## Everything within reach that opens flies open: doors, windows, cupboards and chests. "this"
## is a living wall, where a door of leaves opens.
static func open(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.get("what", "") == "this":
		return LeafDoor.open_in(spot, with)
	var reach: float = with.get("reach", spot.reach + 1.0)
	return DoorsAndWindows.fly_open(with, spot.at, reach, spot.caster) + Furnishings.fly_open(with, spot.at, reach) > 0


## What can break does: with "cracked" only what has a crack already, or is brittle, and
## with "stone" clay and stone. A stone that a spell has raised splits in two.
static func break_it(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.get("at", "") == "where it lands":
		# What the act before this has sent down sees to that.
		return true
	if with.get("what") is Array:
		return SkyActs.break_panes(spot, with)
	var count := 0
	for thing in spot.things(with.get("reach", maxf(spot.reach, 0.5) + 0.3)):
		if thing.facts.has("breaks_into") and Reactions.takes(with, thing.tags()):
			break_up(thing)
			count += 1
	if with.get("what", "") == "stone":
		for stone in raised_near(spot, 0.3):
			if stone is Dune:
				continue
			_split(stone, spot)
			count += 1
	return count > 0


## It falls into the pieces that it is made of. Somebody can mend it again.
static func break_up(thing: Thing) -> void:
	var at := thing.global_position
	var home := thing.home
	var world := thing.get_parent()
	var pieces: Array = thing.facts.breaks_into
	Matter.current.add_child(Flecks.burst("dust", thing.middle(), 0.5))
	Matter.current.remove(thing)
	for n in pieces.size():
		var piece := Items.make(pieces[n])
		var out := Vector2.from_angle(TAU * n / pieces.size()) * 0.12
		piece.position = at + Vector3(out.x, 0.08 + 0.05 * n, out.y)
		piece.rotation.y = randf() * TAU
		piece.home = home
		world.add_child(piece)
		piece.apply_central_impulse(Vector3(out.x, 0.4, out.y) * piece.mass * 5.0)


## Two halves, each to its side.
static func _split(stone: Mound, spot: Acts.Spot) -> void:
	var foot := Vector3(stone.global_position.x, stone.top - stone.tall, stone.global_position.z)
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z).normalized() if Vector2(spot.way.x, spot.way.z).length() > 0.1 else Vector3.FORWARD
	var aside := ahead.cross(Vector3.UP).normalized()
	for side: float in [-1.0, 1.0]:
		var half := Mound.new()
		half.pillar = stone.pillar
		half.wide = maxf(stone.wide * 0.62, 0.3)
		half.tall = stone.tall
		half.skin = stone.skin
		half.rises_in = 0.01
		half.rider = spot.caster
		var stands := foot + aside * side * stone.wide * 0.35
		half.position = stands
		half.made_of = stone.made_of
		spot.world.add_child(half)
		# It is up at once, and then goes aside.
		var parts := half.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		parts.tween_interval(0.05)
		parts.tween_property(half, "position", stands + aside * side * APART, 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		parts.parallel().tween_property(half, "rotation", ahead * side * -LEANS, 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	Mound.all.erase(stone)
	stone.queue_free()


## Ground that a spell has raised and that hasn't melted, within reach of a place.
static func raised_near(spot: Acts.Spot, near: float) -> Array[Mound]:
	var found: Array[Mound] = []
	for mound in Mound.all:
		var off := spot.at - mound.global_position
		if mound.what != "ice" and not mound.is_molten and Vector2(off.x, off.z).length() < mound.wide + near and off.y > -0.6 and off.y < mound.tall + 0.6:
			found.append(mound)
	return found


# --- What grows ---------------------------------------------------------------------------

## One thing that grows, where what it needs is there.
static func grow_what(spot: Acts.Spot, with: Dictionary) -> bool:
	match with.what:
		"crops":
			return GroundActs.field(spot, with) if with.has("rows") else _ripen(spot)
		"frost flowers":
			return FrostFlowers.open_on(spot, with)
		"snowdrops":
			return GroundActs.snowdrops(spot, with)
		"beanstalk":
			return _beanstalk(spot, with)
		"great leaves":
			return _great_leaves(spot, with)
		"mushrooms":
			return _mushrooms(spot, with)
		"mushroom steps":
			return MushroomSteps.grow_up(spot, with)
		"glow reeds":
			return SkyActs.glow_reeds(spot, with)
		"moss and ferns":
			return SkyActs.moss_and_ferns(spot, with)
		"flowers":
			return SkyActs.flower_rain(spot, with)
		"beach grass":
			return SkyActs.beach_grass(spot, with)
		"roots":
			# They have come up already to tie something.
			return Left.at_spot(spot.at, "roots") != null
	return false


## Every crop within reach drinks and is ripe at once. Now that is the plants in pots.
static func _ripen(spot: Acts.Spot) -> bool:
	var pots := spot.things(spot.reach + 0.5).filter(func(pot: Thing) -> bool: return pot.facts.has("soil") and not pot.bloomed)
	for pot: Thing in pots:
		Matter.current.catch_water(pot, SOAKS)
		Acts.wake(pot, spot)
	return not pots.is_empty()


## A stalk to climb. On a wall it grows at the foot of it, as far as the top. One that
## stands there drinks, and is taller for it.
static func _beanstalk(spot: Acts.Spot, with: Dictionary) -> bool:
	var there := Beanstalk.at_spot(spot.at)
	var on_wall: bool = with.get("where", "soil") == "wall"
	if there:
		# The line for soil comes before the one for a wall, and has seen to it.
		if not on_wall:
			there.drink((with.get("tall", Beanstalk.TALL) as float) * 1.5)
		return not on_wall
	var tall := minf((with.get("tall", Beanstalk.TALL) as float) * minf(Cover.bigger_at(spot.at), MOST_BIGGER), Beanstalk.TALLEST)
	var foot := spot.at
	if on_wall:
		var under := _foot_of(spot, 12.0)
		if under.is_empty():
			return false
		foot = under.position
	elif not Reactions.takes(with, spot.tags) or spot.normal.y < 0.6 or not spot.is_on_ground():
		return false
	var room := Beanstalk.plan(foot, tall)
	if room.is_empty():
		spot.say("There's no room for a stalk", "It needs open sky over it.")
		return false
	var stalk := Beanstalk.new()
	stalk.player = spot.caster
	stalk.full = room.full
	stalk.lean = room.lean
	stalk.spell = spot.after_line(stays(spot, with))
	stalk.position = room.at
	spot.world.add_child(stalk)
	spot.say("A beanstalk shoots up", "Walk into it to climb. Water makes it taller.")
	return true


## The ground just before the foot of a wall or a tree, no further down than this. Empty if
## the place isn't on one.
static func _foot_of(spot: Acts.Spot, deep: float) -> Dictionary:
	if absf(spot.normal.y) > 0.5 or not spot.is_on_ground():
		return {}
	var out := spot.at + Vector3(spot.normal.x, 0.0, spot.normal.z).normalized() * 0.8
	return Matter.current.ray(out + Vector3.UP * 0.2, out + Vector3.DOWN * deep, Matter.GROUND)


static func _great_leaves(spot: Acts.Spot, with: Dictionary) -> bool:
	if not spot.is_open_water():
		return false
	var leaves := GreatLeaves.new()
	leaves.many = with.get("many", 3)
	leaves.reach = with.get("reach", 1.2)
	leaves.player = spot.caster
	leaves.spell = spot.after_line(stays(spot, with))
	leaves.position = spot.at
	spot.world.add_child(leaves)
	return true


## On the ground, or at the foot of the tree or the wall that it landed on.
static func _mushrooms(spot: Acts.Spot, with: Dictionary) -> bool:
	var foot := _foot_of(spot, FOOT)
	if foot:
		spot = spot.moved(foot)
	# Where some stand, the new ones take their place, wherever on them it landed.
	var there := Mushrooms.at_spot(spot.at)
	if there == null and (not spot.is_on_ground() or spot.normal.y < 0.6 or spot.is_open_water()):
		return false
	if there:
		there.wither(0.5)
	var those := Mushrooms.new()
	var many: Variant = with.get("many", 5)
	those.many = randi_range(int(many[0] as float), int(many[1] as float)) if many is Array else int(many as float)
	those.tall = (with.get("tall", 1.4) as float) * minf(Cover.bigger_at(spot.at), MOST_BIGGER)
	those.reach = with.get("reach", 1.2)
	those.each = with.get("each", 0.11)
	those.hard = spot.hard
	those.player = spot.caster
	those.position = there.global_position if there else spot.at
	spot.world.add_child(those)
	return true


# --- What burns ---------------------------------------------------------------------------

## Fire that runs from plant to plant, outwards, so many metres a second. If nothing grows
## there, the plants are in the spell too.
static func wildfire(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach := maxf(spot.reach, 0.6) + 0.6
	var waits := 0.0
	# A tree of the island and a bed of herbs burn where they are hit.
	if not spot.tags.has("plant") and Growth.around(spot.at, reach).is_empty() and Shrub.around(spot.at, reach).is_empty() and Mushrooms.at_spot(spot.at) == null:
		if not spot.brings("nature") or not spot.is_on_ground():
			return false
		Acts.plant(spot, maxf(spot.reach, 0.9), null)
		waits = COME_UP
	_run_through(spot, with.get("runs", 2.6), waits)
	return true


## The next plant catches as the fire gets to it.
static func _run_through(spot: Acts.Spot, runs: float, waits: float) -> void:
	var tree := spot.world.get_tree()
	if waits > 0.0:
		await tree.create_timer(waits, false).timeout
		if not is_instance_valid(spot.world):
			return
	var plants: Array[Node3D] = []
	for growth in Growth.around(spot.at, FIRE_GOES + maxf(spot.reach - 0.5, 0.0)):
		plants.append(growth)
	for shrub in Shrub.around(spot.at, FIRE_GOES + maxf(spot.reach - 0.5, 0.0)):
		plants.append(shrub)
	plants.sort_custom(func(one: Node3D, other: Node3D) -> bool: return one.global_position.distance_squared_to(spot.at) < other.global_position.distance_squared_to(spot.at))
	var began := spot.again()
	if began.is_on_ground():
		Matter.current.heat_spot(began.hit, 0.9, "", Acts.burns_on(began.tags, BEGAN * spot.long))
	var now := 0.0
	for plant: Node3D in plants:
		if not is_instance_valid(plant):
			continue
		var after := plant.global_position.distance_to(spot.at) / runs
		if after > now + 0.02:
			await tree.create_timer(after - now, false).timeout
			now = after
		if is_instance_valid(plant) and plant.is_inside_tree():
			Matter.current.heated.emit(plant.global_position + Vector3.UP * 0.3)


## A wave of flame that rolls on the way the spell goes.
static func fire_wave(spot: Acts.Spot, with: Dictionary) -> bool:
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	if ahead.length() < 0.1:
		ahead = spot.caster.facing() if spot.caster else Vector3.BACK
	var wave := FireWave.new()
	wave.way = ahead.normalized()
	wave.speed = with.runs
	wave.far = with.get("far", 8.0)
	wave.stays = spot.lasts(with)
	wave.wide = maxf(FireWave.WIDE, spot.reach)
	wave.hard = spot.hard
	var ground := spot.below(4.0)
	wave.position = ground.position if ground else spot.at
	spot.world.add_child(wave)
	return true


## Calls this for the place as it is so many seconds from now.
static func later(spot: Acts.Spot, seconds: float, what: Callable) -> void:
	await spot.world.get_tree().create_timer(seconds, false).timeout
	if is_instance_valid(spot.world):
		what.call(spot.again())

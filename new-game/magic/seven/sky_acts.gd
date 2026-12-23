class_name SkyActs
extends RefCounted
## What the building blocks can do with live water, steam, and the clouds and the flying sand
## that a spell has left: the words that only the lines of elements.json for those five need.
## Each takes a place and an act with its numbers worked out, as in Acts, and gives back
## whether it found anything to do.

## Seconds that petals fall out of a cloud, and how far the flowers reach where it has been
## before.
const PETALS_FALL := 5.0
const HAS_BEEN := 1.3
## What comes up in a rain of flowers: which, how many of it for each that the line asks for,
## and how tall, in metres.
const FLOWERS := [[Growth.GRASS, 1.3, 0.42], [Growth.DAISY, 0.8, 0.5], [Growth.BLUEBELL, 0.8, 0.46], [Growth.FOXGLOVE, 0.35, 1.0], [Growth.DAFFODIL, 0.75, 0.5], [Growth.PARSLEY, 0.3, 0.8], [Growth.CROCUS, 0.6, 0.24]]
## What grows in a hothouse, on the ground and on a wall, and how many walls there can be.
const FERNS := [[Growth.FERN, 18, 0.82], [Growth.FERN, 16, 0.46], [Growth.MUSHROOM, 5, 0.14]]
const ON_A_WALL := [[Growth.TRAIL, 14, 0.42], [Growth.FERN, 10, 0.42]]
const WALLS := 2
## Living light is blue-green, in the sea as on land. Its reeds stand together with smaller
## ones, this much as tall.
const GLOWS := Color(0.36, 1.0, 0.86)
const SMALL := 0.62
## Seconds from one arc to the next one.
const ARCS_AFTER := 0.12
## A stone this far from a storm is still under it, in metres.
const STONES_IN := 6.0
## Seconds from the first lump of hail to the first pane that breaks, and from pane to pane.
const PANES_AFTER := 0.45
const NEXT_PANE := 0.22


## Which way something is sent over the ground: as the spell went, or as the detective looks.
static func sent(spot: Acts.Spot) -> Vector3:
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	if way.length() < 0.1:
		way = spot.caster.facing() if spot.caster else Vector3.FORWARD
	return Vector3(way.x, 0.0, way.z).normalized()


## A wind that is seen to take hold of a cloud and to go off with it.
static func see_off(cloud: Cloud) -> void:
	var high := 1.0 if cloud.what == "steam" else 2.6
	for side: float in [-0.5, 0.5]:
		var way := cloud.drift.normalized()
		var gust := Flecks.lasting("fly air", cloud.global_position - way * 1.4 + way.cross(Vector3.UP) * side + Vector3.UP * high, 1.25, way)
		cloud.get_parent().add_child(gust)
		gust.going = way * 5.0
		var goes := gust.create_tween()
		goes.tween_property(gust, "global_position", gust.global_position + way * 5.0, 1.0)
		goes.tween_callback(gust.finish)


# --- It comes down ------------------------------------------------------------------------

## So many litres come down as rain, and not at once. What was steam is still warm, and thaws
## what it falls on. With soil in it, it is mud. A cloudburst is a wave when it is down.
static func rain_down(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = maxf(with.get("reach", spot.reach), 0.6)
	var soil: float = with.get("soil", 0.0)
	var litres: float = with.litres
	var rain := MoreActs.new_cloud(spot, {what = "downpour", looks = _rain_of(spot.rule), reach = reach, stays = with.over})
	rain.rains = litres / rain.seconds
	rain.tint = Vector2(0.0, soil)
	if spot.rule.get("on", "") == "steam":
		rain.soaks = func(under: Acts.Spot) -> void: MoreActs.melt(under, {reach = reach, over = 1.6})
	if soil > 0.0:
		rain.ends = func(under: Acts.Spot) -> void:
			if under.is_on_ground():
				Acts.heap_mud(under, reach, rain.tint)
	elif litres >= Acts.WAVE:
		rain.ends = func(under: Acts.Spot) -> void: Acts.carry_off(under, reach, litres)
	return true


## The rain that a line shows, if it shows one that goes on.
static func _rain_of(rule: Dictionary) -> String:
	for one: Dictionary in rule.get("plays", []):
		if (one.get("effect", "") as String).begins_with("rain cloud"):
			return one.effect
	return ""


## Every puddle is live as soon as this rain has made it. It rumbles all the while.
static func puddles_live(spot: Acts.Spot, seconds: float) -> bool:
	var rain := Cloud.pouring_on(spot.at)
	if rain == null:
		return false
	var big := spot.big_of("live water")
	rain.soaks = func(under: Acts.Spot) -> void:
		var top := rain.global_position + Vector3.UP * Cloud.HANGS
		var aside := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 0.9
		under.show(Flecks.between("bolt", top - aside + Vector3.UP * 0.2, top + aside, 0.5))
		under.world.add_child(Shapes.flash(top, LineMarks.color("lightning"), 2.6, 9.0, 0.3))
		if Acts.is_there("water", under):
			LiveWater.make(under, rain.reach, seconds, big)
	return true


## Mud sticks to whatever is in the rain that brings it, and to whoever is.
static func stick(spot: Acts.Spot, with: Dictionary) -> bool:
	var what: String = with.what
	var seconds := spot.lasts(with)
	var rain := Cloud.pouring_on(spot.at)
	if rain:
		rain.soaks = func(under: Acts.Spot) -> void: _stick_to(under, what, with.reach, seconds)
	else:
		_stick_to(spot, what, with.reach, seconds)
	return true


static func _stick_to(spot: Acts.Spot, what: String, reach: float, seconds: float) -> void:
	for thing in spot.things(reach):
		Stuck.on(thing, what, seconds)
	if spot.caster and Vector2(spot.caster.global_position.x - spot.at.x, spot.caster.global_position.z - spot.at.z).length() < reach and absf(spot.caster.global_position.y - spot.at.y) < 1.5:
		Stuck.on(spot.caster, what, seconds)


# --- It strikes ---------------------------------------------------------------------------

## The storm strikes again and again, with something else in it.
static func strikes_on(spot: Acts.Spot, with: Dictionary) -> bool:
	if Cloud.over(spot.at) == null:
		return false
	var storm := MoreActs.new_cloud(spot, {what = "storm cloud", stays = spot.lasts(with)})
	storm.strikes_then = with.then
	return true


## Lightning goes from what is met there to all the iron round it, or to the highest stone.
static func strike_to(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.to == "tallest stone":
		return _to_the_highest_stone(spot, with)
	if with.has("every"):
		var whirl := Cloud.over(spot.at)
		if whirl == null or whirl.what != "sandstorm":
			return false
		whirl.flashes_for = spot.lasts(with)
		whirl.flashes_in = maxf(with.reach, whirl.reach)
		whirl.flashes_every = with.every
		whirl.stay(whirl.flashes_for)
		return true
	var live := LiveWater.at_spot(spot.at)
	var irons := iron_round(spot.at, with.reach)
	if live == null or irons.is_empty():
		return false
	live.spell.renew(live.spell.lasts)
	live.arcs_to = with.reach
	for n in irons.size():
		MoreActs.later(spot, ARCS_AFTER * n, func(now: Acts.Spot) -> void:
			if is_instance_valid(irons[n]) and irons[n].is_inside_tree():
				jump_to(now, now.at, irons[n]))
	return true


## All the loose iron within reach of a place, the nearest first.
static func iron_round(at: Vector3, reach: float) -> Array[Thing]:
	var found: Array[Thing] = []
	for thing in Matter.current.things:
		if thing.is_inside_tree() and thing.middle().distance_to(at) < reach and Reactions.takes({do = "strike", to = "all iron"}, thing.facts.tags):
			found.append(thing)
	found.sort_custom(func(one: Thing, other: Thing) -> bool: return one.middle().distance_squared_to(at) < other.middle().distance_squared_to(at))
	return found


## One bolt from here to a piece of iron, and what lightning does to that.
static func jump_to(spot: Acts.Spot, from: Vector3, iron: Thing, big := 1.0) -> void:
	var onto := spot.moved({position = Matter.current.at_top(iron), normal = Vector3.UP, collider = iron})
	spot.show(Flecks.between("bolt", from, onto.at, big))
	spot.show(Flecks.burst("hit lightning", onto.at, 0.5))
	var struck: Array[Thing] = []
	Acts.strike_at(onto, Acts.usual("strike", onto), struck)


## The stone that stands highest under the storm, or one that comes up for it.
static func _to_the_highest_stone(spot: Acts.Spot, with: Dictionary) -> bool:
	var cloud := Cloud.over(spot.at)
	var stone: Mound = null
	for one in Mound.all:
		if not one.is_molten and one.what != "ice" and not one is Dune and one.global_position.distance_to(spot.at) < STONES_IN + one.tall and (stone == null or one.top > stone.top):
			stone = one
	var waits := 0.0
	if stone == null:
		if not spot.brings("earth"):
			return false
		stone = Acts.new_mound(spot, Acts.usual("raise", spot))
		if stone == null:
			return false
		waits = Acts.RISES_AFTER + stone.rises_in
	var from := (cloud.global_position if cloud else spot.at) + Vector3.UP * Cloud.HANGS
	MoreActs.later(spot, maxf(waits, 0.02), func(now: Acts.Spot) -> void:
		if not is_instance_valid(stone) or not stone.is_inside_tree():
			return
		var onto := now.moved({position = Vector3(stone.global_position.x, stone.top, stone.global_position.z), normal = Vector3.UP, collider = stone})
		onto.of.assign(["lightning", "earth"])
		onto.show(Flecks.between("bolt", from, onto.at, 1.25))
		onto.world.add_child(Shapes.flash(onto.at + Vector3.UP * 0.5, LineMarks.color("lightning"), 3.5, 9.0, 0.35))
		Acts.then(with.then, onto))
	return true


# --- Hail ----------------------------------------------------------------------------------

## Glass breaks under the hail, one pane after the other: in the windows, in what stands there
## and in what is loose. Slates split where a lump comes down on them: see Hail.
static func break_panes(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = with.reach
	var after := PANES_AFTER
	for thing in spot.things(reach):
		if thing.facts.has("breaks_into") and Reactions.takes(with, thing.tags()):
			MoreActs.later(spot, after, func(now: Acts.Spot) -> void:
				if is_instance_valid(thing) and thing.is_inside_tree():
					MoreActs.shatter(thing, now))
			after += NEXT_PANE
	for left: Left in Left.all.duplicate():
		if Reactions.takes(with, left.tags()) and left.global_position.distance_to(spot.at) < reach + left.reach:
			MoreActs.later(spot, after, func(now: Acts.Spot) -> void:
				if is_instance_valid(left) and not left.is_over:
					now.show(Flecks.burst("glints", left.global_position + Vector3.UP * left.high * 0.5, 1.0))
					left.finish())
			after += NEXT_PANE
	for pane in DoorsAndWindows.panes_near(with, spot.at, reach):
		MoreActs.later(spot, after, func(now: Acts.Spot) -> void:
			if is_instance_valid(pane.building):
				pane.building.break_pane(pane, now.at))
		after += NEXT_PANE
	return after > PANES_AFTER


# --- What grows of it ------------------------------------------------------------------------

## Something that comes up in one place, as many and as tall as this says, and nothing else.
static func _patch(spot: Acts.Spot, on: Dictionary, reach: float, what: Array) -> Growth:
	var growth := Growth.new()
	growth.player = spot.caster
	growth.own = what
	growth.reach = reach
	growth.normal = on.get("normal", Vector3.UP)
	growth.tags = Matter.current.tags_on(on)
	growth.has_butterflies = false
	growth.position = on.position
	return growth


## The lightning has gone out of the water into reeds, and they keep it.
static func glow_reeds(spot: Acts.Spot, with: Dictionary) -> bool:
	if not spot.is_on_ground() and not spot.is_open_water():
		return false
	var many: float = with.many
	var reeds := _patch(spot, spot.hit, with.reach, [[Growth.REED, many, with.tall], [Growth.REED, many, (with.tall as float) * SMALL]])
	reeds.open_water = spot.is_open_water()
	reeds.glows = GLOWS
	spot.world.add_child(reeds)
	var live := LiveWater.at_spot(spot.at)
	if live:
		live.finish()
	return true


## Moss and ferns on the ground there, on the nearest walls, and moss on everything loose.
static func moss_and_ferns(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = with.reach
	var ground := spot.below(4.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	Growth.clear(ground.position, reach * 0.6)
	var on_ground := _patch(spot, ground, reach, FERNS)
	on_ground.is_mossy = true
	spot.world.add_child(on_ground)
	var walls: Array[Vector3] = []
	var from: Vector3 = (ground.position as Vector3) + Vector3.UP * 1.0
	for n in 8:
		var wall := Matter.current.ray(from, from + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 8.0) * (reach + 0.5), Matter.GROUND)
		if wall.is_empty() or absf((wall.normal as Vector3).y) > 0.3 or walls.size() >= WALLS or wall.collider is Mound:
			continue
		if walls.any(func(other: Vector3) -> bool: return other.dot(wall.normal) > 0.7):
			continue
		walls.append(wall.normal)
		var on_wall := _patch(spot, wall, 1.1, ON_A_WALL)
		on_wall.is_mossy = true
		spot.world.add_child(on_wall)
	for thing in spot.things(reach):
		Stuck.on(thing, "moss", INF)
	return true


## The cloud goes to petals, and flowers come up under it, and wherever else it has been.
static func flower_rain(spot: Acts.Spot, with: Dictionary) -> bool:
	var cloud := Cloud.over(spot.at)
	var ground := spot.below(6.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var many: float = with.many
	var beds := {ground: with.reach as float}
	for at: Vector3 in cloud.been if cloud else []:
		if beds.keys().all(func(bed: Dictionary) -> bool: return (bed.position as Vector3).distance_to(at) > HAS_BEEN * 1.5):
			var under := Matter.current.ray(at + Vector3.UP * 1.2, at + Vector3.DOWN * 2.5, Matter.GROUND)
			if under:
				beds[under] = HAS_BEEN
	for bed: Dictionary in beds:
		var reach: float = beds[bed]
		var share := many * minf(pow(reach / (with.reach as float), 2.0), 1.0)
		Growth.clear(bed.position, reach * 0.6)
		var flowers := _patch(spot, bed, reach, FLOWERS.map(func(kind: Array) -> Array: return [kind[0], ceilf((kind[1] as float) * share), kind[2]]))
		flowers.has_butterflies = true
		flowers.lush = true
		flowers.bigger = Cover.bigger_at(bed.position)
		spot.world.add_child(flowers)
	var petals := MoreActs.new_cloud(spot, {what = "downpour", looks = _rain_of(spot.rule), stays = PETALS_FALL})
	petals.rains = 0.0
	return true


## Grass whose roots hold the sand that has settled there. It comes up once the sand lies.
static func beach_grass(spot: Acts.Spot, with: Dictionary) -> bool:
	var dune := spot.raised as Dune
	if dune == null:
		return false
	MoreActs.later(spot, Acts.RISES_AFTER + dune.rises_in + 0.05, func(now: Acts.Spot) -> void:
		if not is_instance_valid(dune) or not dune.is_inside_tree():
			return
		var middle := {position = Vector3(dune.global_position.x, dune.top - dune.tall * 0.5, dune.global_position.z), normal = Vector3.UP, collider = dune}
		var many: float = with.many
		var grass := _patch(now, middle, with.reach, [[Growth.BEACH_GRASS, many, 0.85], [Growth.BEACH_GRASS, many * 0.6, 0.5]])
		grass.tree_exited.connect(dune.lose_grass)
		now.world.add_child(grass))
	return true

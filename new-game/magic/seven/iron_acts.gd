class_name IronActs
extends RefCounted
## What the building blocks can do with a magnet stone, and with iron that hangs in the air: the
## words that only the lines of elements.json for those two need. A stone that cold holds up
## hangs there as a piece of iron does, so the same lines do the same with it, and whoever stands
## on it goes along. Each takes a place and an act with its numbers worked out, as in Acts, and
## gives back whether it found anything to do.

## Seconds that a stone glows once the heat has taken the magnet out of it.
const GLOWS := 7.0
## What is shot off finds glass and whatever is cracked by itself, if it is no further away than
## this and no more than this much off the way that it goes, in metres and radians.
const AIMS_TO := 25.0
const AIMS_OFF := 0.24
## What flies this near by a pane or anything cracked breaks it where it hits, in metres.
const BREAKS := 0.7
const HITS := {"do": "break", "what": ["glass", "cracked"]}
## A stone that slams down makes what is loose this far beyond its rim hop, this fast.
const QUAKES := 2.6
const HOPS := 2.8
const HOT := preload("res://magic/hot.gdshader")


# --- The magnet stone -------------------------------------------------------------------------

## Whatever makes the stone that is met, or that this sticks to, a magnet. Null if nothing does.
static func magnet_at(spot: Acts.Spot) -> MagnetStone:
	var thing := thing_at(spot)
	if thing and MagnetStone.holding(thing):
		return MagnetStone.holding(thing)
	for stone in MoreActs.raised_near(spot, 0.3):
		if MagnetStone.on(stone):
			return MagnetStone.on(stone)
	return null


## The loose thing that is met, if it is still there.
static func thing_at(spot: Acts.Spot) -> Thing:
	return spot.body as Thing if is_instance_valid(spot.body) else null


## A magnet pulls harder, pushes away, or what it holds whirls round it. With no time left it
## is none any more.
static func push_iron(spot: Acts.Spot, with: Dictionary) -> bool:
	var magnet := magnet_at(spot)
	if magnet == null:
		return false
	var wide := maxf(spot.reach - Cards.REACH, 0.0)
	match with.way:
		"in":
			if with.has("stays"):
				return _lose_the_magnet(spot, magnet)
			magnet.stay_by(spot.after_line(MoreActs.stays(spot, {})))
			magnet.pull_from((with.reach as float) + wide, with.kilos)
		"out":
			magnet.stay_by(spot.after_line(MoreActs.stays(spot, {})))
			magnet.push_off((with.reach as float) + wide, with.kilos)
		"round":
			var seconds := spot.lasts(with)
			if magnet.spell.left() < seconds:
				magnet.stay_by(spot.after_line(seconds))
			magnet.whirl(seconds, with.speed, (with.reach as float) + wide)
			return true
	# Gates and doors with iron on them fly open.
	DoorsAndWindows.fly_open({"do": "push", "what": "iron"}, spot.at, (with.reach as float) + wide, spot.caster)
	return true


## Heat takes the magnet out of a stone. It glows, and all that it held drops.
static func _lose_the_magnet(spot: Acts.Spot, magnet: MagnetStone) -> bool:
	var stone := magnet.mound
	for thing in magnet.held():
		_land_softly(thing, 0.5)
	magnet.finish()
	for left: Left in Left.all.duplicate():
		if left is Roots and (left as Roots).stone == stone:
			(left as Roots).burn()
	make_glow(stone, spot.at, GLOWS)
	return true


## A stone is red-hot round a place, and cools.
static func make_glow(stone: Node3D, at: Vector3, seconds: float, reach := 1.1) -> void:
	for part: MeshInstance3D in stone.find_children("*", "MeshInstance3D", true, false):
		var glow := ShaderMaterial.new()
		glow.shader = HOT
		glow.set_shader_parameter("seed", randf() * 40.0)
		glow.set_shader_parameter("middle", at)
		glow.set_shader_parameter("reach", reach)
		glow.set_shader_parameter("hot", 1.0)
		part.material_overlay = glow
		var cools := part.create_tween()
		cools.tween_method(func(share: float) -> void: glow.set_shader_parameter("hot", share), 1.0, 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		cools.tween_callback(func() -> void:
			if part.material_overlay == glow:
				part.material_overlay = null)


## Roots tie what a magnet holds to it.
static func tie(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.to == "you":
		return _tie_to_hand(spot, with)
	var magnet := magnet_at(spot)
	if magnet and Roots.close_round(spot, magnet):
		return true
	if magnet:
		spot.say("It holds nothing yet", "Roots close round iron that sticks to the stone.")
	return false


# --- What hangs in the air --------------------------------------------------------------------

## Whether iron hangs there, or a stone that cold holds up.
static func hangs_there(spot: Acts.Spot) -> bool:
	return _iron(spot) != null or _stone(spot) != null


static func _iron(spot: Acts.Spot) -> Lifted:
	var thing := thing_at(spot)
	return Lifted.of(thing) if thing else null


## The stone that hovers there, also where the iron on it is met.
static func _stone(spot: Acts.Spot) -> Afloat:
	var thing := thing_at(spot)
	if thing == null:
		return Afloat.hovering_at(spot.at)
	var magnet := MagnetStone.holding(thing)
	var one := Afloat.on(magnet.mound) if magnet else null
	return one if one and one.hovers else null


## What hangs there goes up or down, stays longer, or falls when there is no time left. And
## the stone that is met comes out of the ground and hangs over it.
static func lift_this(spot: Acts.Spot, with: Dictionary) -> bool:
	var seconds := MoreActs.stays(spot, with)
	var iron := _iron(spot)
	var stone := _stone(spot)
	if seconds <= 0.0:
		return _drop(spot, iron, stone)
	if iron:
		iron.stay_by(spot.after_line(seconds))
		if with.has("high"):
			iron.hang_at(with.high)
		if spot.brings("ice"):
			spot.shown.append("floats")
			iron.show_rings(1.4)
		return true
	if stone:
		stone.stay_by(spot.after_line(seconds))
		if with.has("high"):
			stone.hang_at(with.high)
		return true
	var stones := MoreActs.raised_near(spot, 0.3)
	if stones.is_empty():
		return false
	Afloat.raise(stones[0], spot, with.get("high", 0.12), spot.after_line(seconds))
	var magnet := MagnetStone.on(stones[0])
	if magnet and magnet.spell.left() < seconds:
		# It is a magnet for at least as long.
		magnet.stay_by(spot.after_line(seconds))
	return true


## It weighs what it did.
static func _drop(spot: Acts.Spot, iron: Lifted, stone: Afloat) -> bool:
	# The dust comes where it lands.
	spot.shown.append("hit earth")
	if iron:
		var thing := iron.get_parent() as Thing
		var coat := IceCoat.on(thing)
		if coat and spot.brings("fire"):
			coat.thaw()
		iron.let_go()
		_land_softly(thing, 0.5)
		return true
	if stone:
		var coat := IceCoat.on(stone.mound)
		if coat and spot.brings("fire"):
			coat.thaw()
		stone.finish()
	return stone != null


## A puff of dust where it comes down, and a clatter of small stones.
static func _land_softly(thing: Thing, big: float) -> void:
	Falls.watch(thing).landed.connect(func(at: Vector3, _fast: float) -> void:
		Matter.current.add_child(Flecks.burst("clods", at, big)))


## Pushed where the spell goes: sailing for some seconds, or shot off as a bolt, or straight
## down.
static func push_this(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.way == "down":
		return _slam(spot, with)
	var iron := _iron(spot)
	var stone := _stone(spot)
	if iron == null and stone == null:
		return false
	var speed: float = with.speed
	if with.has("stays"):
		var way := SkyActs.sent(spot) * speed
		if iron:
			iron.sail(way, spot.lasts(with))
		else:
			stone.sail(way, spot.lasts(with))
		return true
	return _shoot(spot, iron, stone, speed)


## It flies off where the crosshair points, level or upwards. Whoever aims at it looks down on
## it, but nobody means the ground behind it.
static func _shoot(spot: Acts.Spot, iron: Lifted, stone: Afloat, speed: float) -> bool:
	var from := (iron.get_parent() as Thing).middle() if iron else stone.mound.global_position + Vector3.UP * 0.4
	var way := -spot.caster.camera().global_basis.z if spot.caster else spot.way
	way = Vector3(way.x, maxf(way.y, 0.0), way.z).normalized()
	var its: Array[RID] = []
	if spot.body is CollisionObject3D:
		its.append((spot.body as CollisionObject3D).get_rid())
	if iron:
		way = _to_a_target(from, way, its)
		iron.shoot(way * speed)
	else:
		way = Vector3(way.x, 0.0, way.z).normalized()
		stone.shoot(way * speed, 1.0)
	var end := Matter.current.ray(from + way * 0.6, from + way * speed, Matter.GROUND | Matter.BIG, its)
	spot.show(Flecks.between("bolt", from, end.position if end else from + way * speed, 1.0))
	spot.world.add_child(Shapes.flash(from, LineMarks.color("lightning"), 3.0, 8.0, 0.25))
	return true


## The way to the pane or the cracked thing that is nearest to the way that something goes, if
## one is near enough to it and nothing is before it. If not, straight on.
static func _to_a_target(from: Vector3, way: Vector3, its: Array[RID]) -> Vector3:
	var best := way
	var off := AIMS_OFF
	var places: Array[Vector3] = []
	for pane in DoorsAndWindows.panes_near(HITS, from + way * AIMS_TO * 0.5, AIMS_TO * 0.5):
		places.append(pane.building.middle_of(pane))
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not its.has(thing.get_rid()) and thing.facts.has("breaks_into") and Reactions.takes(HITS, thing.tags()):
			places.append(thing.middle())
	for place in places:
		if place.distance_to(from) > AIMS_TO or way.angle_to(place - from) > off:
			continue
		var hit := Matter.current.ray(from, place, Matter.GROUND | Matter.BIG, its)
		if hit.is_empty() or (hit.position as Vector3).distance_to(place) < BREAKS:
			best = from.direction_to(place)
			off = way.angle_to(best)
	return best


## What was shot off has hit something. Glass and what is cracked breaks there.
static func has_hit(thing: Thing, way: Vector3) -> void:
	var matter := Matter.current
	var at := thing.middle() + way.normalized() * thing.half_size() * 0.6
	matter.add_child(Flecks.burst("hit lightning", at, 0.75, -way.normalized()))
	matter.add_child(Flecks.burst("clods, earth as stone", at, 0.75))
	for pane in DoorsAndWindows.panes_near(HITS, at, BREAKS):
		pane.building.break_pane(pane, at - way)
	for other: Thing in matter.things.duplicate():
		if other != thing and other.is_inside_tree() and other.gap_to(at) < BREAKS and other.facts.has("breaks_into") and Reactions.takes(HITS, other.tags()):
			MoreActs.break_up(other)
	thing.linear_velocity = -way.normalized() * 1.5
	_land_softly(thing, 0.5)


## It comes down so hard that the ground shakes.
static func _slam(spot: Acts.Spot, with: Dictionary) -> bool:
	var fast: float = with.speed
	var thing := thing_at(spot)
	# All that is seen of it is where it lands.
	spot.shown.append_array(["hit earth", "dust"])
	if thing and MagnetStone.holding(thing) == null:
		if Lifted.is_on(thing):
			Lifted.of(thing).let_go()
		thing.sleeping = false
		thing.linear_velocity = Vector3.DOWN * fast
		thing.angular_velocity = Vector3.ZERO
		Falls.watch(thing).landed.connect(func(at: Vector3, _how_fast: float) -> void:
			# It lies where it came down.
			thing.linear_velocity = Vector3.UP * 0.6
			_lands_hard(spot, at, thing.half_size()))
		return true
	# It has been let go of by now, but it still hangs there.
	var stone := MagnetStone.holding(thing).mound if thing else Mound.at_spot(spot.at)
	for one: Afloat in Afloat.all:
		if one.mound == stone:
			one.slam(fast, func(at: Vector3) -> void: _lands_hard(spot, at, stone.wide))
			return true
	return false


## Everything near hops, and the ice there and what is cracked breaks.
static func _lands_hard(spot: Acts.Spot, at: Vector3, wide: float) -> void:
	if not is_instance_valid(spot.world):
		return
	var here := spot.moved({position = at, normal = Vector3.UP})
	var big := clampf(wide / 0.45, 0.5, 1.75)
	here.show(Flecks.burst("hit earth", at, maxf(big, 0.75)))
	here.show(Flecks.burst("dust", at, big))
	if spot.caster:
		spot.caster.arm().shake(clampf(0.12 * big - 0.012 * at.distance_to(spot.caster.global_position), 0.0, 0.2))
	for other in here.things(wide + QUAKES):
		if other.freeze or other == thing_at(spot):
			continue
		var off := other.middle() - at
		other.sleeping = false
		other.linear_velocity += (Vector3.UP + Vector3(off.x, 0.0, off.z).normalized() * 0.35) * HOPS * (1.0 - 0.6 * clampf(off.length() / (wide + QUAKES), 0.0, 1.0))
	for act: Dictionary in spot.rule.get("acts", []):
		if act.get("at", "") == "where it lands":
			break_there(here, act.merged({reach = (act.reach as float) + wide}, true))


## Ice breaks there: on water, on the ground, or as crystals. So does a floor that is rotten.
static func break_there(spot: Acts.Spot, with: Dictionary) -> bool:
	var reach: float = with.reach
	var matter := Matter.current
	var did := false
	if Ice.holds(spot.at):
		Ice.current.break_near(spot.at, reach)
		did = true
	var stays := 3.0
	for frost in Frost.all:
		if frost.thick_at(spot.at) > 0.02:
			frost.break_off(spot.at, reach)
			stays = maxf(stays, frost.spell.left())
			did = true
	if not matter.water.ice_near(spot.at, reach).is_empty():
		matter.water.melt(spot.at, reach)
		matter.water.keep_open(spot.at, reach, stays)
		did = true
	for mound: Mound in Mound.all.duplicate():
		if mound is Crystal and mound.global_position.distance_to(spot.at) < reach + mound.wide * 0.5:
			mound.sink()
			did = true
	for thing: Thing in matter.things.duplicate():
		if thing.is_inside_tree() and thing.gap_to(spot.at) < reach and thing.facts.has("breaks_into") and Reactions.takes(with, thing.tags()):
			MoreActs.break_up(thing)
			did = true
	if did:
		spot.show(Flecks.burst("splits, stone as ice", spot.at, 1.25))
	return did


## Water freezes round what hangs there, and that keeps it up.
static func ice_over(spot: Acts.Spot, with: Dictionary) -> bool:
	var iron := _iron(spot)
	var stone := _stone(spot)
	var clock := spot.after_line(spot.lasts(with))
	spot.shown.append("ice")
	if iron:
		var thing := iron.get_parent() as Thing
		thing.put_out()
		IceCoat.put_on(thing, thing.mesh.mesh, clock)
	elif stone:
		var parts := stone.mound.find_children("*", "MeshInstance3D", false, false)
		IceCoat.put_on(stone.mound, (parts[0] as MeshInstance3D).mesh, clock)
	return iron != null or stone != null


## A vine ties what hangs there to the hand of whoever has cast it.
static func _tie_to_hand(spot: Acts.Spot, with: Dictionary) -> bool:
	if spot.caster == null:
		return false
	var iron := _iron(spot)
	var stone := _stone(spot)
	if iron:
		iron.tie_to(spot.caster, with.long)
	elif stone:
		stone.tie_to(spot.caster, with.long)
	return iron != null or stone != null

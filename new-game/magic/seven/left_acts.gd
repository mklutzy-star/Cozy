class_name LeftActs
extends RefCounted
## The building blocks that only what a spell has left needs, when the next element comes to
## it: throwing lumps about, putting something there, prints, light, and what shows the way.
## Each takes a place and an act with its numbers worked out, as in Acts, and gives back
## whether it found anything to do.

## What can be thrown: how each of it looks, how big the hit is drawn, how far round it lights
## what it lands on, for what share of the usual time, and how big those fires are.
const LUMPS := {
	"lava": {looks = "lava lump", hits = 0.75, reach = 0.25, lasts = 0.4, fires = 1.0},
	"sparks": {looks = "ember", hits = 0.4, reach = 0.12, lasts = 0.25, fires = 0.5},
}
## What the wind takes flies no further to either side of its way than this.
const BESIDE := 0.6
## A lump that goes only a little way is in the air for the first of these, and one that goes
## seven metres for the last, in seconds.
const IN_THE_AIR := Vector2(0.7, 1.5)
const FAR := 7.0
## No lump comes nearer to the detective than this, in metres.
const CLEAR := 0.75
## Seconds that a fire takes to get through the foot of a beanstalk.
const BURNS_THROUGH := 0.7
## Ground this much higher or lower than where they start from is another floor, or a roof.
const LEVEL := 2.5


# --- Thrown ---------------------------------------------------------------------------------

## So many lumps fly off all round, no further than `far`. Where one lands, `then` happens.
## With `every` it is a volcano that throws them, again and again.
static func throw_it(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.what == "hail":
		return Hail.fall(spot, with)
	if with.has("every"):
		var cone := spot.raised as Volcano
		if cone:
			cone.keep_throwing(spot, with)
		return cone != null
	var many: Variant = with.many
	var count := randi_range(roundi(many[0] as float), roundi(many[1] as float)) if many is Array else roundi(many as float)
	if with.what == "lava":
		_take_the_lava(spot)
	var turned := randf() * TAU
	for n in count:
		var way := turned + TAU * (n + randf_range(-0.3, 0.3)) / count
		if with.get("way", "") == "wind":
			way = Vector2(Cloud.WIND.x, Cloud.WIND.z).angle() + randf_range(-BESIDE, BESIDE)
		var far := (with.far as float) * sqrt(randf_range(0.2, 1.0))
		_throw_one(spot, with, _past_the_caster(spot, way, far), far)
	return true


## The pool is what flies, unless the line leaves it there: all of it that is hot goes.
static func _take_the_lava(spot: Acts.Spot) -> void:
	if spot.rule.get("leaves", "") == "lava":
		return
	for mound: Mound in Mound.all.duplicate():
		if mound.is_molten and mound.global_position.distance_to(spot.at) < mound.wide + 1.6:
			mound.vanish()
	spot.world.add_child(Shapes.flash(spot.at + Vector3.UP * 0.6, Color("ffb35c"), 5.0, 11.0, 0.45))
	if spot.caster:
		spot.caster.arm().shake(clampf(0.3 - 0.02 * spot.at.distance_to(spot.caster.global_position), 0.05, 0.25))


## Turned aside if it would go by the detective too near.
static func _past_the_caster(spot: Acts.Spot, way: float, far: float) -> float:
	if spot.caster == null:
		return way
	var off := Vector2(spot.caster.global_position.x - spot.at.x, spot.caster.global_position.z - spot.at.z)
	var along := off.dot(Vector2.from_angle(way))
	if off.length() < 0.05 or along < 0.0 or along > far + CLEAR or absf(off.dot(Vector2.from_angle(way).orthogonal())) > CLEAR:
		return way
	var to_them := off.angle()
	var by := asin(clampf(CLEAR / off.length(), 0.0, 1.0)) * 1.1
	return to_them + (by if angle_difference(to_them, way) >= 0.0 else -by)


static func _throw_one(spot: Acts.Spot, with: Dictionary, way: float, far: float) -> void:
	var from := spot.at + Vector3.UP * 0.25
	var to := spot.at + Vector3(cos(way), 0.0, sin(way)) * far
	var under := Matter.current.ray(to + Vector3.UP * LEVEL, to + Vector3.DOWN * LEVEL * 2.0, Matter.GROUND | Matter.BIG)
	if under:
		to.y = under.position.y
	var seconds := lerpf(IN_THE_AIR.x, IN_THE_AIR.y, clampf(far / FAR, 0.0, 1.0)) * randf_range(0.9, 1.1)
	var going := Flight.Going.new()
	going.element = with.then
	going.at = from
	going.to = to
	going.far = 60.0
	going.falls = Water.GRAVITY
	going.speed = Vector3(to.x - from.x, 0.0, to.z - from.z) / seconds + Vector3.UP * ((to.y - from.y) / seconds + 0.5 * going.falls * seconds)
	if spot.caster:
		going.past = [spot.caster.get_rid()]
	var lump := Flight.new()
	lump.going = going
	lump.looks = LUMPS[with.what].looks
	lump.landed.connect(func(hit: Dictionary, its_way: Vector3) -> void: _comes_down(spot, with, hit, its_way))
	spot.world.add_child(lump)


## One of them has landed. In water it only hisses.
static func _comes_down(spot: Acts.Spot, with: Dictionary, hit: Dictionary, way: Vector3) -> void:
	if not is_instance_valid(spot.world):
		return
	var its: Dictionary = LUMPS[with.what]
	var there := spot.moved(hit)
	there.way = way
	there.reach = its.reach
	there.hard = 0
	there.long = spot.long * (its.lasts as float)
	there.fires = its.fires
	if there.tags.has("water") or there.tags.has("wet"):
		there.show(Flecks.burst("hiss", there.at, 0.5))
	else:
		there.show(Flecks.burst("hit " + (with.then as String), there.at, its.hits, there.normal))
	Acts.then(with.then, there)


# --- Pushed ---------------------------------------------------------------------------------

## The ways that a push can have beside straight on and outwards: "up" in a draught, or out of
## the ground, time after time, "round" in a whirl, and "aim" for the one thing that is met,
## which goes where the spell went.
static func push(spot: Acts.Spot, with: Dictionary) -> bool:
	match with.way:
		"up":
			return Geyser.open(spot, with) if with.has("every") else Draught.shoot_up(spot, with)
		"round":
			return Whirlwind.let_down(spot, with)
		"aim":
			return GroundActs.sweep(spot, with) if with.get("what", "") == "loose" else _push_this(spot, with)
	return false


## Iron that hangs in the air goes with the wind for as long as it stays, and hangs at least
## as long.
static func _push_this(spot: Acts.Spot, with: Dictionary) -> bool:
	var hangs := Lifted.of(spot.thing()) if spot.thing() else null
	if hangs == null:
		return false
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	if way.length() < 0.1:
		way = spot.caster.facing() if spot.caster else Vector3.FORWARD
	hangs.sail(way.normalized() * (with.speed as float), spot.lasts(with))
	return true


## Water that comes again and again, out of what the act before this has made there.
static func wet_again(spot: Acts.Spot, with: Dictionary) -> bool:
	var geyser := Left.at_spot(spot.at, "geyser") as Geyser
	if geyser:
		geyser.litres = with.litres
	return geyser != null


# --- Put there ------------------------------------------------------------------------------

## One thing that stands or lies there from now on.
static func put(spot: Acts.Spot, with: Dictionary) -> bool:
	match with.what:
		"print in brick":
			var slab := Left.at_spot(spot.at, "brick") as BrickSlab
			var tile := slab.loosen(spot.at) if slab else null
			if tile:
				spot.say("A footprint has baked in", "The tile with it is loose. Take it along as proof.")
			return tile != null
		"glass wall":
			return GlassWall.stand(spot, with.wide, with.tall)
		"gold shell":
			if GoldShell.grow_round(spot):
				return true
			spot.say("Nothing is in the pollen", "Whoever stands in it keeps their shape in gold.")
		"glass root":
			return GroundActs.glass_root(spot)
		"snow block":
			return GroundActs.snow_blocks(spot, with)
		"snowball":
			return GroundActs.snowball(spot, with)
	return false


## What becomes of the footprints there.
static func prints(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.how == "keep":
		# Those in mud that has been baked are in the brick already, and frozen mud keeps its own.
		return Left.at_spot(spot.at, "brick") != null or Matter.current.water.is_hard_mud(spot.at)
	if with.how == "wipe":
		return GroundActs.wipe_prints(spot, with.reach)
	var snow := Cover.at_spot(spot.at, "snow")
	if snow == null:
		return false
	if snow.glow(with.each, spot.lasts(with)) == 0:
		spot.say("Nobody has walked here", "Any new footprint in this snow will glow.")
	return true


# --- Light ----------------------------------------------------------------------------------

## Something that is there shines from now on: every twig of what sleeps, the ice that has
## lightning in it, or the reeds that have come up.
static func light(spot: Acts.Spot, with: Dictionary) -> bool:
	if with.get("at", "") == "every twig":
		return FairyLights.hang(spot, with.reach)
	var reeds := Growth.at_spot(spot.at)
	if reeds and reeds.glows:
		reeds.shines_on = with.reach
		return true
	var ice := Left.at_spot(spot.at, "lit ice") as LitIce
	if ice:
		ice.shine(with.reach)
	return ice != null


# --- Held up ---------------------------------------------------------------------------------

## The stone that is met comes out of the ground and hangs over it.
static func lift_this(spot: Acts.Spot, with: Dictionary) -> bool:
	var stones := MoreActs.raised_near(spot, 0.3)
	if stones.is_empty():
		return false
	var seconds := spot.lasts(with)
	Afloat.raise(stones[0], spot, with.get("high", 0.12), spot.after_line(seconds))
	var magnet := MagnetStone.on(stones[0])
	if magnet:
		# It is a magnet for at least as long.
		magnet.spell.renew(seconds)
	return true


# --- The beanstalk falls --------------------------------------------------------------------

## Fire at the foot of a beanstalk, which burns through there and nowhere else.
static func burn_foot(spot: Acts.Spot, with: Dictionary) -> bool:
	var stalk := Beanstalk.at_spot(spot.at)
	if stalk == null:
		return false
	var foot := stalk.global_position
	var under := Matter.current.ray(foot + Vector3.UP * 0.5, foot + Vector3.DOWN * 0.8, Matter.GROUND)
	stalk.burn_through(BURNS_THROUGH)
	if under:
		Matter.current.heat_spot(under, 1.2, "", spot.lasts(with))
	return true


## And then it goes over, away from whoever has cast the spell.
static func topple(spot: Acts.Spot, with: Dictionary) -> bool:
	var stalk := Beanstalk.burning_through(spot.at)
	if stalk == null:
		return false
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	if way.length() < 0.1:
		way = spot.caster.facing() if spot.caster else Vector3.FORWARD
	stalk.topple(way, spot.after_line(spot.lasts(with)))
	return true


# --- It shows the way -----------------------------------------------------------------------

## A stone that hangs in the air turns like the needle of a compass.
static func point(spot: Acts.Spot, with: Dictionary) -> bool:
	for stone in MoreActs.raised_near(spot, 0.3):
		var hangs := Afloat.on(stone)
		if hangs:
			Compass.put_on(hangs, spot, (with.to as String).get_slice(" ", 2), spot.after_line(spot.lasts(with)))
			return true
	return false


static func show(spot: Acts.Spot, with: Dictionary) -> bool:
	return Rainbow.draw_over(spot, spot.after_line(spot.lasts(with)))

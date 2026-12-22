class_name Scent
extends RefCounted
## Something that a ball with Homing goes for. Ball.WITH.homing says what each element
## wants, and this knows where in the world there is any.

## Metres from which it can be smelled, and by a ball that waits in its place.
const FAR := 15.0
const NEAR := 4.0
## How much further away the next floor up or down seems.
const FLOORS := 3.0
## How far off the crosshair it still counts as aimed at, in radians and in metres.
const CONE := 0.12
const BESIDE := 0.9
## Faster than this, a thing is a danger if it will come this near to the detective, within
## so many seconds.
const FLUNG := 2.5
const GRAZES := 0.6
const SOON := 1.5
## Metres by which a wick seems nearer than any old thing that burns.
const EAGER := 4.0

## Which of them it is. Empty for something that was aimed at and that nobody wants.
var what := ""
## The loose thing, or null for a place.
var thing: Thing
var place := Vector3.ZERO
## Metres by which it seems nearer than it is.
var eager := 0.0
## False once it is gone, or no longer what was wanted.
var _still := Callable()


func _init(which: String, on: Thing, where: Vector3, still := Callable()) -> void:
	what = which
	thing = on
	place = where
	_still = still


func at() -> Vector3:
	return thing.middle() if is_instance_valid(thing) else place


func is_fresh() -> bool:
	if thing != null and not (is_instance_valid(thing) and thing.is_inside_tree()):
		return false
	return not _still.is_valid() or _still.call()


func is_same(other: Scent) -> bool:
	return thing == other.thing and (thing != null or place.distance_to(other.place) < 0.25)


## What to call it: "the candle", "a fire".
func words() -> String:
	return "the " + (thing.facts.name as String).to_lower() if thing else Ball.WITH.homing[what].what as String


## What the crosshair is on, or else the nearest thing that this ball wants. Null if
## there is neither.
static func aimed(aim: Aim, ball: Ball, player: Player) -> Scent:
	var best: Scent = null
	var least := CONE
	for one in _round_here(ball, aim.feet, Aim.FAR, player):
		var off := (one.at() - aim.eye).angle_to(aim.way)
		if one.at().distance_to(aim.point) < BESIDE:
			off *= 0.4
		if off < least:
			least = off
			best = one
	if best:
		return best
	var struck := aim.pick(25.0, func(thing_there: Thing) -> bool: return not thing_there.id in SpellBook.TOO_SMALL)
	return Scent.new("", struck, struck.middle()) if struck else nearest(ball, aim.feet, FAR, [], player)


## The nearest one that isn't in `but`.
static func nearest(ball: Ball, from: Vector3, far: float, but: Array[Scent], player: Player) -> Scent:
	var best: Scent = null
	var least := far
	for one in _round_here(ball, from, far, player):
		var off := one.at() - from
		var away := maxf(Vector2(off.x, off.z).length() + maxf(absf(off.y) - 1.5, 0.0) * FLOORS - one.eager, 0.0)
		if away < least and not but.any(one.is_same):
			least = away
			best = one
	return best


static func _round_here(ball: Ball, from: Vector3, far: float, player: Player) -> Array[Scent]:
	var found: Array[Scent] = []
	for id in ball.with("homing"):
		match id:
			"tinder":
				_add_things(found, id, from, far, _can_burn)
				_add_wicks(found, id, from, far, false)
			"fire", "lamp":
				_add_things(found, id, from, far, _burns)
				_add_wicks(found, id, from, far, true)
				for blaze in Matter.current.blazes:
					if blaze.is_burning() and blaze.global_position.distance_to(from) < far:
						found.append(Scent.new(id, null, blaze.global_position + blaze.normal * 0.2, func() -> bool: return is_instance_valid(blaze) and blaze.is_burning()))
			"broken":
				_add_things(found, id, from, far, func(one: Thing) -> bool: return one.facts.has("shard") or one.leaking)
			"dug_ground":
				_add_things(found, id, from, far, func(one: Thing) -> bool: return one.facts.has("soil") and not one.bloomed)
				for blaze in Matter.current.blazes:
					if blaze.stuff == "soil" and not blaze.is_burning() and blaze.global_position.distance_to(from) < far:
						_add_bare(found, id, blaze.global_position)
				for mound in Mound.all:
					if mound.global_position.distance_to(from) < far:
						_add_bare(found, id, mound.global_position + Vector3.UP * mound.tall)
			"draught":
				_add_openings(found, id, from, far, ["door", "gate", "shelf"])
			"hidden":
				_add_openings(found, id, from, far, ["shelf"])
				for mark in HiddenMark.all:
					if mark.global_position.distance_to(from) < far and not HiddenMark.found.has(mark.element):
						found.append(Scent.new(id, null, mark.global_position + mark.global_basis.z * 0.3, func() -> bool: return is_instance_valid(mark) and not HiddenMark.found.has(mark.element)))
			"danger":
				_add_things(found, id, from, far, func(one: Thing) -> bool: return comes_at(one, player))
	return found


static func _add_things(found: Array[Scent], id: String, from: Vector3, far: float, wanted: Callable) -> void:
	for thing_there in Matter.current.things:
		if thing_there.is_inside_tree() and thing_there.middle().distance_to(from) < far and wanted.call(thing_there):
			var one := Scent.new(id, thing_there, thing_there.middle(), wanted.bind(thing_there))
			one.eager = EAGER if thing_there.facts.has("wick") else 0.0
			found.append(one)


static func _add_wicks(found: Array[Scent], id: String, from: Vector3, far: float, lit: bool) -> void:
	for wick in Furnishings.wicks(from, far, lit):
		var one := Scent.new(id, null, wick, func() -> bool: return not Furnishings.wicks(wick, 0.05, lit).is_empty())
		one.eager = EAGER
		found.append(one)


static func _add_bare(found: Array[Scent], id: String, spot: Vector3) -> void:
	if Growth.at_spot(spot) == null:
		found.append(Scent.new(id, null, spot, func() -> bool: return Growth.at_spot(spot) == null))


static func _add_openings(found: Array[Scent], id: String, from: Vector3, far: float, kinds: Array) -> void:
	for body in DoorsAndWindows.all:
		if not body.reaches(from, far):
			continue
		for leaf in body.leaves:
			var middle: Vector3 = body.global_transform * (leaf.hinge + leaf.across / 2.0 + Vector3.UP * minf(leaf.tall / 2.0, 1.2))
			if leaf.kind in kinds and middle.distance_to(from) < far:
				found.append(Scent.new(id, null, middle))


static func _can_burn(one: Thing) -> bool:
	if one.lit or one.burning >= 0.0 or one.damp > 0.02 or one.frozen > 0.0:
		return false
	return Matter.BURNS_FOR.has(one.facts.stuff) or one.facts.has("wick") and not one.facts.has("sheltered")


static func _burns(one: Thing) -> bool:
	return one.lit or one.burning >= 0.0


static func comes_at(one: Thing, player: Player) -> bool:
	return meets(one, player, GRAZES) != Vector3.INF


## Where the first of all that is flung at the detective will be once it is this near to
## them, or INF if nothing is.
static func first_blow(player: Player, near: float) -> Vector3:
	var best := Vector3.INF
	var soonest := INF
	for one in Matter.current.things:
		if not one.is_inside_tree() or not comes_at(one, player):
			continue
		var there := meets(one, player, near)
		var after := there.distance_to(one.middle()) / one.linear_velocity.length()
		if after < soonest:
			soonest = after
			best = there
	return best


## Where something that flies through the air will be once it is this near to the detective,
## or INF if that won't happen soon. How high it is doesn't count, if it is no higher than
## they are.
static func meets(one: Thing, player: Player, near: float) -> Vector3:
	const STEP := 0.03
	const TALL := 1.9
	var speed := one.linear_velocity
	if one.freeze or speed.length() < FLUNG:
		return Vector3.INF
	var off := one.middle() - player.global_position
	if Vector2(off.x, off.z).dot(Vector2(speed.x, speed.z)) > 0.2:
		# It is past them already.
		return Vector3.INF
	for n in ceili(SOON / STEP):
		var t := n * STEP
		var then := off + speed * t + Vector3.DOWN * 4.9 * t * t
		if then.y < 0.0:
			break
		if then.y < TALL and Vector2(then.x, then.z).length() < near:
			return player.global_position + then
	return Vector3.INF

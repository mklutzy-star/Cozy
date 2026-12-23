class_name Acts
extends RefCounted
## The few things that magic does to the world, each with its numbers. An element alone is
## a short list of them, on its card in cards.json, and so is each of the 21 mixes in
## elements.json, so that a new one is a line of data and not new code. `run` goes through
## such a list at one place, `react` does a whole line with what is seen of it, and `land`
## is an element that comes to a place and meets what is there.
##
## The seven blocks that the elements need alone are in here. The nine more that the
## mixes need are in MoreActs, and those that only a leftover needs, when the next element
## comes to it, in LeftActs, GroundActs, SkyActs, IronActs and GrownActs. building-blocks.md, in the magic
## thread's folder, says how an act is read. Cards.sized works out its numbers: what it leaves
## out is as on the card of the element that does the same alone, and the modifiers change
## the rest.

## The blocks that there are.
const BLOCKS: Array[String] = ["burn", "wet", "push", "freeze", "strike", "grow", "raise", "cloud", "turn", "cover", "lift", "charge", "melt", "heat", "open", "break", "throw", "put", "prints", "topple", "show", "light", "point", "stick", "tie"]
## The words that each block knows. Where a word takes a name, these are the names that
## it knows. A line with any other word in it is not done yet: see `knows`.
const WORDS := {
	"burn": {"what": ["plants"], "reach": [], "hard": [], "stays": [], "heats": [], "dries": [], "softens": [], "melts": [], "runs": [], "far": [], "way": ["aim", "out"], "at": ["foot"]},
	"wet": {"litres": [], "soil": [], "reach": [], "lies": [], "every": [], "over": [], "stays": ["until it dries"]},
	"push": {"what": ["this", "loose", "iron"], "way": ["out", "up", "round", "aim", "in", "down"], "speed": [], "reach": [], "high": [], "kilos": [], "goes": [], "every": [], "stays": ["not at all"]},
	"freeze": {"hard": [], "tall": [], "deep": [], "reach": [], "stays": []},
	"strike": {"to": ["all iron", "tallest stone"], "hard": [], "finds": [], "jumps": [], "reach": [], "every": [], "then": ["fire", "Mushrooms", "Magnet stone"], "stays": [], "stays_in_water": []},
	"grow": {"what": ["crops", "beanstalk", "great leaves", "mushrooms", "mushroom steps", "frost flowers", "snowdrops", "glow reeds", "moss and ferns", "flowers", "beach grass", "roots"], "many": [], "rows": [], "at": ["nearest wall"], "bushes": [], "trees": [], "tall": [], "reach": [], "where": ["crops", "soil", "wall", "water"], "to": ["top of the wall"], "each": [], "hard": [], "stays": ["for good"]},
	"raise": {"tall": [], "reach": [], "where": ["plants"], "stays": ["for good"]},
	"cloud": {"what": ["rain cloud", "storm cloud", "steam", "snow cloud", "sandstorm", "pollen", "dust", "blizzard"], "high": [], "tall": [], "reach": [], "wider": [], "way": ["wind", "aim"], "far": [], "goes": [], "stays": []},
	"turn": {"into": ["living wall", "winter sleep", "magnet stone", "brick", "black stone", "black glass", "black soil", "bog"], "reach": [], "deep": [], "bigger": [], "stays": ["for good"]},
	"cover": {"what": ["snow", "ash", "dust", "sand", "nothing"], "thick": [], "reach": [], "over": []},
	"lift": {"what": ["iron", "this"], "high": [], "reach": [], "stays": [], "glides": ["yes"], "after": []},
	"charge": {"reach": [], "stays": []},
	"melt": {"what": ["all"], "over": [], "reach": []},
	"heat": {"at": ["top"], "deep": [], "reach": [], "wider": [], "stays": []},
	"open": {"what": ["doors", "this"], "reach": [], "wide": [], "when": ["you come near"], "stays": ["for good"]},
	"break": {"what": ["cracked", "stone", "glass", "slates", "ice", "rotten floor"], "at": ["where it lands"], "reach": [], "quiet": ["yes"]},
	"throw": {"what": ["lava", "sparks", "hail"], "many": [], "far": [], "way": ["wind", "down"], "reach": [], "then": ["fire", "ice"], "every": [], "stays": []},
	"put": {"what": ["print in brick", "glass wall", "gold shell", "glass root", "snow block", "snowball"], "where": ["prints"], "at": ["what it stuck to", "in the ground"], "many": [], "wide": [], "tall": [], "way": ["downhill"], "stays": ["for good"]},
	"prints": {"how": ["keep", "glow", "wipe"], "each": [], "reach": [], "stays": []},
	"topple": {"way": ["aim"], "after": [], "stays": []},
	"show": {"what": ["nearest hidden thing"], "stays": []},
	"light": {"at": ["every twig"], "reach": [], "stays": []},
	"point": {"to": ["nearest hidden iron"], "stays": []},
	"stick": {"what": ["mud"], "reach": [], "stays": []},
	"tie": {"what": ["iron", "this"], "to": ["this", "you"], "long": [], "stays": ["for good"]},
}
## The most fires from one fire, and the most drops from one splash.
const MOST_FIRES := 6
## Fire that lands this near a fire feeds it, and is no fire of its own.
const SAME_FIRE := 0.3
const MOST_DROPS := 60
## Five litres put fires out half a metre further than they reach.
const DOUSES := 5.0
## This many litres are a wave, which carries things off.
const WAVE := 40.0
## Seconds from one jump of lightning to the next.
const JUMPS_AFTER := 0.09
## Iron whose top is no more than this much lower than the tallest counts as as tall.
const AS_TALL := 0.15
## How fast what lightning splits flies apart, in metres a second.
const SPLITS := 3.0
## How many times wider frost lies than crystals of ice stand.
const FROST_LIES := 1.6
## Headroom for whoever stands on ground that comes up, in metres.
const HEADROOM := 1.95
## Seconds from the dust to the ground that comes up through it.
const RISES_AFTER := 0.1
## A bang throws things off with this much of its speed, and with half of that at its rim.
const THROWS := 0.55
## Seconds for water that a spell brought to come down, before it can freeze.
const WATER_LANDS := 0.55
## How thick a sheet of ice is at its thinnest, in metres, and how thick mud is.
const SHEET := 0.003
const MUD := 0.012
## How big an effect is, as it is, stronger, and stronger twice.
const BIG: Array[float] = [1.0, 1.5, 2.0]
## Effects that lie flat on what they hit, and want to know which way that faces.
const FLAT: Array[String] = ["leaves", "splits"]
## A fire this near to a place counts as fire there.
const FIRE_NEAR := 0.6
## As near as this to a place the detective stands in it.
const AT_YOU := 0.6
## Litres of water, mud or ice near a place that count as being there.
const ENOUGH := 0.1
## Everything but clouds that can be at a place already, the first of them first. What
## counts as an element is on its card.
const CAN_BE_THERE: Array[String] = ["floating iron", "lava", "magnet stone", "living wall", "beanstalk", "mushrooms", "earth", "live water", "mud", "ice sheet", "snow", "winter sleep", "fire", "lightning", "nature", "ice", "water"]
## What strong lightning splits.
const CAN_SPLIT: Array[String] = ["stone", "clay", "soil", "wood"]
## What the ground is made of.
const EARTHY: Array[String] = ["stone", "soil", "clay"]


## One place where something lands, with everything an act can ask about it.
class Spot:
	extends RefCounted
	## What a ray has found: {position, normal, collider}, {position, water} on open water,
	## and only {position} in the air.
	var hit: Dictionary = {}
	var at := Vector3.ZERO
	## Where it is seen to land. That is up in a cloud, if it went into one.
	var seen_at := Vector3.ZERO
	var normal := Vector3.UP
	## The thing, wall or ground that it is on. Null in the air and on open water.
	var body: Object
	## What that is made of, and its state. Empty in the air, and only water on open water.
	var tags: Array = []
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
	## The line of elements.json that is done here, if it is one: a mix or a reaction.
	var rule: Dictionary = {}
	## The elements that the line is made of. An act that works on one of them, and finds
	## nothing here that counts as it, brings it: the spell had it in it.
	var of: Array[String] = []
	## The ground that an act before this one has brought up here. It isn't up yet.
	var raised: Mound
	## The effects of the line that an act has shown itself, in its own place and size.
	var shown: Array[String] = []
	## How big the fires are that something lights here, as a share of the usual.
	var fires := 1.0

	func put(its_hit: Dictionary, in_the_air := Vector3.ZERO) -> Spot:
		hit = its_hit if its_hit else {position = in_the_air}
		at = hit.position
		seen_at = hit.get("up", at)
		normal = hit.get("normal", Vector3.UP)
		body = hit.get("collider")
		tags = Matter.current.tags_on(hit)
		return self

	## The same numbers at another place.
	func moved(its_hit: Dictionary) -> Spot:
		var other := Spot.new()
		other.way = way
		other.reach = reach
		other.hard = hard
		other.long = long
		other.caster = caster
		other.world = world
		other.hud = hud
		other.clocks = clocks
		other.rule = rule
		other.of.assign(of)
		return other.put(its_hit)

	## The same place once more, as it is now: what stood there may be gone.
	func again() -> Spot:
		var now := Matter.current.ray(at + normal * 1.2, at - normal * 0.4, Matter.GROUND | Matter.SMALL | Matter.BIG)
		if now.is_empty():
			now = {position = at} if hit.has("collider") else hit
		return moved(now)

	func thing() -> Thing:
		return body as Thing

	## It is on the ground, a floor, a wall or furniture, and not on something loose.
	func is_on_ground() -> bool:
		return body != null and not body is Thing

	## Nothing is under it: it is up in a cloud, or on something that hangs in the air.
	func is_in_the_air() -> bool:
		return seen_at != at or Acts.is_there("floating iron", self)

	func is_open_water() -> bool:
		return body == null and tags.has("water")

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
			return hit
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

	## A clock for what the line leaves. Its dial has the sign of the element that came
	## last.
	func after_line(seconds: float) -> LastingSpell:
		return after(seconds, of[-1] if not of.is_empty() else "air")

	func say(title: String, words := "") -> void:
		if hud:
			hud.say(title, words)

	func show(effect: Flecks) -> Flecks:
		world.add_child(effect)
		return effect

	## One of the effects of the line, where an act wants it and as big as that is there. The
	## line itself doesn't show it once more.
	func show_own(what: String, where: Vector3, big := 1.0, up := Vector3.UP, ahead := Vector3.BACK) -> Flecks:
		shown.append(what)
		return show(Flecks.burst(what, where, big, up, ahead))

	## Whether the spell has this element in it, to bring where none is.
	func brings(element: String) -> bool:
		return of.has(element)

	## Seconds that what an act leaves stays. INF if it says "for good", or a time in days.
	func lasts(with: Dictionary) -> float:
		return INF if with.stays is String else with.stays as float

	## How big the line shows one of its effects, for whoever makes that effect last.
	func big_of(effect: String) -> float:
		for one: Dictionary in rule.get("plays", []):
			if one.get("effect", "") == effect:
				return (one.get("big", 1.0) as float) * Acts.BIG[hard]
		return Acts.BIG[hard]


## Whether every word of an act is one that its block knows.
static func knows(act: Dictionary) -> bool:
	if not BLOCKS.has(act.do):
		return false
	var words: Dictionary = WORDS[act.do]
	for word: String in act:
		if word == "do":
			continue
		if not words.has(word):
			return false
		var names: Array = words[word]
		var said: Array = act[word] if act[word] is Array else [act[word]]
		if not names.is_empty() and not said.all(func(one: Variant) -> bool: return not one is String or names.has(one)):
			return false
	return true


## Does everything in a list at one place. False if none of it found anything to do. What
## has an `after` comes so many seconds later, at the same place.
static func run(list: Array, spot: Spot) -> bool:
	var did := false
	for written: Dictionary in list:
		var act := _with_numbers(written, spot)
		if act.has("after"):
			_do_after(act, spot)
			did = true
		else:
			did = _do(act, spot) or did
	return did


static func _do_after(act: Dictionary, spot: Spot) -> void:
	await spot.world.get_tree().create_timer(act.after as float, false).timeout
	if is_instance_valid(spot.world):
		_do(act, spot)


static func _do(act: Dictionary, spot: Spot) -> bool:
	match act.do:
		"burn": return burn(spot, act)
		"wet": return wet(spot, act)
		"push": return push(spot, act)
		"freeze": return freeze(spot, act)
		"strike": return strike(spot, act)
		"grow": return grow(spot, act)
		"raise": return raise(spot, act)
		"cloud": return MoreActs.cloud(spot, act)
		"turn": return MoreActs.turn(spot, act)
		"cover": return MoreActs.cover(spot, act)
		"lift": return MoreActs.lift(spot, act)
		"charge": return MoreActs.charge(spot, act)
		"melt": return MoreActs.melt(spot, act)
		"heat": return MoreActs.heat(spot, act)
		"open": return MoreActs.open(spot, act)
		"break": return MoreActs.break_it(spot, act)
		"throw": return LeftActs.throw_it(spot, act)
		"put": return LeftActs.put(spot, act)
		"prints": return LeftActs.prints(spot, act)
		"topple": return LeftActs.topple(spot, act)
		"show": return LeftActs.show(spot, act)
		"light": return LeftActs.light(spot, act)
		"point": return LeftActs.point(spot, act)
		"stick": return SkyActs.stick(spot, act)
		"tie": return IronActs.tie(spot, act)
	push_error("Acts has no \"%s\"." % act.do)
	return false


## What an act says that happens `then`, at the place where it has got to: an element, or a
## mix by its name.
static func then(what: String, spot: Spot) -> void:
	if Seven.is_element(what):
		run(Cards.acts(what), spot)
		return
	var mix: Dictionary = Seven.mixes()[what]
	spot.of.assign([mix.a, mix.b])
	react(mix, spot)


static func _with_numbers(act: Dictionary, spot: Spot) -> Dictionary:
	return Cards.sized(act, spot.hard, maxf(spot.reach - Cards.REACH, 0.0), spot.long)


## An act just as the element does it that has it on its card, with its numbers for here.
static func usual(act: String, spot: Spot) -> Dictionary:
	return _with_numbers({do = act}, spot)


## One line of elements.json at a place: what it does, and what is seen of it. False if
## it found nothing to do there, and then nothing is seen of it either.
static func react(rule: Dictionary, spot: Spot) -> bool:
	spot.rule = rule
	spot.shown.clear()
	if not run(rule.acts, spot):
		spot.rule = {}
		return false
	play(rule.plays, spot)
	return true


## What a line shows in the moment that it happens. What goes on after that belongs to
## whatever the line left, which plays it for as long as it is there. A bolt that goes to the
## ground comes out of the cloud over it.
static func play(plays: Array, spot: Spot) -> void:
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	for one: Dictionary in plays:
		if one.get("to", "") == "the ground" and not one.has("every") and not spot.shown.has(one.effect):
			var cloud := Cloud.over(spot.at)
			if cloud:
				spot.show(Flecks.between(one.effect, cloud.global_position + Vector3.UP * Cloud.HANGS, spot.at, (one.get("big", 1.0) as float) * BIG[spot.hard]))
			continue
		if one.has("cover"):
			if spot.shown.has(one.cover):
				continue
			for thing in spot.things(spot.reach + 0.5):
				Stuck.on(thing, one.cover, Cloud.STUCK_FOR)
		elif one.has("effect") and not spot.shown.has(one.effect) and not one.has("every") and not one.has("to") and not FleckRecipes.goes_on(one.effect):
			var big := (one.get("big", 1.0) as float) * BIG[spot.hard]
			var is_flat := FLAT.has((one.effect as String).get_slice(",", 0)) and spot.normal.y < 0.5
			var its: String = one.effect + (", in the air" if spot.is_in_the_air() else "")
			spot.show(Flecks.burst(its, spot.at + spot.normal * 0.05, big, spot.normal, spot.normal if is_flat else ahead))


## An element comes to a place. It meets what is there, and the two make their mix. With
## nothing there, or if nothing comes of it, it does what it does alone. Returns the line
## that was done, or nothing for alone.
static func land(element: String, spot: Spot, with_clouds := true) -> Dictionary:
	var here := there(spot, with_clouds)
	if here != "" and Cards.joins(element, here, tags_there(spot)):
		var met := Seven.meet(here, element)
		if met.kind in ["mix", "reaction"]:
			spot.of.assign([element])
			var cloud := Cloud.over(spot.at) if with_clouds else null
			var left := Left.at_spot(spot.at)
			if react(met, spot):
				# The cloud goes into what they make. If that is a cloud, it has taken its place.
				# So does what a spell has left there, if that is what the element has met.
				if met.leaves != here:
					if cloud and is_instance_valid(cloud):
						cloud.finish(true)
					elif left and is_instance_valid(left) and Seven.is_element(here) and Cards.counts(here, left.tags()):
						left.finish()
				return met
			spot.of.clear()
	run(Cards.acts(element), spot)
	return {}


## What is at a place already, for what comes there to meet: one of the 16 leftovers, an
## element, or "" for nothing. A cloud comes first, then what stands there, then what
## lies on the ground. Bare ground, paving and the walls of houses are nothing, and loose
## things keep the rules that each element has for them, unless pollen sticks to them. What
## is rooted isn't loose.
static func there(spot: Spot, with_clouds := true) -> String:
	if with_clouds:
		var cloud := Cloud.over(spot.at)
		if cloud:
			return Cloud.IS[cloud.what]
	if is_loose(spot):
		if is_there("floating iron", spot):
			return "floating iron"
		# The cloud goes on, but what it stuck to has it still.
		if Stuck.is_on(spot.thing(), "gold"):
			return "pollen"
		# Iron that sticks to a stone is in the way of whoever means the stone.
		return "magnet stone" if MagnetStone.holding(spot.thing()) else ""
	if is_dusted(spot):
		return "pollen"
	for what: String in CAN_BE_THERE + Seven.elements().filter(func(one: String) -> bool: return not CAN_BE_THERE.has(one)):
		if is_there(what, spot):
			return what
	return ""


## Whether the detective stands there with pollen on them.
static func is_dusted(spot: Spot) -> bool:
	return spot.caster != null and spot.caster.global_position.distance_to(spot.at) < AT_YOU and Stuck.is_on(spot.caster, "gold")


static func is_loose(spot: Spot) -> bool:
	return spot.thing() != null and not spot.thing().facts.has("rooted")


## The tags of a place: those of what it is on, and of what burns, lies and grows there. A
## loose thing has its own, and they are not the place's.
static func tags_there(spot: Spot) -> Array:
	var all: Array = [] if is_loose(spot) else spot.tags.duplicate()
	if burning_at(spot.at, maxf(spot.reach, FIRE_NEAR)):
		all.append_array(["burning", "hot"])
	if _lies(spot).x > ENOUGH:
		all.append("wet")
	if Frost.covers(spot.at, 0.3) or Ice.holds(spot.at):
		all.append("frozen")
	if Growth.at_spot(spot.at):
		all.append_array(Growth.at_spot(spot.at).grown_tags())
	elif not Shrub.around(spot.at, spot.reach).is_empty():
		all.append("plant")
	var mound := Mound.at_spot(spot.at)
	if mound:
		all.append_array(mound.tags())
	var left := Left.at_spot(spot.at)
	if left:
		all.append_array(left.tags())
	return all


## Whether this is at a place: one of the leftovers, or anything that counts as an element.
## It is asked by place as well as by what the place is on, which may have gone in the
## meantime.
static func is_there(what: String, spot: Spot) -> bool:
	match what:
		"rain cloud", "storm cloud", "steam", "sandstorm", "pollen":
			var cloud := Cloud.over(spot.at)
			return cloud != null and Cloud.IS[cloud.what] == what
		"floating iron":
			return IronActs.hangs_there(spot)
		"lava":
			return Mound.molten_at(spot.at) != null
		"magnet stone", "living wall":
			var mound := Mound.at_spot(spot.at)
			var on_wall := Growth.at_spot(spot.at) if what == "living wall" else null
			return mound != null and mound.what == what or on_wall != null and on_wall.holds_wall or Left.at_spot(spot.at, what) != null
		"beanstalk":
			return Beanstalk.at_spot(spot.at) != null
		"mushrooms":
			return Mushrooms.at_spot(spot.at) != null
		"live water":
			return LiveWater.at_spot(spot.at) != null
		"mud":
			var lies := _lies(spot)
			return lies.y > ENOUGH and lies.y >= lies.x
		"ice sheet":
			var lies := _lies(spot)
			return lies.z > ENOUGH and lies.z >= lies.x
		"snow":
			return Cover.at_spot(spot.at, "snow") != null
		"winter sleep":
			return Growth.at_spot(spot.at) != null and Growth.at_spot(spot.at).asleep or not Shrub.around(spot.at, spot.reach, true).is_empty() or Left.at_spot(spot.at, "frost flowers") != null
	return Seven.is_element(what) and Cards.counts(what, tags_there(spot))


## Litres of water, of mud and of ice that lie at a place. The wider the spell, the further
## round that is.
static func _lies(spot: Spot) -> Vector3:
	return Matter.current.water.lies_near(spot.at, clampf(spot.reach * 0.7, 0.4, 2.0))


## Where an element goes when it is sent to a place. Lightning takes the tallest iron
## that it finds near there, unless it is sent to something that a spell has left: then it
## meets that, also under a thing that stands on it. Everything else goes where it is sent.
static func drawn_to(element: String, spot: Spot) -> void:
	for act: Dictionary in Cards.acts(element):
		if not act.has("finds") or _is_left(there(spot)):
			continue
		var under := Matter.current.ray(spot.at + Vector3.UP * 0.05, spot.at + Vector3.DOWN, Matter.GROUND) if is_loose(spot) else {}
		if under and _is_left(there(spot.moved(under))):
			spot.put(under)
			continue
		var iron := tallest_iron(spot.at, act.finds, [])
		if iron:
			spot.put({position = Matter.current.at_top(iron), normal = Vector3.UP, collider = iron})


## Whether it is one of the leftovers of a mix, and not just an element.
static func _is_left(what: String) -> bool:
	return what != "" and not Seven.is_element(what)


# --- Fire ---------------------------------------------------------------------------------

## It lights what burns, warms, and dries. Hotter, it lights wet things too and iron goes
## soft. Hotter still, it melts stone.
##
## With `what` it is only for the plants, and runs from one to the next. With `runs` it
## is a wave that rolls on over the ground.
static func burn(spot: Spot, with: Dictionary) -> bool:
	if with.get("what", "") == "plants":
		return MoreActs.wildfire(spot, with)
	if with.get("at", "") == "foot":
		return LeftActs.burn_foot(spot, with)
	if with.has("runs"):
		return MoreActs.fire_wave(spot, with)
	var matter := Matter.current
	var hard: int = with.get("hard", spot.hard)
	var stays := spot.lasts(with)
	var on_ground := spot.is_on_ground()
	matter.warm(spot.at, spot.reach + 1.0, Matter.STRIKE_WARMS)
	for thing in spot.things(spot.reach + 0.3):
		# The first heat dries a thing, and the next lights it. So the hotter the fire, the
		# less it minds frost and damp. The fire on the ground heats what is in it once too.
		var times := roundi(with.heats as float) - int(on_ground and thing.middle().distance_to(spot.at) < 0.35)
		for n in times:
			if thing.lit or thing.burning >= 0.0 or thing.is_queued_for_deletion():
				break
			matter.heat(thing)
		if Tags.is_metal(thing.facts.tags):
			thing.hot = maxf(thing.hot, Matter.STAYS_HOT * (with.softens as float))
	for wick in Furnishings.wicks(spot.at, spot.reach + 0.35):
		matter.heated.emit(wick)
	var dried := matter.water.drink(spot.at, spot.reach + 0.3, with.dries as float)
	if dried > 0.05:
		spot.show(Flecks.burst("hiss", spot.at + spot.normal * 0.1, clampf(dried / 3.0, 0.5, 1.5)))
	if Ice.current:
		Ice.current.melt_near(spot.at, spot.reach + 0.5)
	matter.water.melt(spot.at, spot.reach + 0.5)
	if not on_ground:
		return true
	# Round melted rock the fires stand at its rim.
	var rim := 0.0
	if with.melts > 0.0 and Reactions.takes({"do": "heat"}, spot.tags) and spot.normal.y > 0.6:
		rim = melt_stone(spot).wide * 0.8 + 0.15
	# As many fires as it is wide and hard, side by side.
	var lie := Shapes.upright_on(spot.normal)
	var fires := clampi(roundi(spot.reach * 2.0) + hard, 1, MOST_FIRES)
	for n in fires:
		var off := Vector2.from_angle(n * 2.4) * (rim if rim > 0.0 else sqrt(float(n) / fires) * spot.reach)
		var under := spot.hit
		if off != Vector2.ZERO:
			var from := spot.at + lie * Vector3(off.x, 0, off.y)
			under = matter.ray(from + spot.normal * 0.5, from - spot.normal * 0.8, Matter.GROUND | Matter.BIG)
		if under.is_empty() or under.collider is Mound:
			continue
		var size := clampf((0.8 + 0.35 * hard) * spot.fires, 0.4, 1.7)
		var burns := burns_on(matter.tags_on(under), stays)
		# Fire on a fire is one fire, which burns on as the new one would have.
		var burning := burning_at(under.position, SAME_FIRE)
		if burning:
			burning.feed(size, burns)
			matter.heated.emit(under.position)
		else:
			matter.heat_spot(under, size, "", burns)
	return true


## Seconds that the fire of a spell burns on something with these tags. What burns well goes
## on for as long as it does. But grass is out when the spell is, so that a short fire can't
## creep on from there.
static func burns_on(tags: Array, stays: float) -> float:
	return stays if Tags.most(tags, "creeps") > 0.0 else maxf(Blaze.fed_by(tags), stays)


static func burning_at(at: Vector3, near: float) -> Blaze:
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at) < near:
			return blaze
	return null


## Rock that has melted, which cools to stone. `wide` and `tall` are for one that isn't as
## big as the fire makes it.
static func melt_stone(spot: Spot, wide := 0.0, tall := 0.0) -> Mound:
	var lump := Mound.new()
	lump.wide = wide if wide > 0.0 else clampf(spot.reach * 1.6, 0.7, 4.5)
	lump.tall = tall if tall > 0.0 else clampf(lump.wide * 0.28, 0.12, 0.6)
	lump.is_molten = true
	lump.rider = spot.caster
	lump.position = spot.at
	spot.world.add_child(lump)
	return lump


# --- Water --------------------------------------------------------------------------------

## So many litres: it wets, fills what can hold it, and puts out what burns. A lot of it
## carries things off.
##
## With `soil` in it, so much of it is soil, and that is mud. The water that lies there
## already turns to mud as well, and ground that a spell has raised there goes into it.
static func wet(spot: Spot, with: Dictionary) -> bool:
	if with.has("every"):
		return LeftActs.wet_again(spot, with)
	if with.has("over"):
		return SkyActs.rain_down(spot, with)
	var matter := Matter.current
	var litres: float = with.litres
	var soil: float = with.get("soil", 0.0)
	if soil > 0.0 and spot.is_open_water():
		return false
	if litres < 0.0:
		return _dry(spot, -litres)
	var tint := Vector2(0.0, soil)
	var reach: float = with.get("reach", spot.reach)
	matter.douse_near(spot.at, reach + 0.5 * sqrt(litres / DOUSES))
	var lava := Mound.molten_at(spot.at)
	if lava:
		lava.quench()
	if soil > 0.0:
		matter.water.stir_soil(spot.at, reach + 0.5, soil)
		for mound in MoreActs.raised_near(spot, reach * 0.5):
			mound.sink()
	elif spot.tags.has("plant") and Beanstalk.at_spot(spot.at):
		Beanstalk.at_spot(spot.at).drink(minf(litres, 12.0))
		return true
	var left := matter.catch_water(spot.thing(), litres, tint) if spot.thing() else litres
	if left <= 0.0:
		return true
	var lie := Shapes.upright_on(spot.normal)
	var drops := clampi(roundi(left * 6.0), 1, MOST_DROPS)
	for n in drops:
		var out := Vector2.from_angle(randf() * TAU)
		var from := sqrt(randf()) * maxf(reach - 0.2, 0.12)
		# Mud is thick: it comes down in a heap, where water splashes off all round.
		var fast := randf_range(0.0, 0.7) if soil > 0.0 else randf_range(0.2, 1.7)
		matter.water.add_drop(spot.at + lie * Vector3(out.x * from, 0.08 + randf() * 0.12, out.y * from), lie * Vector3(out.x * fast, randf_range(0.6, 2.4), out.y * fast), left / drops, tint)
	if soil > 0.0 and spot.is_on_ground():
		heap_mud(spot, reach, tint)
	if with.lies > 1.0:
		matter.water.keep(spot.at, reach + 2.0 * sqrt(litres / DOUSES), with.lies)
		for thing in spot.things(reach):
			if thing.damp > 0.0:
				thing.damp = maxf(thing.damp, Matter.STAYS_DAMP * (with.lies as float))
	if litres >= WAVE:
		carry_off(spot, reach, litres)
	return true


## A wave of so many litres takes along what stands in its way.
static func carry_off(spot: Spot, reach: float, litres: float) -> void:
	for thing in spot.things(reach + 1.5):
		var off := (thing.middle() - spot.at).normalized() + Vector3.UP * 0.2
		thing.sleeping = false
		thing.apply_central_impulse(off * minf(litres * 3.0, thing.mass * 4.0))


## Mud doesn't run off as water does. What the spell has brought lies there in one piece.
static func heap_mud(spot: Spot, reach: float, tint: Vector2) -> void:
	await spot.world.get_tree().create_timer(WATER_LANDS, false).timeout
	if is_instance_valid(spot.world):
		Matter.current.water.fill_in(spot.at, maxf(reach, 0.5), MUD, tint)


## Takes this many litres away from there again.
static func _dry(spot: Spot, litres: float) -> bool:
	var reach := spot.reach + 1.0
	if spot.rule.get("on", "") == "mud":
		# Mud is thick, and all of it that is near enough goes. Of a bog, that is everything.
		var bog := Left.at_spot(spot.at, "bog")
		reach = maxf(reach, bog.reach + 0.3 if bog else 0.0)
		litres = INF
	var dried := Matter.current.water.drink(spot.at, reach, litres)
	for thing in spot.things(spot.reach + 0.3):
		thing.damp = minf(thing.damp, 0.01)
	return dried > 0.01


# --- Air ----------------------------------------------------------------------------------

## A wind of so many metres a second. Thrown at the ground it runs on over it. Anywhere
## else it goes outwards, all round. It stays nowhere.
##
## With the way "out" it is a bang: everything loose within reach is thrown off at once. The
## other ways that a push can have are in LeftActs.
static func push(spot: Spot, with: Dictionary) -> bool:
	match with.get("what", ""):
		"iron":
			return IronActs.push_iron(spot, with)
		"this":
			return IronActs.push_this(spot, with)
	match with.get("way", ""):
		"out":
			_throw_out(spot, with.speed, with.get("reach", spot.reach + 2.0))
			return true
		"up", "round", "aim":
			return LeftActs.push(spot, with)
	var gust := Gust.new()
	gust.speed = with.speed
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
	return true


## Everything loose this near flies outwards and up, the nearest the fastest. Candles go
## out, and drops in the air are thrown off too.
static func _throw_out(spot: Spot, speed: float, reach: float) -> void:
	var matter := Matter.current
	matter.blown.emit(spot.at, reach, Vector3.UP * speed)
	matter.blow_out(spot.at, reach, speed)
	for thing in spot.things(reach):
		if thing.freeze or not thing.is_inside_tree():
			continue
		var off := thing.middle() - spot.at
		var out := Vector3(off.x, 0.0, off.z).normalized() if Vector2(off.x, off.z).length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		thing.sleeping = false
		thing.apply_central_impulse((out + Vector3.UP * 0.5) * thing.mass * speed * THROWS * (1.0 - 0.5 * clampf(off.length() / reach, 0.0, 1.0)))
		thing.apply_torque_impulse(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * thing.mass * 0.2)


# --- Ice ----------------------------------------------------------------------------------

## Frost: fires go out, water sets hard, and things get frost on them. Harder, crystals
## come up to stand on, and iron goes brittle. Hardest, it freezes open water thick
## enough to walk on.
##
## If the act says how hard it is, it is about the water: hard 2 is a sheet of ice with no
## crystals. If the spell has water in it and none lies there, it brings some. If it says how
## deep, more freezes on to the ice that is there.
static func freeze(spot: Spot, with: Dictionary) -> bool:
	if with.has("deep"):
		return GroundActs.thicken(spot, with)
	match spot.rule.get("on", ""):
		"mud":
			return GroundActs.harden(spot, with)
		"floating iron":
			return IronActs.ice_over(spot, with)
	if with.has("hard") and spot.brings("water") and not is_wet(spot):
		wet(spot, usual("wet", spot))
		_freeze_after(spot, with, WATER_LANDS)
		return true
	var matter := Matter.current
	var hard: int = with.get("hard", spot.hard)
	var stays := spot.lasts(with)
	var reach := maxf(spot.reach, 0.6) * (FROST_LIES if hard >= 1 else 1.0)
	if spot.thing() and spot.reach < 0.6:
		spot.thing().chill()
	matter.freeze_near(spot.at, reach + 0.3, stays)
	if hard >= 1:
		for thing in spot.things(reach + 0.3):
			if Tags.is_metal(thing.facts.tags):
				thing.brittle = true
				spot.show(Flecks.burst("glints", thing.middle(), 0.5))
	if spot.is_open_water():
		# An act that says how hard it is needs the water to be in the spell, or it is only as
		# hard as the element that came here.
		if (spot.hard if not spot.brings("water") else hard) < 2:
			spot.say("The water is too deep", "Ice that is stronger twice freezes it thick enough to walk on.")
			return true
		if Ice.current == null or not is_instance_valid(Ice.current.spell):
			var ice := Ice.new()
			ice.player = spot.caster
			ice.spell = spot.after(stays, "ice")
			spot.world.add_child(ice)
		Ice.current.spread(spot.at, maxf(reach * 2.0, 2.4))
		spot.say("The water sets hard", "Ice keeps forming under your feet for as long as it lasts. It's slippery.")
		return true
	if not spot.is_on_ground():
		return true
	if not spot.tags.has("ice") and not spot.tags.has("frozen") and not Frost.covers(spot.at, reach):
		var frost := Frost.new()
		frost.normal = spot.normal
		frost.reach = reach
		frost.spell = spot.after(stays, "ice")
		frost.position = spot.at
		spot.world.add_child(frost)
	# With "hard 2" the act is a sheet of ice, and nothing stands up out of it.
	if with.tall > 0.0 and with.get("hard", 0) < 2 and spot.normal.y > 0.6:
		var ground := spot.below(1.0)
		if ground:
			var crystal := Crystal.new()
			crystal.tall = room_over(ground.position, with.tall, spot.caster, spot.reach)
			crystal.wide = spot.reach
			crystal.spell = spot.after(stays, "ice")
			crystal.rider = spot.caster
			crystal.position = ground.position
			if crystal.tall > 0.25:
				spot.world.add_child(crystal)
			else:
				crystal.free()
	return true


## Whether water lies at a place, hard or not, or it is open water.
static func is_wet(spot: Spot) -> bool:
	var lies := _lies(spot)
	return ["water", "wet", "ice", "frozen"].any(func(word: String) -> bool: return spot.tags.has(word)) or lies.x + lies.y + lies.z > ENOUGH


## The water that the spell brought has come down by then, and sets hard.
static func _freeze_after(spot: Spot, with: Dictionary, seconds: float) -> void:
	await spot.world.get_tree().create_timer(seconds, false).timeout
	if is_instance_valid(spot.world):
		var now := spot.again()
		now.of = []
		if now.is_on_ground() and not now.is_open_water():
			Matter.current.water.fill_in(now.at, maxf(now.reach, 0.6), SHEET)
		freeze(now, with)


# --- Lightning ----------------------------------------------------------------------------

## It strikes, and stays a while in iron and in water. Stronger, it jumps on to the next
## iron, three times. Stronger still, it splits stone and wood.
##
## With `to` it goes from what is met there to something else, and with `every` a storm strikes
## again and again, with something else in it.
static func strike(spot: Spot, with: Dictionary) -> bool:
	if with.has("to"):
		return SkyActs.strike_to(spot, with)
	if with.has("every"):
		return SkyActs.strikes_on(spot, with)
	var struck: Array[Thing] = []
	strike_at(spot, with, struck)
	_jump_on(spot, with, struck)
	return true


## It jumps on, to whatever iron is nearest each time.
static func _jump_on(spot: Spot, with: Dictionary, struck: Array[Thing]) -> void:
	var from := spot.at
	for n in roundi(with.jumps as float):
		await spot.world.get_tree().create_timer(JUMPS_AFTER).timeout
		var next := tallest_iron(from, with.finds, struck)
		if next == null or not is_instance_valid(spot.world):
			return
		var onto := spot.moved({position = Matter.current.at_top(next), normal = Vector3.UP, collider = next})
		spot.show(Flecks.between("bolt", from, onto.at))
		spot.show(Flecks.burst("hit lightning", onto.at, 0.75))
		strike_at(onto, with, struck)
		from = onto.at


static func strike_at(spot: Spot, with: Dictionary, struck: Array[Thing]) -> void:
	var matter := Matter.current
	var hit := spot.thing()
	if hit:
		struck.append(hit)
		hit.sleeping = false
		hit.apply_central_impulse(Vector3.UP * hit.mass * 1.4)
		if hit.facts.has("wick"):
			hit.light_up()
		if Reactions.takes({"do": "strike"}, hit.facts.tags):
			Charge.put_in(hit, spot.lasts(with))
	Furnishings.start_machines(spot.at)
	for wick in Furnishings.wicks(spot.at, 0.3):
		matter.heated.emit(wick)
	# Where it is wet, it stays in the water.
	if is_there("water", spot):
		LiveWater.make(spot, maxf(spot.reach, 0.6), with.stays_in_water, clampf(spot.reach * 2.0, 1.0, 2.0))
	if with.get("hard", spot.hard) < 2:
		return
	# Stone and wood split, and what lies there flies apart.
	if spot.is_on_ground() and CAN_SPLIT.any(func(word: String) -> bool: return spot.tags.has(word)):
		spot.show(Flecks.burst("splits", spot.at, 1.0, spot.normal))
	for thing in spot.things(spot.reach + 0.6):
		var off := thing.middle() - spot.at
		thing.sleeping = false
		thing.apply_central_impulse((Vector3(off.x, 0, off.z).normalized() + Vector3.UP * 0.6) * thing.mass * SPLITS)
		if thing.burns_big() and thing.burning < 0.0:
			matter.heat(thing)


## The iron whose top is highest within reach of a spot, but for those struck already. Of
## several that are as tall, it is the nearest.
static func tallest_iron(at: Vector3, reach: float, but: Array[Thing]) -> Thing:
	var irons: Array[Thing] = []
	var highest := -INF
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not but.has(thing) and Reactions.takes({"do": "strike"}, thing.facts.tags) and thing.middle().distance_to(at) <= reach:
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
##
## With `what` it is one thing that grows, and `where` says what it needs to be there.
static func grow(spot: Spot, with: Dictionary) -> bool:
	if with.has("what"):
		return MoreActs.grow_what(spot, with)
	var lush: bool = with.bushes > 0.0
	var pots := spot.things(spot.reach + 0.5).filter(func(pot: Thing) -> bool: return pot.facts.has("soil") and not pot.bloomed)
	for pot: Thing in pots:
		wake(pot, spot)
	if spot.thing():
		if pots.is_empty():
			plant(spot, maxf(spot.reach, 0.6), spot.thing())
		return true
	if not spot.is_on_ground() and not spot.is_open_water():
		return not pots.is_empty()
	# One patch reaches only so far, so a wide place gets a ring of them as well.
	var reach := clampf(spot.reach, 0.6, Growth.WIDEST)
	plant(spot, reach, null, lush)
	if spot.reach > Growth.WIDEST + 0.5:
		for n in 5:
			var out := Vector2.from_angle(TAU * n / 5.0) * (spot.reach - reach * 0.5)
			var under := Matter.current.ray(spot.at + Vector3(out.x, 1.5, out.y), spot.at + Vector3(out.x, -3.0, out.y), Matter.GROUND)
			if under:
				plant(spot.moved(under), reach * 0.7, null, lush)
	if not lush or spot.is_open_water():
		return true
	if not spot.tags.has("soil") or spot.normal.y < 0.6:
		spot.say("Only flowers grow here", "Bushes and trees need soil to stand in.")
		return true
	var trees := clampi(roundi(spot.reach * (with.trees as float)), 1, 5) if with.trees > 0.0 else 0
	var bushes := clampi(roundi(spot.reach * (with.bushes as float)), 1, 10) - (1 if trees > 0 and spot.reach < 1.0 else 0)
	for n in trees + bushes:
		var is_tree := n < trees
		var out := Vector2.from_angle(n * 2.4 + spot.at.x) * sqrt(float(n) / (trees + bushes)) * spot.reach
		var under := Matter.current.ray(spot.at + Vector3(out.x, 1.5, out.y), spot.at + Vector3(out.x, -3.0, out.y), Matter.GROUND)
		if under.is_empty() or not Matter.current.tags_on(under).has("soil"):
			continue
		if is_tree and room_over(under.position, 5.0, null, 0.0) < 5.0:
			spot.say("There's no room for a tree", "It needs open sky over it.")
			is_tree = false
		var shrub := Shrub.new()
		shrub.kind = "tree" if is_tree else "bush"
		shrub.size = (randf_range(0.8, 1.05) if is_tree else randf_range(0.5, 0.75)) * minf(Cover.bigger_at(under.position), MoreActs.MOST_BIGGER)
		shrub.position = under.position + Vector3.DOWN * (0.15 if is_tree else 0.0)
		shrub.rider = spot.caster
		spot.world.add_child(shrub)
	return true


## Something grows here, or on this thing. What comes up depends on what is there.
static func plant(spot: Spot, reach: float, on: Thing, lush := false) -> void:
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
		growth.tags = on.facts.tags
		growth.reach = maxf(on.half_size(), 0.16) * clampf(reach, 0.8, 1.6)
		growth.lush = lush or on.damp > 0.0
		growth.position = on.mesh.mesh.get_aabb().get_center()
		on.look.add_child(growth)
		return
	growth.tags = spot.tags
	growth.bigger = Cover.bigger_at(spot.at)
	growth.open_water = spot.is_open_water()
	growth.reach = clampf(reach, 0.45, Growth.WIDEST)
	growth.lush = lush or Matter.current.water.depth_at(spot.at) > 0.001
	# Things grow well in ash, and over the mark that a fire left.
	var ash := Cover.at_spot(spot.at, "ash")
	if ash:
		growth.ash = true
		ash.go()
	for blaze: Blaze in Matter.current.blazes.duplicate():
		if blaze.global_position.distance_to(spot.at) < 1.0 and not blaze.is_burning():
			growth.ash = growth.ash or blaze.tags.has("soil")
			blaze.heal()
	growth.position = spot.at
	spot.world.add_child(growth)


## A plant in a pot flowers, unless its soil is dry.
static func wake(pot: Thing, spot: Spot) -> void:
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

## The ground comes up so many metres, with whoever stands on it. It stays for good. With
## less than nothing it goes down, and that is a hole.
##
## With `where` it needs that to be there: where plants are, they go into it. Lava that is
## there piles up, and so does flying sand.
static func raise(spot: Spot, with: Dictionary) -> bool:
	if with.tall < 0.0:
		return Crater.dig(spot, -with.tall, with.get("reach", spot.reach))
	match spot.rule.get("on", ""):
		"lava":
			return Volcano.pile_up(spot, with)
		"sandstorm":
			return Dune.settle(spot, with)
	if with.get("where", "") == "plants":
		if not there(spot, false) in ["nature", "winter sleep"]:
			return false
		Growth.clear(spot.at, maxf(spot.reach, 0.5) + 0.3)
	spot.raised = new_mound(spot, with)
	return spot.raised != null


## The ground that comes up at a place, a moment before it is there, or null if it has no
## room. Whoever wants to make something of it does that to what this gives back.
static func new_mound(spot: Spot, with: Dictionary) -> Mound:
	var ground := spot.below(5.0)
	if ground.is_empty():
		return null
	var matter := Matter.current
	var wide := maxf(spot.reach, 0.5)
	var tall := room_over(ground.position, with.tall, spot.caster, wide)
	if tall < 0.25:
		spot.say("There's no room here", "The ground can't come up under a roof this low.")
		return null
	var hole := Left.at_spot(ground.position, "hole")
	if hole:
		# It comes up in there, and the hole is full.
		hole.finish()
	var heap := Mound.new()
	heap.pillar = true
	heap.wide = wide
	heap.tall = tall
	heap.skin = matter.floor_skin(ground.position)
	heap.rider = spot.caster
	heap.position = ground.position
	heap.made_of = Tags.solid(matter.tags_on(ground))
	if not EARTHY.any(func(word: String) -> bool: return heap.made_of.has(word)):
		# Under a floor of boards, and under the sea, it is soil that comes up.
		heap.made_of.append("soil")
	_come_up(heap, spot)
	return heap


## The dust is first, and the ground comes up through it.
static func _come_up(heap: Mound, spot: Spot) -> void:
	await spot.world.get_tree().create_timer(RISES_AFTER).timeout
	if not is_instance_valid(spot.world):
		heap.free()
		return
	spot.world.add_child(heap)
	if spot.caster:
		spot.caster.arm().shake(clampf(0.03 * heap.tall * heap.wide, 0.02, 0.1))


## How high something can come up here before it meets a roof. Whoever stands on it needs
## room for their head as well.
static func room_over(at: Vector3, tall: float, rider: Player, wide: float) -> float:
	var rides := rider != null and Vector2(rider.global_position.x - at.x, rider.global_position.z - at.z).length() < wide
	var need := tall + (HEADROOM if rides else 0.1)
	var roof := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.UP * (need + 0.3), Matter.GROUND)
	return tall if roof.is_empty() else minf(tall, roof.position.y - at.y - (HEADROOM if rides else 0.1))

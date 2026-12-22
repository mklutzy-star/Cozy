class_name SpellBook
extends RefCounted
## The seven everyday spells, and what each would act on where the crosshair is.

const SPELLS := {
	"fire": {element = "Fire", name = "Kindle", color = Color("ff9a4a"), pale = Color("ffd27a"), does = "It lights a lantern or a candle."},
	"water": {element = "Water", name = "Fill", color = Color("8fd8f0"), pale = Color("d8f2ff"), does = "It fills a pail or a jug."},
	"earth": {element = "Earth", name = "Mend", color = Color("d99a63"), pale = Color("f0c98a"), does = "It joins the broken jug."},
	"wind": {element = "Wind", name = "Sweep", color = Color("fbf6e6"), pale = Color("ffffff"), does = "It gathers whatever is light enough."},
	"spirit": {element = "Spirit", name = "Keep company", color = Color("dfeaff"), pale = Color("ffffff"), keeps_paper = true, does = "It shows who was here."},
	"barrier": {element = "Barrier", name = "Threshold", color = Color("cfe0ff"), pale = Color("e9f1ff"), keeps_paper = true, does = "It shuts a gap."},
	"nature": {element = "Nature", name = "Quicken", color = Color("a9d873"), pale = Color("e36a72"), keeps_paper = true, does = "It wakes a wilting plant."},
}
const REACH := 8.0
## How far apart the pieces of a jug can lie.
const PIECES_WITHIN := 2.5
## Spells forgive a little more than hands: about 8 degrees.
const WIDE_CONE := 0.14
## Half the angle in front of the detective, in radians.
const ASIDE := 0.9


## What the spell would act on: {things, at, label}, with `wide` for a spell that
## lands on an area or `gap` for one that shuts a gap. {why, hint} if nothing.
static func target(spell: String, aim: Aim, market: Market) -> Dictionary:
	match spell:
		"fire":
			return _one(aim, func(t: Thing) -> bool: return t.facts.has("wick") and not t.lit,
				"Nothing to light", "Aim at a lantern or a candle that is out.")
		"water":
			return _one(aim, func(t: Thing) -> bool: return t.facts.has("litres") and t.litres < t.facts.litres - 0.05,
				"Nothing to fill", "Aim at a pail or a jug that isn't full.")
		"nature":
			return _one(aim, func(t: Thing) -> bool: return t.facts.has("soil") and not t.bloomed,
				"No wilting plant", "Aim at the potted plant.")
		"earth":
			var is_piece := func(t: Thing) -> bool: return t.facts.has("shard")
			var first := aim.pick(REACH, is_piece, WIDE_CONE)
			if first == null:
				return {why = "Nothing to mend", hint = "Aim at the pieces of the broken jug."}
			var middle := first.global_position
			var pieces: Array[Thing] = []
			for thing in Matter.current.things:
				if is_piece.call(thing) and thing.is_inside_tree() and thing.global_position.distance_to(middle) < PIECES_WITHIN:
					pieces.append(thing)
			if pieces.size() < 3:
				return {why = "Not enough pieces", hint = "Mend needs at least three pieces of the jug lying close together."}
			pieces.sort_custom(func(a: Thing, b: Thing) -> bool: return a.global_position.distance_to(middle) < b.global_position.distance_to(middle))
			return {things = pieces, at = middle, label = "%d jug pieces" % pieces.size()}
		"wind":
			var wide := 6.0 if Inventory.current.find("besom") else 3.0
			return {things = [] as Array[Thing], at = aim.spot(REACH), wide = wide, label = "Sweep to here"}
		"spirit":
			var seat := _one(aim, func(t: Thing) -> bool: return t.facts.has("seat") and t.global_basis.y.y > 0.8, "", "")
			return {things = [] as Array[Thing], at = aim.spot(REACH), wide = 0.5, label = "Stand here"} if seat.has("why") else seat
		"barrier":
			var gap := market.aimed_gap(aim, REACH)
			if gap.is_empty():
				return {why = "No gap to shut", hint = "Aim at an archway, or tie the red thread between the two posts."}
			return {things = [] as Array[Thing], at = gap.at, gap = gap, label = "Shut this gap"}
	return {why = "", hint = ""}


static func _one(aim: Aim, fits: Callable, why: String, hint: String) -> Dictionary:
	var best := aim.pick(REACH, fits, WIDE_CONE)
	return {why = why, hint = hint} if best == null else {things = [best] as Array[Thing], at = best.global_position, label = best.facts.name}


## The best thing in front: near, and close to straight ahead.
static func nearest(feet: Vector3, ahead: Vector3, reach: float, fits: Callable) -> Thing:
	var best: Thing = null
	var least := INF
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or not fits.call(thing):
			continue
		var way := thing.global_position - feet
		if absf(way.y) > 2.0:
			continue
		way.y = 0.0
		var aside := way.angle_to(ahead) if way.length() > 0.35 else 0.0
		var score := way.length() + aside * 1.5
		if way.length() < reach and aside < ASIDE and score < least:
			least = score
			best = thing
	return best

class_name SpellBook
extends RefCounted
## The seven everyday spells, and what each would act on from where the
## detective stands.

const SPELLS := {
	"fire": {element = "Fire", name = "Kindle", color = Color("ff9a4a"), pale = Color("ffd27a"), does = "It will light the %s."},
	"water": {element = "Water", name = "Fill", color = Color("8fd8f0"), pale = Color("d8f2ff"), does = "It will fill the %s."},
	"earth": {element = "Earth", name = "Mend", color = Color("d99a63"), pale = Color("f0c98a"), does = "It will join the broken jug."},
	"wind": {element = "Wind", name = "Sweep", color = Color("fbf6e6"), pale = Color("ffffff"), does = "It will gather whatever is light enough."},
	"spirit": {element = "Spirit", name = "Keep company", color = Color("dfeaff"), pale = Color("ffffff"), keeps_paper = true, does = "It will show who was here."},
	"barrier": {element = "Barrier", name = "Threshold", color = Color("cfe0ff"), pale = Color("e9f1ff"), keeps_paper = true, does = "It will shut the gap."},
	"nature": {element = "Nature", name = "Quicken", color = Color("a9d873"), pale = Color("e36a72"), keeps_paper = true, does = "It will wake the plant."},
}
const REACH := 4.0
## Half the angle in front of the detective, in radians.
const ASIDE := 0.9


## What the spell would act on: {things, at} or {why} if there is nothing.
static func target(spell: String, player: Player, market: Market) -> Dictionary:
	var feet := player.global_position
	var ahead := player.facing()
	match spell:
		"fire":
			return _one(feet, ahead, func(t: Thing) -> bool: return t.facts.has("wick") and not t.lit,
				"There's nothing here to light", "Stand near a lantern or a candle that is out.")
		"water":
			return _one(feet, ahead, func(t: Thing) -> bool: return t.facts.has("litres") and t.litres < t.facts.litres - 0.05,
				"There's nothing here to fill", "Put a pail or a jug down in front of you.")
		"nature":
			return _one(feet, ahead, func(t: Thing) -> bool: return t.facts.has("soil") and not t.bloomed,
				"There's no wilting plant here", "Put the potted plant down in front of you.")
		"earth":
			var pieces: Array[Thing] = []
			for thing in Matter.current.things:
				if thing.facts.has("shard") and thing.is_inside_tree() and thing.global_position.distance_to(feet) < REACH:
					pieces.append(thing)
			if pieces.size() < 3:
				return {why = "There aren't enough pieces here", hint = "Mend needs at least three pieces of the jug close by."}
			pieces.sort_custom(func(a: Thing, b: Thing) -> bool: return a.global_position.distance_to(feet) < b.global_position.distance_to(feet))
			return {things = pieces, at = pieces[0].global_position}
		"wind":
			var far := 3.0 if Inventory.current.find("besom") else 1.5
			return {things = [] as Array[Thing], at = feet + ahead * far}
		"spirit":
			var seat := _one(feet, ahead, func(t: Thing) -> bool: return t.facts.has("seat") and t.global_basis.y.y > 0.8, "", "")
			return {things = [] as Array[Thing], at = feet + ahead * 2.0} if seat.has("why") else seat
		"barrier":
			var gap := market.nearest_gap(feet, ahead)
			if gap.is_empty():
				return {why = "There's no gap here to shut", hint = "Stand before an archway, or tie the red thread between the two posts."}
			return {things = [] as Array[Thing], at = gap.at, gap = gap}
	return {why = ""}


## The best thing in front: near, and close to straight ahead.
static func _one(feet: Vector3, ahead: Vector3, fits: Callable, why: String, hint: String) -> Dictionary:
	var best := nearest(feet, ahead, REACH, fits)
	return {why = why, hint = hint} if best == null else {things = [best] as Array[Thing], at = best.global_position}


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

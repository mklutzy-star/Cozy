class_name Manner
extends RefCounted
## How a spell is cast: what all the modifiers round its mark add up to. Each of
## them changes one thing here and knows nothing of the spell, so any pile of them
## works, and the same one twice counts twice.

## What a Whim can turn into.
const SUITS := ["linger", "flash", "feather", "leap", "telltale", "borrow", "hollow", "pulse", "melt", "wander", "many", "echo", "fetch", "reverse"]
const NUMBERS := {2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 9: "nine", 10: "ten", 11: "eleven", 12: "twelve", 16: "sixteen", 32: "thirty-two", 64: "sixty-four"}
## Drawn twice, these say no more than once.
const SAID_ONCE := ["keep", "solid", "melt", "only", "copy", "borrow", "telltale", "twin", "pulse", "wait", "seek"]
## However short a Flash is, it can be seen.
const SHORTEST := 0.35

## How many times as long it lasts, and how many times as strong it is.
var times := 1.0
var strength := 1.0
## Several casts from one paper, each with its own strength.
var uses: Array[float] = [1.0]
var copies := 1
var echoes := 0
var bounces := 0
## Which side of the ring holds more symbols: x is right and y is down.
var lean := Vector2.ZERO
## Whatever a Whim turned out to be.
var whims: Array[String] = []
## The spell has come to its end.
var over := false
## How fast being wet, hot or on fire wears off for whatever it touched.
var pace: float:
	get: return 0.0 if is_kept() else 1.0 / times

var _counts: Dictionary[String, int] = {}


## The bag for a drawn sheet. A Whim makes up its mind here.
static func of(facts: Dictionary) -> Manner:
	var manner := Manner.new()
	for modifier: Dictionary in facts.get("modifiers", []):
		manner.add(modifier.id)
	manner.lean = facts.get("lean", Vector2.ZERO)
	return manner


func add(id: String) -> void:
	_counts[id] = _counts.get(id, 0) + 1
	match id:
		"linger":
			times *= 2.0
		"flash":
			times *= 0.1
			strength *= 2.0
		"knot":
			uses.assign([0.5, 1.0, 2.0] if uses.size() == 1 else uses + [uses[-1] + 1.0, uses[-1] + 2.0, uses[-1] + 3.0])
		"many":
			copies += 2
		"echo":
			echoes += 1
		"bounce":
			bounces += 3
		"whim":
			var turned_into: String = SUITS.pick_random()
			whims.append(turned_into)
			add(turned_into)


## Whether it has this modifier. Two Reverses cancel out.
func has(id: String) -> bool:
	return _counts.get(id, 0) % 2 == 1 if id == "reverse" else _counts.has(id)


func count(id: String) -> int:
	return _counts.get(id, 0)


## Nothing but its paper can end it.
func is_kept() -> bool:
	return has("keep") and not over


## A spell that is over at once needs a clock as well, if it is to do any of these.
func needs_clock() -> bool:
	return has("linger") or has("keep")


## May it act on this? If so, it leaves its manner on it.
func touches(thing: Thing) -> bool:
	if thing.manner != self and thing.is_kept():
		return false
	thing.manner = self
	return true


## How long something that usually takes this many seconds goes on.
func lasts(seconds: float) -> float:
	return INF if has("keep") else maxf(seconds * times, minf(seconds, SHORTEST))


## "for a minute", or however long it is.
func how_long(seconds: float) -> String:
	var all := lasts(seconds)
	if all == INF:
		return "while its paper is safe"
	return "for %s" % ("a minute" if roundi(all) == 60 else "%d minutes" % roundi(all / 60.0) if all > 89.0 else "%d seconds" % ceili(all))


# --- In words -----------------------------------------------------------------------

## What a drawn sheet is called: "Kindle with Linger and Leap".
static func title(spell: String, sign_name: String, modifiers: Array[Dictionary]) -> String:
	var spell_name: String = SpellBook.words(spell, sign_name).name
	var names: Array[String] = []
	for modifier in modifiers:
		if not Symbols.title(modifier.id) in names:
			names.append(Symbols.title(modifier.id))
	if names.is_empty():
		return spell_name
	return "%s with %s" % [spell_name, " and ".join(names) if modifiers.size() < 3 else "%d symbols" % modifiers.size()]


## The whole ring as a sentence: "Fire that runs downhill and lasts twice as long."
static func sentence(spell: String, sign_name: String, modifiers: Array[Dictionary]) -> String:
	var counts := {}
	for modifier in modifiers:
		counts[modifier.id] = counts.get(modifier.id, 0) + 1
	var says: Array[String] = []
	for id: String in counts:
		var words := _says(id, counts[id])
		if words:
			says.append(words)
	if says.is_empty():
		return ""
	var last: String = says.pop_back()
	return "%s that %s." % [SpellBook.words(spell, sign_name).says, last if says.is_empty() else "%s and %s" % [", ".join(says), last]]


static func _says(id: String, how_many: int) -> String:
	var says: Array = Symbols.facts(id).says
	match id:
		"linger":
			return says[0] if how_many == 1 else says[1].format({n = number(int(pow(2, how_many)))})
		"many":
			return says[0].format({n = number(1 + 2 * how_many)})
		"flash":
			return says[0].replace("twice", "twice" if how_many == 1 else "%s times" % number(int(pow(2, how_many))))
		"knot":
			return says[0].replace("three", number(3 * how_many))
		"reverse":
			return says[0] if how_many % 2 else ""
	return says[0] if how_many == 1 or id in SAID_ONCE else "%s, %s over" % [says[0], "twice" if how_many == 2 else "%s times" % number(how_many)]


static func number(n: int) -> String:
	return NUMBERS.get(n, str(n))

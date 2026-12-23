class_name Cards
extends RefCounted
## One card for each element: what it does over there and on the detective, its numbers,
## what counts as it, and how it flies. And one line for each modifier, which says what it
## changes. All of it is in cards.json, and that says how to read it. So a new modifier is a
## new entry there, and so is a new element, as long as it does what some act does already.

const DATA := preload("res://magic/seven/cards.json")
## As strong as an element gets: 0 is as it is, 1 is Stronger, and 2 is Stronger twice.
const STRONGEST := 2
## How far from the middle an act works without Wider, in metres: half of how wide it is.
const REACH := 0.5

## The numbers that each act has on the card of the element that does it alone.
static var _usual: Dictionary[String, Dictionary] = {}


static func of(element: String) -> Dictionary:
	return DATA.data.elements.get(element, {})


## What an element does alone, over there or on yourself, as acts.
static func acts(element: String, on_self := false) -> Array:
	return of(element)["on_self" if on_self else "alone"].acts


## The same in a sentence. %s in it is how many seconds that lasts.
static func says(element: String, strength: int, on_self := false) -> String:
	return of(element)["on_self" if on_self else "alone"].says[strength]


# --- What counts as an element ------------------------------------------------------------

## Whether something with these tags counts as an element. Each entry on the card is one or
## more words that it has to have all of.
static func counts(element: String, tags: Array) -> bool:
	return (of(element).counts as Array).any(func(words: String) -> bool: return Tags.has_all(tags, words))


## Whether an element makes its mix with what is there. Some want it to be more than what
## counts as that: the wind blows a small flame out, and only a big fire runs on with it.
static func joins(element: String, there: String, tags: Array) -> bool:
	var wants: Dictionary = of(element).get("joins", {})
	return not wants.has(there) or Tags.has_all(tags, wants[there])


# --- Numbers --------------------------------------------------------------------------------

## An act with all its numbers, for how strong it is, how many metres wider, and how many
## times as long. What it leaves out is as on the card of the element that does it alone.
static func sized(act: Dictionary, strength: int, wider: float, times: float) -> Dictionary:
	var out := act.merged(_usual_of(act.do))
	# An act can say for itself how hard it is.
	var step: int = act.get("hard", strength)
	for word: String in out.keys():
		var number: Variant = out[word]
		var by := goes_by(word)
		if number is Array and (number as Array).size() == STRONGEST + 1:
			number = number[step]
			# That is how strong it is already.
			by = "" if by == "strength" else by
		if number is float or number is int:
			match by:
				"strength": number = (number as float) * step_of(strength)
				"width": number = (number as float) + wider
				"time": number = (number as float) * times
		out[word] = number
	return out


## What a number with one value is times, for how strong it is.
static func step_of(strength: int) -> float:
	return DATA.data.steps[strength]


## What a number of an act changes with: "strength", "width", "time", or "" for nothing.
static func goes_by(word: String) -> String:
	return DATA.data.numbers.get(word, {}).get("by", "")


## Whether any of these acts leaves something for a time, so that Longer changes it.
static func is_timed(those: Array) -> bool:
	return those.any(func(act: Dictionary) -> bool:
		return act.keys().any(func(word: String) -> bool: return goes_by(word) == "time" and not act[word] is String))


static func _usual_of(act: String) -> Dictionary:
	if not _usual.has(act):
		var its := {}
		for element: String in DATA.data.elements:
			for one: Dictionary in acts(element):
				if one.do == act and its.is_empty():
					its = one.duplicate()
					for word: String in one:
						if one[word] is String:
							its.erase(word)
		_usual[act] = its
	return _usual[act]


# --- Modifiers -------------------------------------------------------------------------------

static func modifiers() -> Array[String]:
	return _names(DATA.data.modifiers)


## What a modifier changes: for "strength" and the others, what that is without it, with it
## once, twice, and so on.
static func modifier(id: String) -> Dictionary:
	return DATA.data.modifiers.get(id, {})


## How often it counts.
static func most(id: String) -> int:
	return (modifier(id).values() as Array).map(func(steps: Array) -> int: return steps.size() - 1).max()


## What some modifiers come to together, by how often each is there. Steps of strength are
## added up. Of the others each makes it so many times as much.
static func comes_to(mores: Dictionary[String, int], what: String) -> float:
	var sum := 0.0 if what == "strength" else 1.0
	for id in mores:
		if modifier(id).has(what):
			var steps: Array = modifier(id)[what]
			var by: float = steps[mini(mores[id], steps.size() - 1)]
			sum = sum + by if what == "strength" else sum * by
	return sum


# --- How a spell goes --------------------------------------------------------------------------

static func hows() -> Array[String]:
	return _names(DATA.data.hows)


## How far one reaches, and for "strength", "width" and "time" what else is so when a
## modifier right after it changes that.
static func how(id: String) -> Dictionary:
	return DATA.data.hows.get(id, {})


static func _names(from: Dictionary) -> Array[String]:
	var all: Array[String] = []
	all.assign(from.keys())
	return all

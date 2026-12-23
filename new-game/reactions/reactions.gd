class_name Reactions
extends RefCounted
## What happens when an element meets what is there. All of it is written in elements.json: a line
## has what it does (`acts`), what it shows (`plays`) and what is left of it (`leaves`). This only
## finds the line. building-blocks.md says how to read an act.
##
##     Reactions.open("res://magic/seven/elements.json")
##     Reactions.can = ["burn", "wet", "push", "freeze", "strike", "grow", "raise"]
##     var line := Reactions.line("lava", "water")

## The blocks that the game has. A line that needs another one waits, and the fallback does its
## work until then.
static var can: Array[String] = []

const STEPS: Array[float] = [1.0, 1.5, 2.0]
const STRONGER: Array[String] = ["speed", "litres", "tall", "deep", "thick", "far", "kilos"]

static var _data := {}
static var _mixes := {}


static func open(path: String) -> void:
	take(JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)


static func take(data: Dictionary) -> void:
	_data = data
	_mixes.clear()
	for mix: String in _data.mixes:
		_mixes[_pair(_data.mixes[mix].a as String, _data.mixes[mix].b as String)] = mix


## `there` is a leftover, an element, or "" for nothing. `from` in the answer says which line it is:
## "own", the leftover's own line for this element; "mix", the mix of what it acts as; or "alone",
## when the element just does what it does, `harder` steps stronger.
static func line(there: String, element: String) -> Dictionary:
	var left: Dictionary = _data.leftovers.get(there, {})
	if not left.is_empty():
		var own: Dictionary = left.meets.get(element, {})
		if _works(own):
			return own.merged({"from": "own", "harder": 0})
		there = left.acts_as
	var mix: String = _mixes.get(_pair(there, element), "")
	if mix != "" and _works(_data.mixes[mix] as Dictionary):
		return (_data.mixes[mix] as Dictionary).merged({"name": mix, "from": "mix", "harder": 0})
	return {"name": element, "acts": [], "plays": [], "leaves": element, "from": "alone", "harder": 1 if there == element else 0}


## An act with Stronger, Wider and Longer worked into its numbers: `hard` is 0, 1 or 2, `wider` the
## metres that Wider adds, and `long` 1, 3 or 9.
static func sized(act: Dictionary, hard: int, wider: float, long: int) -> Dictionary:
	var out := act.duplicate()
	for key: String in act:
		if key in STRONGER:
			out[key] = float(act[key]) * STEPS[hard]
	if act.has("reach"):
		out.reach = float(act.reach) + wider
	if act.has("stays") and not act.stays is String:
		out.stays = float(act.stays) * long
	return out


static func _works(rule: Dictionary) -> bool:
	return not rule.is_empty() and (rule.acts as Array).all(func(act: Dictionary) -> bool: return act.do in can)


static func _pair(one: String, other: String) -> String:
	return one + "+" + other if one < other else other + "+" + one

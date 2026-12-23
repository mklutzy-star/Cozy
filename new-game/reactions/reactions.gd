class_name Reactions
extends RefCounted
## What happens when an element meets what is there. All of it is written in elements.json: a line
## has what it does (`acts`), what it shows (`plays`) and what is left of it (`leaves`). This only
## finds the line. building-blocks.md says how to read an act, and Cards.sized works out its numbers.
##
##     Reactions.open("res://magic/seven/elements.json")
##     Reactions.can = ["burn", "wet", "push", "freeze", "strike", "grow", "raise"]
##     var line := Reactions.line("lava", "water")

## The blocks that the game has. A line that needs another one waits, and the fallback does its
## work until then.
static var can: Array[String] = []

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


## What something that magic makes is made of, its state, and what is special about it: ["stone",
## "hot"] for lava. Empty for a name that no line makes.
static func tags(of: String) -> Array:
	return _data.get("tags", {}).get(of, [])


## Whether an act does anything to something with these tags. The words of an act, such as "letters",
## are short for tags, and `looks_for` says which. An act that looks for nothing takes everything.
static func takes(act: Dictionary, has: Array) -> bool:
	var looks: Dictionary = _data.get("looks_for", {}).get(act.do, {})
	var words: Array = []
	for key: String in ["what", "to", "where"]:
		if act.has(key):
			words.append_array(act[key] as Array if act[key] is Array else [act[key]])
	if words.is_empty():
		words = [""]
	var wanted: Array = []
	for word: String in words:
		wanted.append_array(looks.get(word, []) as Array)
	return wanted.is_empty() or wanted.any(func(all: String) -> bool:
		return Array(all.split(" ")).all(func(tag: String) -> bool: return tag in has))


static func _works(rule: Dictionary) -> bool:
	return not rule.is_empty() and (rule.acts as Array).all(func(act: Dictionary) -> bool: return act.do in can)


static func _pair(one: String, other: String) -> String:
	return one + "+" + other if one < other else other + "+" + one

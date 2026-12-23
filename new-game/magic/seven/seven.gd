class_name Seven
extends RefCounted
## The seven elements, the 21 things that any two of them make, and what each of those
## leaves behind does when the next element meets it. All of it is in elements.json, which
## the magic thread writes (magic-system/seven/ in the shared folder). It is loaded and
## never copied into code, so a new version of that file is all that a change needs.

const FILE := "res://magic/seven/elements.json"
## What a meeting can leave that nothing more is written about. An element that comes
## after one of these works alone.
const ENDS: Array[String] = ["nothing", "glass", "geyser", "gold shell", "supper"]

static var _all: Dictionary = {}
static var _pairs: Dictionary[String, String] = {}


## In the order of the book.
static func elements() -> Array[String]:
	var all: Array[String] = []
	all.assign(_read().elements.keys())
	return all


static func is_element(id: String) -> bool:
	return _read().elements.has(id)


## "Fire" for fire, and "Ice sheet" for ice sheet.
static func name_of(id: String) -> String:
	return id if id.is_empty() else id[0].to_upper() + id.substr(1)


## The name that Genshin Impact has for it. These stand under the plain names for now.
static func also(element: String) -> String:
	return _read().elements[element].also


## Its four flat tones, from the lightest to the darkest.
static func tones(element: String) -> Array[Color]:
	var all: Array[Color] = []
	for tone: String in _read().elements[element].tones:
		all.append(Color(tone))
	return all


## Everything that two elements make, by name.
static func mixes() -> Dictionary:
	return _read().mixes


## The name of what these two make. Which comes first makes no difference.
static func mix_of(a: String, b: String) -> String:
	_read()
	return _pairs.get(_pair(a, b), "")


## Everything that a mix can leave behind and that has reactions of its own, by name.
static func leftovers() -> Dictionary:
	return _read().leftovers


## The element that something counts as when the next thing meets it: itself, or what a
## leftover acts as. "" for nothing at all.
static func acts_as(what: String) -> String:
	if is_element(what):
		return what
	return leftovers()[what].acts_as if leftovers().has(what) else ""


## Whether something stays for a time, so that Longer makes a difference to it.
static func is_timed(leftover: String) -> bool:
	return leftovers().has(leftover) and not (leftovers()[leftover].stays as String).begins_with("for good")


## What happens when an element comes to where something is already. `there` is an
## element, a leftover, or "" for nothing.
##
## Returns {kind, name, does, leaves} and what else the file has on it. The kinds are
## "alone", "again" (the same element once more, which is that element, stronger), "mix"
## (one of the 21) and "reaction" (of a leftover).
static func meet(there: String, element: String) -> Dictionary:
	if there == element:
		return {kind = "again", name = name_of(element), does = "", leaves = element}
	if is_element(there):
		var made: Dictionary = (mixes()[mix_of(there, element)] as Dictionary).duplicate()
		made.kind = "mix"
		made.name = mix_of(there, element)
		return made
	if leftovers().has(there):
		var made: Dictionary = (leftovers()[there].meets[element] as Dictionary).duplicate()
		made.kind = "reaction"
		made.on = there
		return made
	return {kind = "alone", name = name_of(element), does = "", leaves = element}


static func _pair(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a


static func _read() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for mix: String in _all.mixes:
			_pairs[_pair(_all.mixes[mix].a, _all.mixes[mix].b)] = mix
	return _all

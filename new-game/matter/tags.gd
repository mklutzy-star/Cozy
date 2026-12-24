class_name Tags
extends RefCounted
## What everything is made of, the state it is in, and what is special about it, as words.
## Whatever acts on things looks at these and never at a thing's name, so a new thing works
## with all of it as soon as it has its words. Every word and its numbers are in tags.json.
## Which words something has says Matter.tags_on.

const DATA := preload("res://matter/tags.json")
## The kinds of words that there are, by their names in the file.
const KINDS: Array[String] = ["made of", "state", "special"]
## A flame of this many metres or more is a big fire.
const BIG_FLAME := 0.3


## Which kind of word this is, or "" if there is no such word.
static func kind_of(word: String) -> String:
	for kind in KINDS:
		if (DATA.data[kind] as Dictionary).has(word):
			return kind
	return ""


## What something mostly is: its first word that has a weight. "" if none has.
static func mostly(tags: Array) -> String:
	for word: String in tags:
		if _facts(word).has("weighs"):
			return word
	return ""


## A number of what something mostly is.
static func number(tags: Array, what: String, otherwise := 0.0) -> float:
	return _facts(mostly(tags)).get(what, otherwise)


## The biggest that a number is for anything that something is made of.
static func most(tags: Array, what: String, otherwise := 0.0) -> float:
	var biggest := otherwise
	for word: String in tags:
		biggest = maxf(biggest, _facts(word).get(what, otherwise) as float)
	return biggest


## The effect that shows what flies off something when it is hit, or "" if nothing does.
static func chips(tags: Array) -> String:
	for word: String in tags:
		if _facts(word).has("chips"):
			return _facts(word).chips
	return ""


## What it mostly is is iron or brass, so that it glows when it is hot.
static func is_metal(tags: Array) -> bool:
	return mostly(tags) in ["iron", "brass"]


## Only the words for what something solid is made of, without its state or the water on it.
static func solid(tags: Array) -> Array:
	return tags.filter(func(word: String) -> bool: return kind_of(word) == "made of" and not word in ["water", "ice"])


## What a paint on the models of the buildings means. Empty if nobody has said.
static func of_paint(paint: String) -> Array:
	return DATA.data.paints.get(paint, [])


static func _facts(word: String) -> Dictionary:
	for kind in KINDS:
		if (DATA.data[kind] as Dictionary).has(word):
			return DATA.data[kind][word]
	return {}

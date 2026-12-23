class_name Hidden
extends RefCounted
## What nobody sees who walks by: a bookcase that is a door, what lies under snow or in
## mud, what is shut away in a chest. Magic that finds things asks here, and it goes by
## the tags: whatever is `hidden` is found first, however far off it is.

## How far off something may be, in metres: one that is hidden on purpose, and any other.
const SECRET := 160.0
const OTHER := 60.0
## Snow or mud hides a thing of this size and less, in metres from its middle.
const SMALL := 0.1


## The nearest one to a place: {at, words}, or empty. With `needs` only what is made of that,
## and no thing that `past` says yes to.
static func nearest(from: Vector3, needs := "", past := Callable()) -> Dictionary:
	var found := _nearest_of(_secrets(needs, past), from, SECRET)
	return found if found else _nearest_of(_others(needs, from, past), from, OTHER)


static func _nearest_of(those: Array[Dictionary], from: Vector3, reach: float) -> Dictionary:
	var best := {}
	var least := reach
	for one in those:
		var far := (one.at as Vector3).distance_to(from)
		if far < least:
			least = far
			best = one
	return best


## What is hidden on purpose.
static func _secrets(needs: String, past: Callable) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for house in DoorsAndWindows.all:
		for leaf in house.leaves:
			if not leaf.is_open and _is_one(leaf.tags, "hidden", needs):
				all.append({at = house.global_transform * (leaf.hinge + leaf.across / 2.0), words = "There is a way there that nobody is meant to see."})
	for room in Furnishings.all:
		for piece in room.pieces:
			if not piece.gone and not piece.is_open and _is_one(piece.facts.tags, "hidden", needs):
				all.append({at = piece.place * piece.box.get_center(), words = "Something is hidden there."})
	for thing in Matter.current.things:
		if thing.is_inside_tree() and _is_one(thing.facts.tags, "hidden", needs) and not _is_past(thing, past):
			all.append({at = thing.middle(), words = "Something is hidden there."})
	return all


## What just can't be seen: under snow, ash or mud, behind a wall if it is iron that is
## looked for, or in something that is shut.
static func _others(needs: String, from: Vector3, past: Callable) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or needs != "" and not thing.facts.tags.has(needs) or _is_past(thing, past):
			continue
		var at := thing.middle()
		if thing.half_size() < SMALL and (Cover.hides(at) or Matter.current.water.is_mud(at)):
			all.append({at = at, words = "Something lies buried there."})
		elif needs != "" and at.distance_to(from) < OTHER and Matter.current.ray(from + Vector3.UP * 0.6, at, Matter.GROUND | Matter.BIG):
			all.append({at = at, words = "Something of %s is behind there." % needs})
	for room in Furnishings.all:
		for piece in room.pieces:
			if not piece.gone and not piece.is_open and _is_one(piece.facts.tags, "opens", needs):
				all.append({at = piece.place * piece.box.get_center(), words = "Something is shut away there."})
	return all


static func _is_past(thing: Thing, past: Callable) -> bool:
	return past.is_valid() and past.call(thing) as bool


static func _is_one(tags: Array, how: String, needs: String) -> bool:
	return tags.has(how) and (needs == "" or tags.has(needs))

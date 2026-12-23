class_name SpellLine
extends RefCounted
## A spell as a line of marks, read from left to right: how it goes, then the elements,
## then how much. This is only the reading of it. Nothing in here is seen or cast.
##
## The rules, from magic-system/seven/PLAN.md in the shared folder:
## - One how comes first: Touch, Throw or Self.
## - Then the elements in order. They gather in the hand one beat apart, join there, and
##   leave as one (Jullien, 23 December 2026: "Joined them"). The first two make their
##   mix, and each one after that meets what was left (Seven.meet). `steps` is what that
##   comes to where the line lands. The same element again is that element, stronger.
## - Stronger, Wider and Longer change every element before them in the line. Right after
##   the how they change the how. What each of them changes is on its line in cards.json.
## - A mark that would change nothing has no place on the line. It is `idle`, and the page
##   lets it slide back into the book.

## Seconds from one element of a line gathering in the hand to the next.
const BEAT := 0.3
## Places on a line to begin with, and the most that there will ever be.
const PLACES := 4
const MOST_PLACES := 10
## Longer after Throw: it goes off again this many seconds after the last time.
const AGAIN_EVERY := 2.0
const STRENGTHS: Array[String] = ["", ", stronger", ", stronger twice"]
const NUMBERS: Array[String] = ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

## One element of the line, with everything that the marks after it add.
class Beat:
	extends RefCounted
	var element := ""
	## How often each modifier counts for it.
	var mores: Dictionary[String, int] = {}
	## How often the same element is there again. Each time makes it one step stronger.
	var again := 0
	## The places of the line that it is made of: the element, and the same again.
	var places: Array[int] = []
	## What it makes with what the beat before it left, from Seven.meet.
	var makes: Dictionary = {}

	## 0, 1 for stronger, or 2 for stronger twice.
	func strength() -> int:
		return clampi(again + roundi(Cards.comes_to(mores, "strength")), 0, Cards.STRONGEST)

	## Metres across.
	func across() -> float:
		return Cards.comes_to(mores, "width")

	## How many times as long it stays.
	func lasts() -> float:
		return Cards.comes_to(mores, "time")

	## How many of it there are, side by side.
	func count() -> int:
		return roundi(Cards.comes_to(mores, "count"))

	## Whether it makes something with what was there before it: one of the 21 mixes, or
	## what a leftover does when this element meets it.
	func is_mixed() -> bool:
		return makes.kind in ["mix", "reaction"]


## One thing that happens where the line lands: an element alone, a mix of two, or what
## a leftover does when the next element meets it.
class Step:
	extends RefCounted
	## The line of elements.json that it is. Empty for an element alone.
	var rule: Dictionary = {}
	## The element that does it alone, or that came last to make it.
	var element := ""
	## Every element that went into it, in the order of the line.
	var of: Array[String] = []
	var beats: Array[Beat] = []

	func is_alone() -> bool:
		return rule.is_empty()

	# For a mix the strongest, the widest, the longest and the most of what it is made of
	# count.
	func strength() -> int:
		return beats.map(func(beat: Beat) -> int: return beat.strength()).max()

	func across() -> float:
		return beats.map(func(beat: Beat) -> float: return beat.across()).max()

	func lasts() -> float:
		return beats.map(func(beat: Beat) -> float: return beat.lasts()).max()

	func count() -> int:
		return beats.map(func(beat: Beat) -> int: return beat.count()).max()

	## How many metres Wider adds to how far each part of it reaches.
	func wider() -> float:
		return maxf(across() * 0.5 - Cards.REACH, 0.0)

	## How far from its middle it works, in metres.
	func reach() -> float:
		var most := across() * 0.5
		if not is_alone():
			for act: Dictionary in rule.acts:
				if act.has("reach"):
					most = maxf(most, (act.reach as float) + wider())
		return most

	func title() -> String:
		return Seven.name_of(element) if is_alone() else rule.name as String

	## Whether what it leaves stays for a time, so that Longer makes a difference to it.
	func is_timed() -> bool:
		return not is_alone() and (Seven.is_timed(rule.leaves) or Cards.is_timed(rule.acts))

	func take(beat: Beat) -> void:
		of.append(beat.element)
		beats.append(beat)

	## It goes on from what the step before it left: that is in it too.
	func follow(before: Step) -> void:
		of.assign(before.of)
		beats.assign(before.beats)


## The marks as they lie on the page, idle ones too.
var marks: Array[String] = []
var how := ""
## The modifiers that change the how.
var how_more: Array[String] = []
var beats: Array[Beat] = []
## What happens where it lands, in order. See `fold`.
var steps: Array[Step] = []
## The places whose mark changes nothing.
var idle: Array[int] = []
## What each more changes, for the quill's bracket: {at, from, to}, all places. `at` is
## the more itself.
var brackets: Array[Dictionary] = []

## What the last beat left, while reading.
var _there := ""


static func read(its_marks: Array[String]) -> SpellLine:
	var line := SpellLine.new()
	line.marks = its_marks.duplicate()
	for place in its_marks.size():
		var mark := its_marks[place]
		var counts := false
		if place >= MOST_PLACES:
			pass
		elif place == 0:
			counts = is_how(mark)
			line.how = mark if counts else ""
		elif line.how != "" and is_more(mark):
			counts = line._add_more(mark, place)
		elif line.how != "" and Seven.is_element(mark):
			counts = line._add_element(mark, place)
		if not counts:
			line.idle.append(place)
	line.steps = fold(line.beats)
	return line


static func is_how(mark: String) -> bool:
	return Cards.hows().has(mark)


static func is_more(mark: String) -> bool:
	return Cards.modifiers().has(mark)


## What a line of elements comes to where it lands. The first two make their mix, which
## takes the place of both. Every element after that meets what the step before it left,
## and what it makes there is a step of its own. An element that makes nothing with what
## is there does what it does alone.
static func fold(its_beats: Array[Beat]) -> Array[Step]:
	var all: Array[Step] = []
	for beat in its_beats:
		var step := Step.new()
		step.element = beat.element
		if beat.is_mixed():
			step.rule = beat.makes
			step.follow(all[-1])
			# Two elements make one thing, and neither is there by itself any more.
			if beat.makes.kind == "mix" and all[-1].is_alone():
				all.pop_back()
		step.take(beat)
		all.append(step)
	return all


## The same marks without those that change nothing.
static func tidied(its_marks: Array[String]) -> Array[String]:
	var line := read(its_marks)
	var kept: Array[String] = []
	for place in its_marks.size():
		if not line.idle.has(place):
			kept.append(its_marks[place])
	return kept


## Whether a mark could go at the end of these and change something.
static func takes(its_marks: Array[String], mark: String) -> bool:
	var longer := its_marks.duplicate()
	longer.append(mark)
	return not read(longer).idle.has(longer.size() - 1)


## Why the mark in this place changes nothing, for the page to say as it slides back.
static func why_idle(its_marks: Array[String], place: int) -> String:
	var mark := its_marks[place]
	var name := Seven.name_of(mark)
	if place >= MOST_PLACES:
		return "A line never has more than %d places." % MOST_PLACES
	if is_how(mark):
		return "How it goes comes first, and only once."
	var line := read(its_marks.slice(0, place))
	if line.how == "":
		return "A line begins with how it goes: Touch, Throw or Self."
	var how_name := Seven.name_of(line.how)
	if Seven.is_element(mark):
		return "%s can't get any stronger than that." % name
	if line.beats.is_empty():
		return "%s counts only once for %s." % [name, how_name] if line.how_more.has(mark) else "%s changes nothing for %s." % [name, how_name]
	if line.is_self() and Cards.modifier(mark).has("width"):
		return "On yourself, %s goes right after Self." % name
	if Cards.modifier(mark).has("time") and not line.beats.any(line._is_timed):
		return "Nothing in the line stays for a time, so %s changes nothing." % name
	return "Nothing in the line can get any %s." % mark


## It has a how and at least one element, so it can be cast.
func is_ready() -> bool:
	return how != "" and not beats.is_empty()


func is_self() -> bool:
	return how == "self"


## The element whose way a thrown line takes: the first that flies. Lightning is there at
## once and has no way of its own. With another element it rides on that one's, and comes
## down where it lands.
func flies() -> String:
	for beat in beats:
		if not is_at_once(beat.element):
			return beat.element
	return beats[0].element


static func is_at_once(element: String) -> bool:
	return Cards.of(element).flies.has("at_once")


## The other elements of the line, which show on what flies.
func rides() -> Array[String]:
	var others: Array[String] = []
	for beat in beats:
		if beat.element != flies() and not others.has(beat.element):
			others.append(beat.element)
	return others


## What the how does, with everything that the modifiers right after it change.
func goes() -> Dictionary:
	var its := Cards.how(how).duplicate()
	for more in how_more:
		for what: String in Cards.modifier(more):
			its.merge(Cards.how(how).get(what, {}) as Dictionary, true)
	return its


## How far it reaches: Touch and Throw in metres from the detective, Self round them.
func reach() -> float:
	return goes().reach


func _add_element(element: String, place: int) -> bool:
	if not beats.is_empty() and beats[-1].element == element:
		# The same again is that element, stronger.
		if beats[-1].strength() >= Cards.STRONGEST:
			return false
		beats[-1].again += 1
		beats[-1].places.append(place)
		return true
	var beat := Beat.new()
	beat.element = element
	beat.places.append(place)
	beat.makes = Seven.meet(_there, element)
	# What a mix left can be this element too. Then it is that element, stronger.
	if beat.makes.kind == "again":
		beat.again = 1
	beats.append(beat)
	_there = beat.makes.leaves if beat.is_mixed() or beat.makes.kind == "again" else element
	return true


func _add_more(more: String, place: int) -> bool:
	if beats.is_empty():
		var changes: Array = Cards.modifier(more).keys()
		if how_more.has(more) or not changes.any(func(what: String) -> bool: return Cards.how(how).has(what)):
			return false
		how_more.append(more)
		brackets.append({at = place, from = 0, to = place - 1})
		return true
	var first := -1
	for beat in beats:
		if _takes(beat, more):
			beat.mores[more] = beat.mores.get(more, 0) + 1
			if first < 0:
				first = beat.places[0]
	if first < 0:
		return false
	brackets.append({at = place, from = first, to = place - 1})
	return true


## Whether one more of a modifier makes any difference to this element.
func _takes(beat: Beat, more: String) -> bool:
	if beat.mores.get(more, 0) >= Cards.most(more):
		return false
	for what: String in Cards.modifier(more):
		match what:
			"strength":
				if beat.strength() < Cards.STRONGEST:
					return true
			"time":
				if _is_timed(beat):
					return true
			_:
				# How wide it is on yourself belongs to the how: that goes right after Self.
				if not is_self():
					return true
	return false


## Whether what this element is part of stays for a time.
func _is_timed(beat: Beat) -> bool:
	for step in fold(beats):
		if step.beats.has(beat) and not step.is_alone():
			return step.is_timed()
	return Cards.is_timed(Cards.acts(beat.element, is_self()))


# --- In words ---------------------------------------------------------------------------

## A name for the page: what the line makes in the end.
func title() -> String:
	if how == "":
		return "An empty page"
	if beats.is_empty():
		return Seven.name_of(how)
	var last := steps[-1]
	if not last.is_alone():
		return last.rule.name
	if steps.size() == 1:
		return Seven.name_of(last.element) + STRENGTHS[last.strength()]
	return Seven.name_of(_in_turn())


## The sentence that reads the line out.
func says() -> String:
	if how == "":
		return "Begin with how it goes: Touch, Throw or Self."
	var all: Array[String] = [_how_says()]
	if beats.is_empty():
		all.append("Now add an element.")
	elif beats.size() == 1:
		all.append(_alone_says(beats[0]))
	else:
		all.append_array(_joined_says())
	return " ".join(all)


func _how_says() -> String:
	var its := goes()
	var words := ""
	match how:
		"touch":
			words = "By touch, up to %s metres in front of you." % _number(reach())
			if its.has("held"):
				words += " It goes on while you hold Cast."
		"throw":
			words = ("Thrown straight and fast, up to %s metres." if its.has("straight") else "Thrown where you aim, up to %s metres.") % _number(reach())
			if its.has("fan"):
				words += " %s at once, in a fan." % _in_words(its.fan).capitalize()
			if its.has("again"):
				words += " It stays where it lands and goes off %d times, %s seconds apart." % [its.again, _number(AGAIN_EVERY)]
		"self":
			words = "On yourself." if how_more.is_empty() else "Up to %s metres round yourself." % _number(reach())
	return words


## What one element does when it meets nothing.
func _alone_says(beat: Beat) -> String:
	var words := Cards.says(beat.element, beat.strength(), is_self())
	if is_self():
		return words % _number(_seconds_on_self(beat)) if words.contains("%s") else words
	if beat.across() != 1.0:
		words += " %s metres across." % _number(beat.across())
	return words + _how_long(beat.lasts()) + _how_many(beat.count())


func _seconds_on_self(beat: Beat) -> float:
	for act: Dictionary in Cards.acts(beat.element, true):
		if act.has("stays"):
			return Cards.sized(act, beat.strength(), 0.0, beat.lasts()).stays
	return 0.0


## How strong, wide and long what two elements make is, in words. Wider adds to how far
## each part of it reaches, so it is said as what it adds.
func _mixed_how_much(step: Step) -> String:
	var words := ["", " Half as strong again.", " Twice as strong."][step.strength()] as String
	if step.wider() > 0.0:
		words += " %s metres wider." % _number(step.wider() * 2.0)
	if step.is_timed():
		words += _how_long(step.lasts())
	return words + _how_many(step.count())


static func _how_long(times: float) -> String:
	return "" if times == 1.0 else " It stays %s times as long." % _in_words(times)


static func _how_many(count: int) -> String:
	return "" if count == 1 else " %s of it, side by side." % _in_words(count).capitalize()


## Several elements: that they leave as one, and what that does where it lands.
func _joined_says() -> Array[String]:
	var names: Array[String] = []
	for beat in beats:
		names.append(Seven.name_of(beat.element) if names.is_empty() else beat.element)
	var joined := "%s join in your hand and %s as one" % [_listed(names), "work" if is_self() else "go"]
	var last := steps[-1]
	var all: Array[String] = []
	if steps.size() == 1:
		all.append("%s: %s." % [joined, last.title()])
	else:
		all.append("%s. %s." % [joined, Seven.name_of(_in_turn())])
	if not last.is_alone():
		all.append((last.rule.does as String) + _mixed_how_much(last))
	elif steps.all(func(step: Step) -> bool: return step.is_alone()):
		all.append("They make nothing together, so each does what it does alone.")
	return all


## The steps by name, as they come: "first lava, then black stone".
func _in_turn() -> String:
	var names: Array[String] = []
	for step in steps:
		names.append(step.title().left(1).to_lower() + step.title().substr(1) + (STRENGTHS[step.strength()] if step.is_alone() else ""))
	return "first " + ", then ".join(names)


static func _listed(names: Array[String]) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


## "three" for 3, and 2.5 for 2.5.
static func _in_words(value: float) -> String:
	return NUMBERS[int(value)] if is_equal_approx(value, roundf(value)) and value < NUMBERS.size() else _number(value)


## 2.5 for 2.5, and 5 for 5.0.
static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else str(snappedf(value, 0.1))

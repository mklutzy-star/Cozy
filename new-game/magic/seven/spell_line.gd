class_name SpellLine
extends RefCounted
## A spell as a line of marks, read from left to right: how it goes, then the elements,
## then how much. This is only the reading of it. Nothing in here is seen or cast.
##
## The rules, from magic-system/seven/PLAN.md in the shared folder:
## - One how comes first: Touch, Throw or Self.
## - Then the elements in order, one beat apart. Each meets what the one before it left,
##   and the two make their mix (Seven.meet). The same element again is that element,
##   stronger.
## - Stronger, Wider and Longer change every element before them in the line. Right after
##   the how they change the how.
## - A mark that would change nothing has no place on the line. It is `idle`, and the page
##   lets it slide back into the book.

const HOWS: Array[String] = ["touch", "throw", "self"]
const MORES: Array[String] = ["stronger", "wider", "longer"]
## Seconds from one element of a line to the next.
const BEAT := 0.3
## Places on a line to begin with, and the most that there will ever be.
const PLACES := 4
const MOST_PLACES := 10
## How often each more counts for one element.
const MOST := {"stronger": 2, "wider": 3, "longer": 2}
## The mores that change each how. One of each is all that counts.
const HOW_TAKES := {"touch": ["stronger", "longer"], "throw": ["stronger", "wider", "longer"], "self": ["wider"]}
## Metres across of what an element does, for none to three Widers.
const ACROSS: Array[float] = [1.0, 3.0, 6.0, 10.0]
## Times as long, for none to two Longers.
const LASTS: Array[float] = [1.0, 3.0, 9.0]
## How far Touch reaches and Throw flies, without Stronger and with it, in metres.
const TOUCH_REACH: Array[float] = [2.5, 5.0]
const THROW_REACH: Array[float] = [25.0, 40.0]
## Wider after Throw: this many at once, in a fan.
const FAN := 3
## Longer after Throw: it goes off this often where it landed, this many seconds apart.
const AGAIN := 5
const AGAIN_EVERY := 2.0
## How far round the detective Self works, without Wider and with it.
const ROUND: Array[float] = [1.0, 3.0]
## What stays for a time when an element works alone, over there and on yourself. Longer
## changes these and no others: air stays nowhere, and what nature and earth make over
## there stays for good.
const TIMED: Array[String] = ["fire", "water", "ice", "lightning"]
const TIMED_ON_SELF: Array[String] = ["fire", "water", "ice", "nature"]
## For each element as it is, stronger, and stronger twice: litres of water, metres a
## second of wind, and how high earth comes up, in metres.
const LITRES: Array[float] = [5.0, 15.0, 40.0]
const WINDS: Array[float] = [5.0, 10.0, 18.0]
const RISES: Array[float] = [0.6, 1.6, 3.0]
## Seconds that what stays over there stays, before Longer.
const STAYS := {"fire": 20.0, "ice": 20.0, "lightning": 5.0}
## And on yourself: how high air throws you and how far lightning takes you, in metres,
## and from how far off water puts fires out.
const LEAPS: Array[float] = [2.5, 4.5, 8.0]
const DASHES: Array[float] = [6.0, 12.0, 18.0]
const DOUSES: Array[float] = [0.0, 2.0, 5.0]
## What each element does alone over there, as it is, stronger, and stronger twice.
const ALONE := {
	"fire": ["Fire lights what burns, warms, and dries 3 litres.", "Fire that lights wet things too. Iron goes soft in it.", "Fire that melts stone."],
	"water": ["5 litres of water: it wets, washes and puts out a small fire.", "15 litres of water.", "40 litres of water."],
	"air": ["A wind of 5 metres a second, for leaves, dust and candles.", "A wind of 10 metres a second, for chairs and doors.", "A wind of 18 metres a second, for carts."],
	"ice": ["Frost. It freezes water 10 cm deep, and keeps food.", "Crystals of ice to stand on, 1.2 metres tall. Iron goes brittle.", "Ice that freezes the sea thick enough to walk on."],
	"lightning": ["Lightning strikes the tallest iron within 3 metres, or the spot. It starts machines.", "Lightning that jumps on three times.", "Lightning that splits stone and wood."],
	"nature": ["What belongs there grows: grass, flowers, crops.", "Bushes grow.", "A tree grows."],
	"earth": ["The ground comes up 0.6 metres: a step.", "The ground comes up 1.6 metres: a wall.", "The ground comes up 3 metres, up to a window."],
}
## What each does on yourself, as it is, stronger, and stronger twice. %s is seconds.
const ON_SELF := {
	"fire": ["A ring of flame round you for %s seconds: light, warmth and dry clothes.", "A ring of flame round you for %s seconds, 1.6 metres tall. Nobody gets through it.", "A ring of flame round you for %s seconds, that rolls outwards to 4 metres."],
	"water": ["You are soaked. Fire can't burn you for %s seconds.", "You are soaked for %s seconds, and every fire within 2 metres goes out.", "You are soaked for %s seconds, and every fire within 5 metres goes out."],
	"air": ["You leap 2.5 metres. Keep holding Cast to glide.", "You leap 4.5 metres, onto a shed. Keep holding Cast to glide.", "You leap 8 metres, onto a house. Keep holding Cast to glide."],
	"ice": ["Water freezes round your feet as you walk, for %s seconds.", "Water freezes round your feet for %s seconds, thick enough for a cart.", "Water freezes 2 metres round you for %s seconds, thick enough for a cart."],
	"lightning": ["A dash of 6 metres in a flash, but not through walls.", "A dash of 12 metres in a flash, but not through walls.", "A dash of 18 metres in a flash, but not through walls."],
	"nature": ["Leaves cover you for %s seconds. Nobody sees you while you stand still.", "Leaves cover you for %s seconds. Nobody sees you unless you run.", "Leaves cover you for %s seconds. Nobody sees you, even when you run."],
	"earth": ["The ground lifts you 0.6 metres.", "The ground lifts you 1.6 metres.", "The ground lifts you 3 metres."],
}
## Seconds that each of those lasts, before Longer: as it is, stronger, and stronger twice.
const SELF_LASTS := {"fire": [10.0, 10.0, 10.0], "water": [20.0, 20.0, 20.0], "ice": [20.0, 60.0, 60.0], "nature": [20.0, 20.0, 20.0]}

## The names of the mixes and reactions that the game can cast by now (LineCast says
## which). Until one is in, its elements work alone, one after the other, and the page
## says so.
static var in_the_game: Array[String] = []


## One element of the line, with everything that the marks after it add.
class Beat:
	extends RefCounted
	var element := ""
	## How many times stronger, wider and longer: 0 to 2, 0 to 3, 0 to 2.
	var strong := 0
	var wide := 0
	var long := 0
	## The places of the line that it is made of: the element, and the same again.
	var places: Array[int] = []
	## What it makes with what the beat before it left, from Seven.meet.
	var makes: Dictionary = {}

	func across() -> float:
		return SpellLine.ACROSS[wide]

	func lasts() -> float:
		return SpellLine.LASTS[long]

	## Seconds that it lasts on yourself. 0 for what is over in a moment.
	func lasts_on_self() -> float:
		return (SpellLine.SELF_LASTS[element][strong] as float) * lasts() if SpellLine.SELF_LASTS.has(element) else 0.0

	## Seconds that it stays over there. INF for what stays for good, 0 for what doesn't.
	func stays() -> float:
		if SpellLine.STAYS.has(element):
			return (SpellLine.STAYS[element] as float) * lasts()
		return 0.0 if element == "air" else INF

	## Whether what it makes with the beat before is something the game can cast.
	func is_mixed() -> bool:
		return makes.kind in ["mix", "reaction"] and SpellLine.in_the_game.has(makes.name)


## The marks as they lie on the page, idle ones too.
var marks: Array[String] = []
var how := ""
## Which of the mores change the how.
var how_more: Dictionary[String, bool] = {}
var beats: Array[Beat] = []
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
			counts = HOWS.has(mark)
			line.how = mark if counts else ""
		elif line.how != "" and MORES.has(mark):
			counts = line._add_more(mark, place)
		elif line.how != "" and Seven.is_element(mark):
			counts = line._add_element(mark, place)
		if not counts:
			line.idle.append(place)
	return line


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
	if HOWS.has(mark):
		return "How it goes comes first, and only once."
	var line := read(its_marks.slice(0, place))
	if line.how == "":
		return "A line begins with how it goes: Touch, Throw or Self."
	var how_name := Seven.name_of(line.how)
	if Seven.is_element(mark):
		return "%s can't get any stronger than that." % name
	if line.beats.is_empty():
		return "%s counts only once for %s." % [name, how_name] if line.how_more.has(mark) else "%s changes nothing for %s." % [name, how_name]
	if line.is_self() and mark == "wider":
		return "On yourself, Wider goes right after Self."
	if mark == "longer" and not line.beats.any(func(beat: Beat) -> bool: return line._takes(beat, mark)):
		return "Nothing in the line stays for a time, so Longer changes nothing."
	return "Nothing in the line can get any %s." % mark


## It has a how and at least one element, so it can be cast.
func is_ready() -> bool:
	return how != "" and not beats.is_empty()


func is_self() -> bool:
	return how == "self"


## How far it reaches: Touch and Throw in metres from the detective, Self round them.
func reach() -> float:
	match how:
		"touch": return TOUCH_REACH[int(how_more.has("stronger"))]
		"throw": return THROW_REACH[int(how_more.has("stronger"))]
	return ROUND[int(how_more.has("wider"))]


func _add_element(element: String, place: int) -> bool:
	if not beats.is_empty() and beats[-1].element == element:
		# The same again is that element, stronger.
		if beats[-1].strong >= MOST.stronger or not _takes(beats[-1], "stronger"):
			return false
		beats[-1].strong += 1
		beats[-1].places.append(place)
		return true
	var beat := Beat.new()
	beat.element = element
	beat.places.append(place)
	beat.makes = Seven.meet(_there, element)
	# What a mix left can be this element too. Then it is that element, stronger.
	if beat.makes.kind == "again":
		beat.strong = 1
	beats.append(beat)
	_there = beat.makes.leaves if beat.is_mixed() or beat.makes.kind == "again" else element
	return true


func _add_more(more: String, place: int) -> bool:
	if beats.is_empty():
		if not (HOW_TAKES[how] as Array).has(more) or how_more.has(more):
			return false
		how_more[more] = true
		brackets.append({at = place, from = 0, to = place - 1})
		return true
	var first := -1
	for beat in beats:
		if _level(beat, more) < (MOST[more] as int) and _takes(beat, more):
			_raise(beat, more)
			if first < 0:
				first = beat.places[0]
	if first < 0:
		return false
	brackets.append({at = place, from = first, to = place - 1})
	return true


## Whether a more makes any difference to this element.
func _takes(beat: Beat, more: String) -> bool:
	if is_self():
		# Wider on yourself belongs to the how: it goes right after Self.
		match more:
			"stronger": return true
			"longer": return TIMED_ON_SELF.has(beat.element)
		return false
	if more == "longer":
		return Seven.is_timed(beat.makes.leaves) if beat.is_mixed() else TIMED.has(beat.element)
	return true


static func _level(beat: Beat, more: String) -> int:
	match more:
		"stronger": return beat.strong
		"wider": return beat.wide
	return beat.long


static func _raise(beat: Beat, more: String) -> void:
	match more:
		"stronger": beat.strong += 1
		"wider": beat.wide += 1
		"longer": beat.long += 1


# --- In words ---------------------------------------------------------------------------

## A name for the page: what the line makes in the end.
func title() -> String:
	if how == "":
		return "An empty page"
	if beats.is_empty():
		return Seven.name_of(how)
	var last := beats[-1]
	if last.is_mixed():
		return last.makes.name
	if beats.size() == 1:
		return Seven.name_of(last.element) + ["", ", stronger", ", stronger twice"][last.strong]
	var names: Array[String] = []
	for beat in beats:
		names.append(Seven.name_of(beat.element) if names.is_empty() else beat.element)
	return ", then ".join(names)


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
		all.append_array(_chain_says())
	return " ".join(all)


func _how_says() -> String:
	var words := ""
	match how:
		"touch":
			words = "By touch, up to %s metres in front of you." % _number(reach())
			if how_more.has("longer"):
				words += " It goes on while you hold Cast."
		"throw":
			words = ("Thrown straight and fast, up to %s metres." if how_more.has("stronger") else "Thrown where you aim, up to %s metres.") % _number(reach())
			if how_more.has("wider"):
				words += " %s at once, in a fan." % ["", "One", "Two", "Three", "Four", "Five"][FAN]
			if how_more.has("longer"):
				words += " It stays where it lands and goes off %d times, %s seconds apart." % [AGAIN, _number(AGAIN_EVERY)]
		"self":
			words = "Up to 3 metres round yourself." if how_more.has("wider") else "On yourself."
	return words


## What one element does when it meets nothing.
func _alone_says(beat: Beat) -> String:
	if is_self():
		var on_self := ON_SELF[beat.element][beat.strong] as String
		return on_self % _number(beat.lasts_on_self()) if on_self.contains("%s") else on_self
	var words: String = ALONE[beat.element][beat.strong]
	return words + _how_much(beat)


## Wider and Longer in words.
func _how_much(beat: Beat) -> String:
	var words := ""
	if beat.wide > 0:
		words += " %s metres across." % _number(beat.across())
	if beat.long > 0:
		words += " It stays %s times as long." % ["", "three", "nine"][beat.long]
	return words


## Several elements: what each makes with what was there, and the last of them in full.
func _chain_says() -> Array[String]:
	var all: Array[String] = []
	var chain := Seven.name_of(beats[0].element)
	# What the plan has for these, whether or not the game can cast it yet.
	var waits: Array[String] = []
	var there := beats[0].element
	for n in range(1, beats.size()):
		var beat := beats[n]
		var planned := Seven.meet(there, beat.element)
		there = planned.leaves
		chain += ", then %s" % beat.element
		if beat.is_mixed():
			chain += ": %s" % beat.makes.name
		elif planned.kind in ["mix", "reaction"] and not waits.has(planned.name as String):
			waits.append(planned.name as String)
	all.append(chain + ".")
	var last := beats[-1]
	if last.is_mixed():
		all.append((last.makes.does as String) + _how_much(last))
	if not waits.is_empty():
		all.append("They work alone for now, a beat apart. %s %s with the mixes." % [_listed(waits), "comes" if waits.size() == 1 else "come"])
	return all


static func _listed(names: Array[String]) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


## 2.5 for 2.5, and 5 for 5.0.
static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else str(snappedf(value, 0.1))

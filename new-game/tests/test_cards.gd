extends "res://tests/in_town.gd"
## The cards of the elements and the lines of the modifiers. It fails if a card is not
## complete: a look, what it does over there and on the detective with its numbers, and
## what counts as it. And it plays with an element and with modifiers that nobody has ever
## heard of, which have to work from their entries alone.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_cards.gd

## What a modifier can change.
const CHANGES: Array[String] = ["strength", "width", "time", "count"]
const ON_A_CARD: Array[String] = ["counts", "joins", "flies", "light", "once_a_place", "alone", "on_self"]

## What is wrong with the card or the line that is being read.
var _wrong: Array[String] = []


func _initialize() -> void:
	_every_card()
	_every_number()
	_every_modifier()
	_every_how()
	_sizes()
	_made_up_modifiers()
	await _open_town()
	await _water_lies_longer()
	await _made_up_modifiers_in_town()
	await _made_up_element()
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func _needs(ok: bool, what: String) -> void:
	if not ok:
		_wrong.append(what)


## Checks that nothing was wrong, and starts again with a clean slate.
func _nothing_wrong(whose: String) -> void:
	check(_wrong.is_empty(), "%s %s" % [whose, _wrong])
	_wrong.clear()


# --- Every card is complete -----------------------------------------------------------------

func _every_card() -> void:
	var cards: Dictionary = Cards.DATA.data.elements
	check(cards.keys() == Seven.elements() and LineMarks.of_kind("element").size() == cards.size(), "%d elements, each with a look, a card and a mark" % cards.size())
	for element in Seven.elements():
		var card: Dictionary = cards.get(element, {})
		for part: String in card:
			_needs(part in ON_A_CARD, "nobody reads \"%s\"" % part)
		_the_look(element)
		_the_way_there(element, card)
		_what_counts(card)
		_what_it_does(card.get("alone", {}), false)
		_what_it_does(card.get("on_self", {}), true)
		_nothing_wrong("the card of %s is complete" % element)


func _the_look(element: String) -> void:
	_needs(Seven.tones(element).size() == 4, "it has no four tones")
	_needs(Seven.also(element) != "", "it has no other name")
	var mark := LineMarks.facts(element)
	_needs(mark.get("name", "") != "" and mark.has("color") and mark.has("ink_colour") and not LineMarks.shapes(element).is_empty(), "its mark isn't complete")
	_needs(LineMarks.picture(element) != null, "nobody has drawn its mark in ink")
	for effect: String in ["gather", "hit"]:
		_needs(not FleckRecipes.of("%s %s" % [effect, element]).is_empty(), "it has no effect \"%s\"" % effect)


## How it gets there, and how it lights the place up.
func _the_way_there(element: String, card: Dictionary) -> void:
	var flies: Dictionary = card.get("flies", {})
	var shown: String = flies.get("rides_as", "fly " + element)
	_needs(not FleckRecipes.of(shown).is_empty(), "nothing is seen of it on its way")
	_needs(flies.get("at_once", false) or flies.get("speed", 0.0) > 0.0 and flies.has("falls"), "it doesn't say how it flies")
	var light: Dictionary = card.get("light", {})
	_needs(light.get("flash", 0.0) > 0.0 and light.get("shines", 0.0) > 0.0, "it doesn't say how bright it is")


## What counts as it, or an empty list if nothing in the world does.
func _what_counts(card: Dictionary) -> void:
	_needs(card.has("counts"), "it doesn't say what counts as it")
	for words: String in (card.get("counts", []) as Array) + (card.get("joins", {}) as Dictionary).values():
		for word in words.split(" "):
			_needs(Tags.kind_of(word) != "", "\"%s\" is no tag" % word)
	for other: String in card.get("joins", {}):
		_needs(Seven.acts_as(other) != "", "\"%s\" is nothing that it could meet" % other)


## What it does, over there or on the detective: acts that the game knows, with their
## numbers, and a sentence for each strength.
func _what_it_does(does: Dictionary, on_self: bool) -> void:
	var where := "on yourself" if on_self else "over there"
	var acts: Array = does.get("acts", [])
	_needs(not acts.is_empty(), "it does nothing %s" % where)
	for act: Dictionary in acts:
		_needs(OnSelf.knows(act) if on_self else Acts.knows(act), "the game can't do %s" % [act])
		for word: String in act:
			if act[word] is String:
				continue
			_needs(Cards.DATA.data.numbers.has(word), "nobody says what \"%s\" is" % word)
			_needs(not act[word] is Array or (act[word] as Array).size() == Cards.STRONGEST + 1, "\"%s\" isn't one number, or one for each strength" % word)
	_needs(on_self or acts.any(func(act: Dictionary) -> bool: return act.has("stays")), "it doesn't say how long it stays")
	var says: Array = does.get("says", [])
	_needs(says.size() == Cards.STRONGEST + 1, "it has %d sentences %s, one for each strength is needed" % [says.size(), where])
	for words: String in says:
		_needs(words.ends_with("."), "\"%s\" is no sentence" % words)
		_needs(words.contains("%s") == (on_self and acts.any(func(act: Dictionary) -> bool: return act.has("stays"))), "\"%s\" says how long it lasts, or should" % words)


## Every number in the table is one that a card has or an act in elements.json, and says
## what it is and what it goes by.
func _every_number() -> void:
	var used := {}
	_numbers_in(Cards.DATA.data.elements, used)
	_numbers_in(Seven.mixes(), used)
	_numbers_in(Seven.leftovers(), used)
	var numbers: Dictionary = Cards.DATA.data.numbers
	for word: String in numbers:
		_needs(used.has(word), "no act has \"%s\"" % word)
		_needs((numbers[word].get("about", "") as String).ends_with("."), "nobody says what \"%s\" is" % word)
		_needs(Cards.goes_by(word) in CHANGES + ([""] as Array[String]), "\"%s\" goes by something that no modifier changes" % word)
	_nothing_wrong("%d numbers, each with what it is and what it goes by" % numbers.size())


## The names of the numbers of every act that is in here somewhere.
func _numbers_in(all: Variant, found: Dictionary) -> void:
	if all is Dictionary:
		for word: String in all:
			if (all as Dictionary).has("do") and not all[word] is String:
				found[word] = true
			_numbers_in(all[word], found)
	elif all is Array:
		for one: Variant in all:
			_numbers_in(one, found)


# --- Modifiers, and how a spell goes ----------------------------------------------------------

func _every_modifier() -> void:
	check(Cards.modifiers() == LineMarks.of_kind("more"), "%d modifiers, each with a mark: %s" % [Cards.modifiers().size(), ", ".join(Cards.modifiers())])
	for id in Cards.modifiers():
		var line := Cards.modifier(id)
		_needs(not line.is_empty() and line.keys().all(func(what: String) -> bool: return what in CHANGES), "%s changes %s" % [id, ", ".join(line.keys())])
		for what: String in line:
			var steps: Array = line[what]
			_needs(steps.size() > 1 and steps[0] == (0.0 if what == "strength" else 1.0), "without %s the %s isn't as it was" % [id, what])
			for n in range(1, steps.size()):
				_needs(steps[n] > steps[n - 1], "%s number %d is no more %s" % [id, n, what])
	_nothing_wrong("each says which numbers it changes, and to what")


func _every_how() -> void:
	check(Cards.hows() == LineMarks.of_kind("how"), "three ways for a spell to go, each with a mark: %s" % ", ".join(Cards.hows()))
	for id in Cards.hows():
		var line := Cards.how(id)
		_needs(line.get("reach", 0.0) > 0.0, "%s doesn't say how far it reaches" % id)
		for what: String in line:
			_needs(what == "reach" or what in CHANGES and line[what] is Dictionary, "%s knows no \"%s\"" % [id, what])
	_nothing_wrong("and each says how far it reaches, and what a modifier does to it")


## Stronger, Wider and Longer worked into the numbers of an act.
func _sizes() -> void:
	var blast := Cards.sized({do = "push", speed = 9.0, reach = 3.0, stays = 2.0}, 2, 1.0, 3.0)
	check(blast.speed == 18.0 and blast.reach == 4.0 and blast.stays == 6.0, "stronger twice, two metres wider and longer: %s" % [blast])
	check(Cards.sized({do = "turn", stays = "for good"}, 1, 0.0, 9.0).stays == "for good", "for good is not longer than for good")
	var fire := Cards.sized({do = "burn", stays = 4.0}, 1, 0.0, 1.0)
	check(fire.stays == 4.0 and fire.dries == 9.0 and fire.heats == 2.0, "what an act doesn't say is as on the card of the element that does it: %s" % [fire])
	check(Cards.sized({do = "strike", hard = 0}, 2, 0.0, 1.0).jumps == 0.0, "an act that says for itself how hard it is, is that hard")


## Two that nobody has drawn: three at once, and one that changes two numbers.
func _made_up_modifiers() -> void:
	var all: Dictionary = Cards.DATA.data.modifiers
	all.many = {count = [1.0, 3.0, 5.0]}
	all.huge = {width = [1.0, 4.0], time = [1.0, 2.0]}
	for element in Seven.elements():
		var line := SpellLine.read(["throw", element, "many", "many"])
		_needs(line.idle.is_empty() and line.beats[0].count() == 5, "%s comes %d times" % [element, line.beats[0].count()])
		line = SpellLine.read(["touch", element, "huge", "wider", "longer"])
		# What stays for good, or not at all, takes no Longer.
		var longest := 2.0 if element in ["air", "nature", "earth"] else 6.0
		_needs(is_equal_approx(line.beats[0].across(), 12.0) and is_equal_approx(line.beats[0].lasts(), longest), "%s is %s metres across and stays %s times as long" % [element, line.beats[0].across(), line.beats[0].lasts()])
		_needs(line.says().contains("12 metres across."), line.says())
	_needs(SpellLine.read(["throw", "fire", "many", "many", "many"]).idle == ([4] as Array[int]), "a third one counts too")
	_nothing_wrong("two made-up modifiers work on every element, with a line of data each: \"%s\"" % SpellLine.read(["throw", "fire", "many"]).says())
	all.erase("many")
	all.erase("huge")


# --- In the town ------------------------------------------------------------------------------

func _water_lies_longer() -> void:
	var gone: Array[float] = []
	for longer in ["", " longer"] as Array[String]:
		await _mix(gone.size(), "throw water" + longer)
		await _wait(3.0)
		var water := Matter.current.water
		var before := water.soaked
		await _wait(8.0)
		gone.append(water.soaked - before)
		await _tidy()
	# Not to the drop, because no two puddles are the same.
	check(gone[0] > 0.02 and gone[0] / gone[1] > 2.0 and gone[0] / gone[1] < 4.0, "with Longer a puddle soaks away three times as slowly (%.3f litres in 8 seconds, and %.3f)" % gone)
	var towel := _put("besom", _ground(_field(3)))
	Acts.run(Cards.acts("water"), _spot({position = towel.middle(), normal = Vector3.UP, collider = towel}))
	var damp := towel.damp
	await _tidy()
	var spot := _spot({position = towel.middle(), normal = Vector3.UP, collider = towel})
	towel.damp = 0.0
	spot.long = 3.0
	Acts.run(Cards.acts("water"), spot)
	Acts.run(Cards.acts("water"), spot)
	check(damp > 1.0 and is_equal_approx(towel.damp, damp * 3.0), "and a broom that it wets twice stays wet for %d seconds, not %d" % [towel.damp, damp])
	Matter.current.remove(towel)
	await _tidy()


func _made_up_modifiers_in_town() -> void:
	var all: Dictionary = Cards.DATA.data.modifiers
	all.many = {count = [1.0, 3.0]}
	await _mix(6, "throw fire many")
	await _wait(0.6)
	var fires := _fires()
	await _tidy()
	await _mix(7, "touch earth many")
	await _wait(0.8)
	var raised := Mound.all.size()
	check(fires == 3 and raised == 3, "\"many\" makes three fires side by side, and three steps (%d and %d)" % [fires, raised])
	await _tidy()
	all.erase("many")


## Metal: whatever is of iron counts as it, and alone it burns for three seconds. With fire
## it makes a forge.
func _made_up_element() -> void:
	var its: Dictionary = (Cards.of("fire")).duplicate(true)
	its.counts = ["iron"]
	its.alone.acts = [{do = "burn", stays = 3.0}]
	var cards: Dictionary = Cards.DATA.data.elements
	cards.metal = its
	Seven._read().elements.metal = {also = "none", tones = ["#ffffff", "#cccccc", "#999999", "#666666"]}
	Seven.mixes().Forge = {a = "metal", b = "fire", does = "A forge.", acts = [{do = "burn", stays = 2.0}], plays = [], leaves = "fire"}
	Reactions.take(Seven._read())
	var line := SpellLine.read(["throw", "metal", "stronger", "longer"])
	check(line.idle.is_empty() and line.title() == "Metal, stronger" and line.flies() == "metal", "a made-up element goes on the line like any other: \"%s\"" % line.says())
	check(SpellLine.read(["throw", "metal", "fire"]).title() == "Forge", "and makes its mix there")
	var iron := _hit_on_metal()
	check(Acts.there(_spot(iron)) == "metal", "what is of iron counts as it: %s" % [Matter.current.tags_on(iron)])
	check(await _makes("fire", iron) == "Forge", "so fire on that makes a forge")
	await _tidy()
	var at := _ground(_field(9))
	check(Acts.land("metal", _spot(_hit(at + Vector3.UP, at + Vector3.DOWN))).is_empty() and _fires() == 1, "alone it does what is on its card")
	await _wait(3.5)
	check(_fires() == 0, "for as long as is on its card")


## Fires on the ground that haven't gone out yet.
func _fires() -> int:
	return Matter.current.blazes.filter(func(blaze: Blaze) -> bool: return blaze.is_burning()).size()


## Some furniture of iron that nothing else comes before: it doesn't burn and holds no water.
func _hit_on_metal() -> Dictionary:
	for body in Furnishings.all:
		for piece in body.pieces:
			var tags: Array = Furnishings.DATA.data.models[piece.model].tags
			if tags == ["iron"]:
				var hit := _hit_on(piece.model)
				if hit and Matter.current.tags_on(hit).has("iron"):
					return hit
	return {}

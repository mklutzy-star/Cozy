extends SceneTree
## The new magic as plain data: the seven elements and what they make (Seven), and a
## spell as a line of marks (SpellLine). Nothing is cast here.
## Run with: godot --headless --path . -s tests/test_line.gd

var _bad := 0
var _checks := 0


func _initialize() -> void:
	_data()
	_reading()
	_steps()
	_blocks()
	_idle()
	_words()
	_every_short_line()
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


## elements.json holds together: every pair makes one thing, and every leftover has an
## answer for every element.
func _data() -> void:
	var elements := Seven.elements()
	var in_order: Array[String] = ["fire", "water", "air", "ice", "lightning", "nature", "earth"]
	check(elements == in_order, "seven elements, in the order of the book: %s" % [elements])
	check(Seven.mixes().size() == 21, "21 mixes (%d)" % Seven.mixes().size())
	var names := {}
	for a in elements:
		check(Seven.tones(a).size() == 4, "%s has four tones" % a)
		check(Seven.also(a) != "", "%s has its other name" % a)
		for b in elements:
			if a != b:
				var mix := Seven.mix_of(a, b)
				check(mix != "" and mix == Seven.mix_of(b, a), "%s and %s make one thing, either way round (%s)" % [a, b, mix])
				names[mix] = true
	check(names.size() == 21, "every mix is made by one pair (%d)" % names.size())
	check(Seven.leftovers().size() == 16, "16 leftovers (%d)" % Seven.leftovers().size())
	var left_by := {}
	for mix: String in Seven.mixes():
		var leaves: String = Seven.mixes()[mix].leaves
		check(Seven.is_element(leaves) or Seven.leftovers().has(leaves), "%s leaves an element or a leftover (%s)" % [mix, leaves])
		if Seven.leftovers().has(leaves):
			check(not left_by.has(leaves), "only %s leaves %s" % [mix, leaves])
			left_by[leaves] = mix
	check(left_by.size() == 16, "every leftover is left by a mix (%d)" % left_by.size())
	var reactions := 0
	var called := {}
	for leftover: String in Seven.leftovers():
		check(Seven.is_element(Seven.acts_as(leftover)), "%s acts as an element" % leftover)
		for element in elements:
			var made: Dictionary = Seven.leftovers()[leftover].meets[element]
			reactions += 1
			check(made.name != "" and made.does != "", "%s and %s: %s" % [leftover, element, made.get("name", "?")])
			check(not called.has(made.name), "the name %s is used once" % made.name)
			called[made.name] = true
			var leaves: String = made.leaves
			check(Seven.is_element(leaves) or Seven.leftovers().has(leaves) or Seven.ENDS.has(leaves), "%s leaves something known (%s)" % [made.name, leaves])
			check(Seven.mixes().has(made.like), "%s looks like one of the 21 (%s)" % [made.name, made.like])
	check(reactions == 112, "112 reactions of leftovers (%d)" % reactions)
	check(Seven.meet("", "fire").kind == "alone" and Seven.meet("glass", "fire").kind == "alone", "an element that meets nothing works alone")
	check(Seven.meet("fire", "fire").kind == "again", "the same element again is no mix")
	check(Seven.meet("fire", "water").name == "Steam" and Seven.meet("water", "fire").name == "Steam", "fire and water make steam, either way round")
	check(Seven.is_timed("lava") and not Seven.is_timed("living wall"), "lava stays for a time, and a living wall for good")


## What the marks of a line add up to.
func _reading() -> void:
	var line := _line("throw water ice wider")
	check(line.how == "throw" and line.beats.size() == 2 and line.idle.is_empty(), "throw, water, ice, wider is one how and two elements")
	check(line.beats[0].mores.get("wider", 0) == 1 and line.beats[1].mores.get("wider", 0) == 1, "Wider changes every element before it")
	check(line.brackets == [{at = 3, from = 1, to = 2}], "and the bracket runs over both: %s" % [line.brackets])
	line = _line("throw wider water ice")
	check(line.how_more.has("wider") and line.beats[0].mores.get("wider", 0) == 0 and line.beats[1].mores.get("wider", 0) == 0, "right after the how, Wider changes the how")
	check(line.brackets == [{at = 1, from = 0, to = 0}], "and its bracket is over the how: %s" % [line.brackets])
	line = _line("throw fire stronger water wider")
	check(line.beats[0].strength() == 1 and line.beats[1].strength() == 0, "Stronger doesn't change what comes after it")
	check(line.beats[0].mores.get("wider", 0) == 1 and line.beats[1].mores.get("wider", 0) == 1, "and a later Wider changes both")
	line = _line("touch fire fire")
	check(line.beats.size() == 1 and line.beats[0].strength() == 1 and line.beats[0].places == [1, 2], "the same element again is that element, stronger")
	line = _line("touch fire stronger fire")
	check(line.beats.size() == 1 and line.beats[0].strength() == 2, "with a Stronger between them it is stronger twice")
	line = _line("touch fire stronger stronger wider wider wider longer longer")
	var fire := line.beats[0]
	check(fire.strength() == 2 and fire.mores.get("wider", 0) == 3 and fire.mores.get("longer", 0) == 2 and line.idle.is_empty(), "an element takes two Strongers, three Widers and two Longers")
	check(is_equal_approx(fire.across(), 10.0) and is_equal_approx(fire.lasts(), 9.0), "which is 10 metres across and nine times as long")
	check(is_equal_approx(_line("touch fire").reach(), 2.5) and is_equal_approx(_line("touch stronger fire").reach(), 5.0), "Touch reaches 2.5 metres, and 5 with Stronger")
	check(is_equal_approx(_line("throw fire").reach(), 25.0) and is_equal_approx(_line("throw stronger fire").reach(), 40.0), "Throw flies 25 metres, and 40 with Stronger")
	check(is_equal_approx(_line("self fire").reach(), 1.0) and is_equal_approx(_line("self wider fire").reach(), 3.0), "Self is 1 metre round you, and 3 with Wider")
	check(not _line("").is_ready() and not _line("throw").is_ready() and not _line("throw wider").is_ready() and _line("throw air").is_ready(), "a line can be cast once it has a how and an element")
	check(_line("throw fire water").beats[1].makes.name == "Steam", "the second element knows what it makes with the first")


## What a line comes to where it lands: the first two elements make their mix, and each one
## after that meets what was left.
func _steps() -> void:
	var line := _line("throw fire water")
	check(line.steps.size() == 1 and line.steps[0].title() == "Steam" and line.steps[0].of == (["fire", "water"] as Array[String]), "fire and water are one step, and that is steam")
	line = _line("throw water air ice")
	check(line.steps.size() == 2 and line.steps[0].title() == "Rain" and line.steps[1].title() == "Snow cloud", "water, air, ice: rain, and then a snow cloud: %s" % [line.steps.map(func(step: SpellLine.Step) -> String: return step.title())])
	check(line.steps[1].of == (["water", "air", "ice"] as Array[String]), "and the second step has all three elements in it")
	line = _line("throw fire fire water wider")
	check(line.steps.size() == 1 and line.steps[0].strength() == 1 and line.steps[0].wider() == 1, "a mix is as strong and as wide as the most that one of its elements is")
	line = _line("throw water earth longer stronger air")
	check(line.steps[0].strength() == 1 and line.steps[1].strength() == 1, "and what comes after it is no weaker")
	line = _line("throw fire lightning fire")
	check(line.steps.size() == 2 and line.steps[0].title() == "Blast" and line.steps[1].is_alone() and line.steps[1].strength() == 1, "a blast leaves fire, and fire after it is fire, stronger")
	line = _line("throw lightning water")
	check(line.flies() == "water" and line.rides() == (["lightning"] as Array[String]), "lightning rides on whatever else is in the line")
	check(_line("throw earth air fire").flies() == "earth" and _line("throw lightning").flies() == "lightning" and _line("throw lightning").rides().is_empty(), "the first that flies gives the way, and lightning alone needs none")
	line = _line("throw air ice wider wider")
	check(is_equal_approx(line.steps[0].reach(), 1.5 + 2.5), "Wider adds to how far the parts of a mix reach (%.1f m)" % line.steps[0].reach())
	# In whatever order they come, and with any others before them, a line has no gaps.
	var wrong: Array[String] = []
	var elements := Seven.elements()
	for a in elements:
		for b in elements:
			for c in elements:
				if a == b or b == c:
					continue
				var three := _line("throw %s %s %s" % [a, b, c])
				if three.steps[0].of.slice(0, 2) != ([a, b] as Array[String]) or three.steps[0].is_alone() or three.steps[-1].element != c or three.says().contains("  ") or not three.says().ends_with("."):
					wrong.append("%s %s %s" % [a, b, c])
	check(wrong.is_empty(), "any three elements begin with the mix of the first two %s" % [wrong.slice(0, 5)])


## Every mix can be done as it is written. A leftover's own line counts once its blocks know
## every word of it, and until then the leftover does what it acts as.
func _blocks() -> void:
	for mix: String in Seven.mixes():
		for act: Dictionary in Seven.mixes()[mix].acts:
			check(Acts.knows(act), "%s can be done: %s" % [mix, act])
	var own := 0
	var by_acts := {"mix": 0, "again": 0, "alone": 0}
	for leftover: String in Seven.leftovers():
		for element in Seven.elements():
			var made := Seven.meet(leftover, element)
			if made.kind == "reaction":
				own += 1
				check((made.acts as Array).all(func(act: Dictionary) -> bool: return Acts.knows(act)), "%s can be done" % made.name)
			else:
				by_acts[made.kind] += 1
				var same := Seven.acts_as(leftover) == element
				check(made.kind == ("again" if same else "mix"), "%s and %s have something to do: %s" % [leftover, element, made.kind])
	check(own >= 15, "at least fifteen of the 112 have their own line (%d)" % own)
	print("of the 112 reactions of leftovers %d are done as they are written, %d by what the leftover acts as, and %d are the same element once more" % [own, by_acts.mix, by_acts.again])


## Marks that would change nothing slide back.
func _idle() -> void:
	for case: Array in [
		["fire", [0], "an element can't come first"],
		["stronger throw fire", [0, 1, 2], "nor a more, and nothing after it counts"],
		["throw fire self", [2], "a second how"],
		["touch wider fire", [1], "Wider after Touch"],
		["self stronger fire", [1], "Stronger after Self"],
		["self longer fire", [1], "Longer after Self"],
		["throw stronger stronger fire", [2], "the same more twice after the how"],
		["throw fire stronger stronger stronger", [4], "a third Stronger"],
		["throw fire fire fire fire", [4], "the same element a fourth time"],
		["throw fire wider wider wider wider", [5], "a fourth Wider"],
		["throw fire longer longer longer", [4], "a third Longer"],
		["throw air longer", [2], "Longer for air, which stays nowhere"],
		["throw nature longer", [2], "Longer for nature, which stays for good"],
		["throw earth longer", [2], "Longer for earth, which stays for good"],
		["self fire wider", [2], "Wider for an element on yourself"],
		["self air longer", [2], "Longer for a leap"],
		["throw fire water air ice lightning nature earth fire water air", [10], "an eleventh mark"],
	]:
		var line := _line(case[0])
		check(line.idle == case[1], "%s changes nothing (%s: %s)" % [case[2], case[0], line.idle])
	for kept: String in ["self earth stronger stronger", "self nature longer longer", "throw air earth wider", "throw fire longer", "throw fire air longer", "touch longer water", "self wider ice longer"]:
		check(_line(kept).idle.is_empty(), "nothing is idle in: %s" % kept)
	check(SpellLine.tidied(_marks("throw wider fire self stronger stronger stronger")) == _marks("throw wider fire stronger stronger"), "tidying takes out what changes nothing")
	var nothing: Array[String] = []
	check(SpellLine.takes(_marks("throw fire"), "stronger") and SpellLine.takes(_marks("self fire"), "stronger") and not SpellLine.takes(_marks("self fire"), "wider") and not SpellLine.takes(nothing, "fire"), "the page can ask whether a mark would count")


## What the page reads out.
func _words() -> void:
	check(_line("").says() == "Begin with how it goes: Touch, Throw or Self.", "an empty line asks for a how")
	check(_line("throw").says() == "Thrown where you aim, up to 25 metres. Now add an element.", "a how alone asks for an element: %s" % _line("throw").says())
	check(_line("throw fire").says() == "Thrown where you aim, up to 25 metres. Fire lights what burns, warms, and dries 3 litres.", _line("throw fire").says())
	check(_line("touch stronger longer water stronger wider").says() == "By touch, up to 5 metres in front of you. It goes on while you hold Cast. 15 litres of water. 3 metres across.", _line("touch stronger longer water stronger wider").says())
	check(_line("throw stronger wider longer ice longer").says() == "Thrown straight and fast, up to 40 metres. Three at once, in a fan. It stays where it lands and goes off 5 times, 2 seconds apart. Frost. It freezes water 10 cm deep, and keeps food. It stays three times as long.", _line("throw stronger wider longer ice longer").says())
	check(_line("self fire longer").says() == "On yourself. A ring of flame round you for 30 seconds: light, warmth and dry clothes.", _line("self fire longer").says())
	check(_line("self wider earth stronger stronger").says() == "Up to 3 metres round yourself. The ground lifts you 3 metres.", _line("self wider earth stronger stronger").says())
	check(_line("self air").says() == "On yourself. You leap 2.5 metres. Keep holding Cast to glide.", _line("self air").says())
	# Stronger counts for every element on yourself, twice.
	for element: String in Seven.elements():
		check(_line("self %s stronger stronger" % element).beats[0].strength() == 2 and _line("self %s %s %s" % [element, element, element]).beats[0].strength() == 2, "%s gets stronger twice on yourself" % element)
		check(_line("self %s stronger stronger stronger" % element).idle == ([4] as Array[int]), "and no more than that, for %s" % element)
	check(_line("self fire stronger").says() == "On yourself. A ring of flame round you for 10 seconds, 1.6 metres tall. Nobody gets through it.", _line("self fire stronger").says())
	check(_line("self ice stronger longer").says() == "On yourself. Water freezes round your feet for 180 seconds, thick enough for a cart.", _line("self ice stronger longer").says())
	check(_line("self lightning lightning lightning").says() == "On yourself. A dash of 18 metres in a flash, but not through walls.", _line("self lightning lightning lightning").says())
	check(_line("self water stronger stronger").says() == "On yourself. You are soaked for 20 seconds, and every fire within 5 metres goes out.", _line("self water stronger stronger").says())
	check(_stays("fire", 0) == 20.0 and _stays("fire", 1) == 60.0 and _stays("ice", 2) == 180.0 and _stays("lightning", 1) == 15.0 and _stays("earth", 1) == "for good" and _stays("air", 1) == "not at all", "how long each stays over there")
	check(_line("throw fire").title() == "Fire" and _line("throw fire fire").title() == "Fire, stronger" and _line("throw fire stronger stronger").title() == "Fire, stronger twice", "one element is called by its name and its strength")
	check(_line("").title() == "An empty page" and _line("self").title() == "Self", "and a line without one by what is there")
	# Several elements join in the hand and go as one, and the page says what that is.
	var steam := _line("throw fire water")
	check(steam.title() == "Steam", "two elements are called by what they make: %s" % steam.title())
	check(steam.says() == "Thrown where you aim, up to 25 metres. Fire and water join in your hand and go as one: Steam. %s" % Seven.mixes().Steam.does, steam.says())
	check(_line("self fire water").says().begins_with("On yourself. Fire and water join in your hand and work as one: Steam."), _line("self fire water").says())
	var snow := _line("touch water air ice wider stronger")
	check(snow.title() == "Snow cloud", "three are called by what they make in the end: %s" % snow.title())
	check(snow.says().begins_with("By touch, up to 2.5 metres in front of you. Water, air and ice join in your hand and go as one. First rain, then snow cloud. ") and snow.says().ends_with(" Half as strong again. 2 metres wider."), snow.says())
	check(_line("throw air earth longer").idle.is_empty() and _line("throw air earth longer").says().ends_with(" It stays three times as long."), "a sandstorm stays for a time, so Longer counts: %s" % _line("throw air earth longer").says())
	check(_line("throw nature earth longer").idle == ([3] as Array[int]), "and a living wall stays for good, so there it doesn't")


## Seconds that what an element does alone stays, with so many Longers. Or in words.
func _stays(element: String, longer: int) -> Variant:
	return Cards.sized(Cards.acts(element)[0], 0, 0.0, Cards.comes_to({"longer": longer} as Dictionary[String, int], "time")).stays


## Every line of up to four marks reads without a fault, and so do longer ones.
func _every_short_line() -> void:
	var all: Array[String] = []
	all.append_array(Cards.hows())
	all.append_array(Seven.elements())
	all.append_array(Cards.modifiers())
	check(all.size() == 13, "thirteen marks (%d)" % all.size())
	var lines := 0
	var tidy := 0
	var wrong: Array[String] = []
	var stack: Array[Array] = [[]]
	while not stack.is_empty():
		var marks: Array[String] = []
		marks.assign(stack.pop_back())
		var line := SpellLine.read(marks)
		lines += 1
		if line.idle.is_empty():
			tidy += 1
		var says := line.says()
		var kept := SpellLine.tidied(marks)
		if says == "" or not says.ends_with(".") or says.contains("%") or says.contains("  ") or line.title() == "" or not SpellLine.read(kept).idle.is_empty() or line.brackets.any(func(one: Dictionary) -> bool: return one.from > one.to or one.to != one.at - 1):
			wrong.append(" ".join(marks))
		for beat in line.beats:
			if beat.strength() > 2 or beat.mores.get("wider", 0) > 3 or beat.mores.get("longer", 0) > 2 or beat.places.is_empty() or beat.makes.is_empty():
				wrong.append(" ".join(marks))
		if marks.size() < 4:
			for mark in all:
				stack.append(marks + [mark])
	check(wrong.is_empty(), "%d lines of up to four marks read well, %d of them with nothing idle %s" % [lines, tidy, wrong.slice(0, 5)])
	var seed_was := 20261223
	seed(seed_was)
	var long_wrong: Array[String] = []
	for n in 3000:
		var marks: Array[String] = [Cards.hows().pick_random()]
		for k in randi_range(1, 11):
			marks.append(all[randi_range(3, 12)])
		var kept := SpellLine.tidied(marks)
		var line := SpellLine.read(kept)
		if not line.idle.is_empty() or line.says() == "" or kept.size() > SpellLine.MOST_PLACES:
			long_wrong.append(" ".join(marks))
	check(long_wrong.is_empty(), "3,000 long lines at random tidy up and read well %s" % [long_wrong.slice(0, 5)])


func _marks(words: String) -> Array[String]:
	var marks: Array[String] = []
	marks.assign(words.split(" ", false))
	return marks


func _line(words: String) -> SpellLine:
	return SpellLine.read(_marks(words))


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		print("   FAILED  %s" % what)

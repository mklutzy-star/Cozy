extends SceneTree
## Checks elements.json, and says which lines are on the fallback.
##     godot --headless --path . -s res://reactions/check_reactions.gd -- elements.json burn wet push ...
## Behind the file come the blocks that the game has. Without any it takes the first seven.

## In these blocks `what` is what they make. In the others it is what they look for.
const MAKES: Array[String] = ["cloud", "grow", "turn", "cover", "put", "throw", "stick"]

var _checks := 0
var _wrong := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var have: Array[String] = ["burn", "wet", "push", "freeze", "strike", "grow", "raise"]
	if args.size() > 1:
		have.assign(args.slice(1))
	var every: Array[String] = []
	every.assign((data.blocks as Dictionary).keys())
	Reactions.take(data)

	var elements: Array = (data.elements as Dictionary).keys()
	for a: String in elements:
		for b: String in elements:
			if a < b:
				var both: Array = (data.mixes as Dictionary).values().filter(func(mix: Dictionary) -> bool: return a in [mix.a, mix.b] and b in [mix.a, mix.b])
				_is(both.size() == 1, "%s and %s have %d mixes" % [a, b, both.size()])
	for block in have:
		_is(block in every, "no line knows the block " + block)
	for mix: String in data.mixes:
		_read(mix, data.mixes[mix] as Dictionary, data)
	for left: String in data.leftovers:
		_is(data.leftovers[left].acts_as in elements, left + " acts as nothing")
		_read(left, {"acts": data.leftovers[left].itself, "leaves": left}, data)
		for element: String in elements:
			_is((data.leftovers[left].meets as Dictionary).has(element), "%s has no line of its own for %s" % [left, element])
			_read(left + " and " + element, data.leftovers[left].meets.get(element, {"acts": []}) as Dictionary, data)

	# With every block there is no fallback, and without any there is nothing else.
	Reactions.can = every
	_is(_count(data, "own") == 16 * elements.size(), "with every block some lines are still on the fallback")
	Reactions.can = []
	_is(_count(data, "alone") == 16 * elements.size(), "without a block something else than the element alone happens")

	# An eighth element, with nothing but its seven mixes, works on all that is left behind.
	var more := data.duplicate(true)
	more.elements["eighth"] = {}
	for element: String in elements:
		more.mixes["eighth and " + element] = {"a": "eighth", "b": element, "acts": [{"do": "wet"}], "plays": [], "leaves": "water"}
	Reactions.take(more)
	Reactions.can = every
	for left: String in more.leftovers:
		_is(Reactions.line(left, "eighth").from == "mix", "an eighth element does nothing to " + left)

	Reactions.take(data)
	# Tags. What an act looks for, and what it leaves alone.
	for its: Array in [
		[{"do": "burn"}, "wood iron", true], [{"do": "burn"}, "iron", false], [{"do": "burn", "what": "plants"}, "wood", false],
		[{"do": "open", "what": "letters"}, "paper opens", true], [{"do": "open", "what": "letters"}, "paper", false],
		[{"do": "open", "what": "doors"}, "wood iron opens", true], [{"do": "open", "what": "this"}, "stone", true],
		[{"do": "break", "what": ["glass", "slates"]}, "stone cracked", true], [{"do": "break", "what": ["glass", "slates"]}, "stone", false],
		[{"do": "strike", "to": "all iron"}, "brass", true], [{"do": "lift", "what": "iron", "high": 1}, "brass", false],
		[{"do": "grow", "what": "beanstalk", "where": "soil"}, "stone", false], [{"do": "wet"}, "cloth", true],
	]:
		_is(Reactions.takes(its[0] as Dictionary, (its[1] as String).split(" ")) == its[2], "%s with %s is not %s" % its)
	_is(Reactions.tags("lava") == ["stone", "hot"], "lava is not hot stone")

	Reactions.can = have
	var ready: Array = (data.mixes as Dictionary).keys().filter(func(mix: String) -> bool: return Reactions.line(data.mixes[mix].a as String, data.mixes[mix].b as String).from == "mix")
	print("With %s:" % ", ".join(have))
	print("  %d of 21 mixes work: %s" % [ready.size(), ", ".join(ready)])
	print("  %d of 112 reactions have their own line, %d use the mix, %d are the element alone" % [_count(data, "own"), _count(data, "mix"), _count(data, "alone")])
	for left: String in data.leftovers:
		var back := elements.filter(func(element: String) -> bool: return Reactions.line(left, element).from != "own")
		if not back.is_empty():
			print("  on the fallback, %s: %s" % [left, ", ".join(back.map(func(element: String) -> String: return "%s (%s)" % [data.leftovers[left].meets[element].name, Reactions.line(left, element).name]))])
	print("%d checks, %d wrong" % [_checks, _wrong])
	quit(1 if _wrong else 0)


## Only blocks, words and names that there are.
func _read(whose: String, rule: Dictionary, data: Dictionary) -> void:
	_is(rule.leaves == "nothing" or not Reactions.tags(rule.leaves as String).is_empty(), "%s: %s has no tags" % [whose, rule.leaves])
	for act: Dictionary in rule.acts:
		_is((data.blocks as Dictionary).has(act.do), "%s: there is no block %s" % [whose, act.do])
		for key: String in act:
			_is(key in ["do", "after", "every", "when", "stays"] or key in data.blocks.get(act.do, []), "%s: %s does not take %s" % [whose, act.do, key])
		for key: String in ["what", "into"]:
			if key == "into" or act.do in MAKES:
				for made: String in (act.get(key, []) as Array if act.get(key, []) is Array else [act[key]]):
					_is(made == "nothing" or not Reactions.tags(made).is_empty(), "%s: %s has no tags" % [whose, made])
		if act.has("then"):
			_is((data.elements as Dictionary).has(act.then) or (data.mixes as Dictionary).has(act.then), "%s: nothing is called %s" % [whose, act.then])


func _count(data: Dictionary, from: String) -> int:
	var n := 0
	for left: String in data.leftovers:
		for element: String in data.elements:
			n += 1 if Reactions.line(left, element).from == from else 0
	return n


func _is(right: bool, otherwise: String) -> void:
	_checks += 1
	if not right:
		_wrong += 1
		print("WRONG: ", otherwise)

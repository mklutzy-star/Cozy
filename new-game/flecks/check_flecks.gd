extends SceneTree
## Plays every effect once and checks that it is sound. Needs no screen:
##     godot --headless --path . -s res://flecks/check_flecks.gd -- path/to/elements.json
## With elements.json it also checks that everything in there plays something that exists.

const WORDS := ["many", "shape", "reach", "low", "tall", "hollow", "flat", "jets", "rays", "above", "tapers", "long", "way", "speed", "cone", "lift", "pinch", "drag", "falls", "springs", "life", "at", "over", "even", "front", "wide", "tones", "tone", "darkens", "outer", "quick", "picture", "curl", "whirl", "winds", "widens", "bands", "tail", "gap", "tail_darkens", "rim", "wears", "goes_on", "lies", "solid", "twin", "groups", "bolt", "crawl", "spikes", "grows", "field", "comets", "arc"]
const SHAPES := ["ball", "disc", "ring", "jets", "rays", "line", "arc", "wall", "comets"]
const WAYS := ["up", "out", "aside", "ahead", "down", "in", "any"]
const BETWEEN := ["bolt", "points to", "vine"]

var _checks := 0
var _wrong := 0


func _initialize() -> void:
	await process_frame
	var began := Time.get_ticks_usec()
	var most := 0
	var all_squares := 0
	for what in FleckRecipes.names():
		for layer: Dictionary in FleckRecipes.of(what):
			_check(FleckRecipes.TONES.has(layer.tones), "%s has tones that nobody knows: %s" % [what, layer.tones])
			for picture: String in layer.picture if layer.get("picture") is Array else [layer.get("picture", "")]:
				_check(picture in ["", "lit"] or FleckRecipes.DRAWN.has(picture), "%s has a picture that nobody has drawn: %s" % [what, picture])
			for word: String in layer:
				_check(word in WORDS, "%s has a word that means nothing: %s" % [what, word])
			_check(layer.get("shape", "ball") in SHAPES, "%s has a shape that nobody knows: %s" % [what, layer.get("shape", "")])
			_check(layer.get("way", "up") in WAYS, "%s goes a way that nobody knows: %s" % [what, layer.get("way", "")])
		var parts := Flecks._squares_of(what, 1.0)
		var squares := 0
		for part: Array in parts:
			squares += (part[0] as MultiMesh).instance_count
		_check(squares > 0, what + " has squares")
		_check(squares <= 1500, "%s has too many squares: %d" % [what, squares])
		_check(parts.size() <= 2, what + " takes at most two draws")
		var in_the_air := FleckRecipes.of(what + ", in the air")
		_check(not in_the_air.any(func(layer: Dictionary) -> bool: return layer.has("lies") or layer.has("spikes")), what + " lays nothing on the ground when it is in the air")
		most = maxi(most, squares)
		all_squares += squares
	_check(FleckRecipes.ROWS.size() == FleckRecipes.TONES.size(), "every tone has its row")
	var made := (Time.get_ticks_usec() - began) / 1000.0
	var live: Dictionary[String, Flecks] = {}
	began = Time.get_ticks_usec()
	for what in FleckRecipes.names():
		var one := Flecks.between(what, Vector3.ZERO, Vector3(0, 0, 3)) if what in BETWEEN else Flecks.burst(what, Vector3.ZERO)
		root.add_child(one)
		live[what] = one
	var started := (Time.get_ticks_usec() - began) / 1000.0 / live.size()
	for what in live:
		var one := live[what]
		_check(FleckRecipes.goes_on(what) == (one.lasts == INF), what + " knows whether it goes on")
		_check(one.lasts == INF or one.lasts < 4.5, "%s is over soon: %.1f s" % [what, one.lasts])
	for n in 60:
		Flecks.tick(1.0 / 12.0)
		await process_frame
	for what in live:
		_check(is_instance_valid(live[what]) == FleckRecipes.goes_on(what), what + " is gone if it is over, and there if it goes on")
	for what in live:
		if is_instance_valid(live[what]):
			live[what].finish()
	for n in 60:
		Flecks.tick(1.0 / 12.0)
		await process_frame
	for what in live:
		_check(not is_instance_valid(live[what]), what + " goes when it is told to finish")
	for path in OS.get_cmdline_user_args():
		_check_plays(JSON.parse_string(FileAccess.get_file_as_string(path)))
	print("%d effects, %d squares in all, at most %d in one. Making them all took %.0f ms, starting one %.2f ms." % [live.size(), all_squares, most, made, started])
	print("%d checks, %d wrong" % [_checks, _wrong])
	quit(1 if _wrong else 0)


func _check_plays(data: Dictionary) -> void:
	var all: Array[Dictionary] = []
	all.assign(data.mixes.values())
	for left: Dictionary in data.leftovers.values():
		all.append_array(left.meets.values())
	for one in all:
		_check(not one.plays.is_empty(), "it plays something: " + str(one))
		for play: Dictionary in one.plays:
			if play.has("cover"):
				_check(FleckRecipes.TONES.has(play.cover), "tones that nobody knows: " + str(play))
				continue
			var layers := FleckRecipes.of(play.effect)
			_check(not layers.is_empty(), "an effect that nobody knows: " + str(play))
			_check(layers.all(func(layer: Dictionary) -> bool: return FleckRecipes.TONES.has(layer.tones)), "tones that nobody knows: " + str(play))
			_check(layers[0].has("bolt") == (play.effect.get_slice(", ", 0) in BETWEEN), "only what joins two places is a bolt: " + str(play))
			for swap: String in play.effect.split(", ").slice(1):
				var plain := FleckRecipes.of(play.effect.get_slice(", ", 0))
				_check(plain.any(func(layer: Dictionary) -> bool: return layer.tones == swap.get_slice(" as ", 0)), "it has nothing of that to change: " + str(play))


func _check(is_so: bool, what: String) -> void:
	_checks += 1
	if not is_so:
		_wrong += 1
		print("WRONG: ", what)

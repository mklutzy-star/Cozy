extends SceneTree
## Checks the mixing rules on every mix there is, with every symbol, and then on many
## pages filled at random. Run with: godot --headless --path . -s tests/test_mixes.gd

var _bad := 0
var _checks := 0
var _used := {}


func _initialize() -> void:
	var mixes: Array[Ball] = []
	for bits in range(1, 256):
		var those := []
		for n in 8:
			if bits >> n & 1:
				those.append(Ball.ELEMENTS[n])
		mixes.append(Ball.of(those))
	for apart: bool in [false, true]:
		for ball in mixes:
			ball.apart = apart
		_every_element_counts(mixes)
		_no_two_alike(mixes)
		_nothing_clashes(mixes)
		_bodies(mixes)
		_symbols_on(mixes)
	for id: String in Ball.DOES:
		check(_used.has(id), id + " never happens")
	for symbol: String in Ball.WITH:
		for id: String in Ball.WITH[symbol]:
			check(_used.has(symbol + "/" + id), "%s with %s never happens" % [id, symbol])
			check(Ball.WITH[symbol][id].says.length() <= 60 and Ball.WITH[symbol][id].says.ends_with("."), "too long: " + Ball.WITH[symbol][id].says)
	for ball in mixes:
		ball.apart = false
	_joining(mixes)
	_reactions(mixes)
	_with_every_symbol(mixes)
	_random_pages(30000)
	_named_pages()
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		if _bad < 40:
			print("FAILED  ", what)


## Leave any element out and the ball does something else. None of them is ever drowned out.
func _every_element_counts(mixes: Array[Ball]) -> void:
	for ball in mixes:
		var does := ball.does()
		check(not does.is_empty(), ball.key() + " does nothing")
		for element in ball.parts:
			check(does.any(func(id: String) -> bool: return Ball.DOES[id].needs.has(element)), "%s: %s does nothing in it" % [ball.key(), element])
			if ball.kinds() > 1:
				var without := Ball.of(ball.parts.keys().filter(func(e: String) -> bool: return e != element))
				without.apart = ball.apart
				check(without.does() != does, "%s is the same without %s" % [ball.key(), element])


func _no_two_alike(mixes: Array[Ball]) -> void:
	var seen := {}
	for ball in mixes:
		var does := " ".join(ball.does())
		check(not seen.has(does), "%s does the same as %s" % [ball.key(), seen.get(does, "")])
		seen[does] = ball.key()
	print("%d mixes, %d different sets of effects" % [mixes.size(), seen.size()])


func _nothing_clashes(mixes: Array[Ball]) -> void:
	var clash := [["burn", "soak"], ["burn", "chill"], ["burn", "rain"], ["burn", "steam"], ["burn", "warm"], ["burn", "mud"], ["burn", "spring"], ["chill", "warm"], ["chill", "soak"], ["steam", "soak"], ["shine", "hide"], ["hide", "memory"], ["pocket", "window"], ["mud", "dust"], ["molten", "mud"], ["black_fire", "flare"], ["night_flowers", "open_flowers"], ["field", "door"], ["kept_fire", "boiler"], ["unseen", "pocket"], ["unseen", "hide"], ["still", "pocket"], ["air", "boiler"], ["window", "secret"]]
	for ball in mixes:
		for pair: Array in clash:
			check(not (ball.can(pair[0]) and ball.can(pair[1])), "%s: %s with %s" % [ball.key(), pair[0], pair[1]])
		for id in ball.does():
			_used[id] = _used.get(id, 0) + 1


## Laser, bolt, homing, area, strength and orbit each make something of every mix, and
## never two things that can't both be so.
func _symbols_on(mixes: Array[Ball]) -> void:
	var clash := [
		["laser", "flame_line", "steam_jet"], ["laser", "flame_line", "ice_slide"], ["laser", "jet", "bridge"], ["laser", "bridge", "sandblast"], ["laser", "bridge", "plaster"], ["laser", "sunbeam", "path_of_night"], ["laser", "bar", "through"],
		["bolt", "peg", "pierce"], ["bolt", "burn_inside", "soak_through"], ["bolt", "mark", "pin_shadow"], ["bolt", "pin", "holes"], ["bolt", "split", "burst"], ["bolt", "plug", "peg"],
		["area", "light_all", "lights_out"], ["area", "burn_black", "light_all"], ["area", "burn_black", "lights_out"], ["area", "light_all", "douse_all"], ["area", "show_all", "lights_out"], ["area", "dry_all", "freeze_all"], ["area", "keep_out", "take_all"],
		["strength", "melt_iron", "hard_ice"], ["strength", "read_through", "pitch_black"], ["strength", "unbroken", "wide_door"],
		["orbit", "lamplighter", "black_lamps"], ["orbit", "lamplighter", "fire_guard"], ["orbit", "keep_dry", "ice_walk"], ["orbit", "no_prints", "print_trail"], ["orbit", "moon", "in_shadow"], ["orbit", "shields", "ring_of_doors"],
	]
	for ball in mixes:
		for symbol: String in Ball.WITH:
			var makes := ball.with(symbol)
			check(not makes.is_empty(), "%s does nothing with %s" % [ball.key(), symbol])
			for id in makes:
				_used[symbol + "/" + id] = true
		check(ball.with("homing").size() == ball.kinds(), ball.key() + " doesn't look for everything in it")
		for three: Array in clash:
			var makes := ball.with(three[0])
			check(not (makes.has(three[1]) and makes.has(three[2])), "%s with %s: %s and %s" % [ball.key(), three[0], three[1], three[2]])
		check(ball.strength("land", 0, 2.0) == 2.0 * ball.strength("land"), "strength")


func _bodies(mixes: Array[Ball]) -> void:
	for ball in mixes:
		check(ball.mass() > 0.0 and ball.mass() < 200.0, ball.key() + " mass %f" % ball.mass())
		check(ball.falls() >= -0.1 and ball.falls() <= 1.0, ball.key() + " falls %f" % ball.falls())
		var before := 0.0
		for size in range(-2, 6):
			var r := ball.radius(size)
			check(r >= before and r <= 4.0, "%s size %d is %f" % [ball.key(), size, r])
			before = r
		check(ball.radius(-1) <= 0.07, ball.key() + " doesn't fit a keyhole")
		check(ball.radius(1) >= 1.0, ball.key() + " can't be walked into")
		check(ball.lives(false, 0) >= Ball.LIVES and ball.lives(true, 0) >= Ball.STAYS, ball.key() + " lives")
		for id in ball.does():
			check(ball.strength(id) > 0.0 and ball.strength(id, 3) >= ball.strength(id), "%s %s strength" % [ball.key(), id])
		check(not ball.has("space") or ball.is_solid() != ball.apart, ball.key() + " a door is open and a field is shut")


## Two that meet are the same as both on one page, whichever way round.
func _joining(mixes: Array[Ball]) -> void:
	for a in mixes:
		for b: Ball in [mixes[0], mixes[1], mixes[3], mixes[63], mixes[254]]:
			var ab := a.join(b)
			check(ab.does() == b.join(a).does() and ab.count() == a.count() + b.count(), a.key() + " with " + b.key())


## What two spells make of each other when they meet: the same whichever came first, never
## something that one of them did already, and there is a burst for all of it.
func _reactions(mixes: Array[Ball]) -> void:
	var first := {}
	for apart: bool in [false, true]:
		for was in mixes:
			was.apart = apart
			for came in mixes:
				var made := was.makes_with(came)
				var both := was.join(came)
				check(made.all(func(id: String) -> bool: return both.can(id) and not was.can(id) and not came.can(id)), "%s and %s: something in %s is not new" % [was.key(), came.key(), made])
				check(not made.is_empty() or both.does().all(func(id: String) -> bool: return was.can(id) or came.can(id) or Ball.DOES[id].has("waits")), "%s and %s make something that is left out" % [was.key(), came.key()])
				if not apart:
					var back := came.makes_with(was)
					check(made == back, "%s and %s make %s one way round and %s the other" % [was.key(), came.key(), made, back])
				if made:
					first[made[0]] = true
			was.apart = false
	var steam: Array[String] = ["steam", "warm"]
	var rain: Array[String] = ["rain", "warm"]
	check(Ball.of(["fire"]).makes_with(Ball.of(["water"])) == steam, "fire and water make steam")
	check(Ball.of(["water", "wind"]).makes_with(Ball.of(["fire"])) == rain, "fire on ice makes warm rain")
	check(Ball.of(["water"]).makes_with(Ball.of(["water"])).is_empty(), "water and water make nothing new")
	for id: String in LookReaction.SHOWN_AS:
		check(Ball.DOES.has(id), "there is a burst for %s, which nothing does" % id)
	for id: String in first:
		# Only what space does is shown as a ripple in the air.
		check(LookReaction.SHOWN_AS.has(id) or Ball.DOES[id].needs.has("space"), "there is no burst for %s" % id)


func _spot(degrees: float, out: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees))) * out


func _with_every_symbol(mixes: Array[Ball]) -> void:
	for ball in mixes:
		for symbol in PagePlan.SYMBOLS:
			for out: float in [0.75, 1.3]:
				for side: float in [0.0, 90.0, 180.0, 270.0]:
					var page: Array[Dictionary] = []
					for element in ball.parts:
						page.append({id = element, at = Vector2.ZERO})
					page.append({id = symbol, at = _spot(side, out)})
					var plan := PagePlan.read(page)
					var orders := plan.first if out < 1.0 else plan.later
					check(not orders.is_empty() and (plan.later if out < 1.0 else plan.first).is_empty(), "%s in the wrong band" % symbol)
					check(plan.ball.key() == ball.key(), "elements lost")
					_sound(plan)


## Whatever is on the page, it comes to something the game can make.
func _sound(plan: PagePlan) -> void:
	for band: PagePlan.Orders in [plan.first, plan.later]:
		var size := plan.first.size if band == plan.first else plan.size_after()
		var groups := PagePlan.groups(band)
		var laid := plan.places(band, size, groups)
		var shots := groups / maxi(band.circles(), 1)
		check(laid.spots.size() * shots <= PagePlan.MOST_BALLS, "%d balls" % (laid.spots.size() * shots))
		check(laid.spots.size() >= 1 and (not band.orbits or laid.turns.size() == laid.spots.size()), "turns")
		for seconds: float in laid.turns:
			check(seconds >= PagePlan.TURN and seconds < 300.0, "a turn takes %f s" % seconds)
		check(laid.radius > 0.0 and laid.radius < 40.0 and is_finite(laid.radius), "radius %f" % laid.radius)
		for spot: Vector3 in laid.spots:
			check(spot.is_finite() and spot.y >= 0.0, "spot")
		check(PagePlan.reach(band) >= 0.0 and PagePlan.reach(band) < 40.0, "reach")
		for ways: Dictionary[int, int] in [band.pushes, band.zaps, band.bolts, band.lasers, band.orbits]:
			for way in ways:
				check(way >= 0 and way < 8 and ways[way] > 0, "way %d" % way)
	var words := plan.words()
	var lines := plan.lines()
	check(lines.size() >= 1 and lines.size() <= 4, "%d lines" % lines.size())
	check(plan.power() >= 1.0 and plan.power(true) >= plan.power(), "power")
	check(words.ends_with(".") and not words.contains("  ") and not words.contains("..") and not words.contains(", and then and") and not words.contains("%") and not words.contains(" ,"), words)


func _random_pages(many: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var longest := ""
	var most := 0
	for n in many:
		var page: Array[Dictionary] = []
		for k in dice.randi_range(1, PagePlan.MOST_ELEMENTS):
			page.append({id = Ball.ELEMENTS[dice.randi_range(0, 7)], at = Vector2.ZERO})
		for k in dice.randi_range(0, PagePlan.MOST_SYMBOLS):
			page.append({id = PagePlan.SYMBOLS[dice.randi_range(0, PagePlan.SYMBOLS.size() - 1)], at = _spot(dice.randf() * 360.0, dice.randf_range(0.7, 1.6))})
		var plan := PagePlan.read(page)
		_sound(plan)
		page.shuffle()
		check(PagePlan.read(page).words() == plan.words(), "order matters: " + plan.words())
		if plan.words().length() > longest.length():
			longest = plan.words()
		var groups := PagePlan.groups(plan.first)
		most = maxi(most, plan.places(plan.first, plan.first.size, groups).spots.size() * groups / maxi(plan.first.circles(), 1))
	print("most balls %d, longest: %s" % [most, longest])


## Pages that people will think of first, to read by eye.
func _named_pages() -> void:
	var pages := {
		"fire alone": [["fire"], []],
		"fire thrown": [["fire"], [["push", 0, 0.75]]],
		"earth wall": [["earth"], [["spread", 90, 0.75], ["raise", 0, 0.75], ["stasis", 180, 0.75]]],
		"locked room": [["space"], [["small", 270, 0.75], ["push", 0, 0.75], ["push", 180, 0.75], ["enlarge", -20, 1.3], ["stasis", 20, 1.3]]],
		"four ways": [["wind", "light"], [["push", 0, 0.75], ["push", 90, 0.75], ["push", 180, 0.75], ["push", 270, 0.75]]],
		"water that spreads where it lands": [["water", "water"], [["push", 3, 0.75], ["push", -5, 0.75], ["spread", 90, 1.3], ["spread", 0, 1.3]]],
		"tower to the roof": [["earth", "nature"], [["enlarge", 0, 0.8], ["raise", 0, 0.7]]],
		"bubble under the sea": [["space", "wind"], [["enlarge", 0, 0.75]]],
		"shield": [["space"], [["spread", 90, 0.75], ["raise", 0, 0.75], ["stasis", 180, 0.75]]],
		"flying carpet": [["space", "earth"], [["spread", 45, 0.75], ["linger", 90, 0.75]]],
		"black hole": [["space", "dark"], [["push", 0, 0.75], ["pull", 0, 1.3], ["stasis", 90, 1.3]]],
		"zap": [["water", "wind"], [["zap", 45, 0.75]]],
		"beam of light": [["light"], [["laser", 0, 0.75]]],
		"stone bridge": [["earth"], [["laser", 0, 0.75], ["stasis", 90, 0.75]]],
		"lighthouse": [["light"], [["stasis", 180, 0.75], ["orbit", 0, 0.75], ["laser", 0, 0.75], ["linger", 90, 0.75]]],
		"three fire arrows": [["fire"], [["bolt", 0, 0.75], ["bolt", 5, 0.75], ["bolt", -5, 0.75]]],
		"arrow that marks": [["light"], [["bolt", 0, 0.75], ["linger", 90, 1.3]]],
		"clue hound": [["light"], [["homing", 0, 0.75]]],
		"fire looks for lamps": [["fire"], [["small", 0, 0.75], ["push", 0, 0.75], ["homing", 90, 0.75], ["homing", 120, 0.75], ["homing", 180, 0.75]]],
		"four shields": [["space"], [["orbit", 0, 0.75], ["orbit", 90, 0.75], ["orbit", 180, 0.75], ["orbit", 270, 0.75]]],
		"planets": [Ball.ELEMENTS.duplicate(), [["orbit", 0, 0.75], ["orbit", 0, 0.8], ["orbit", 0, 0.85]]],
		"guards": [["space"], [["orbit", 0, 0.75], ["homing", 90, 0.75]]],
		"sling": [["earth"], [["orbit", 90, 0.75], ["push", 0, 0.75]]],
		"every lamp in the room": [["fire"], [["push", 0, 0.75], ["area", 0, 1.3]]],
		"strong light": [["light"], [["strength", 0, 0.75], ["small", 180, 0.75]]],
		"turning wall of fire": [["fire"], [["orbit", 0, 0.75], ["orbit", 180, 0.75], ["spread", 90, 0.75], ["raise", 270, 0.75]]],
		"everything": [Ball.ELEMENTS.duplicate(), [["stasis", 0, 0.75], ["linger", 90, 0.75]]],
	}
	for name: String in pages:
		var page: Array[Dictionary] = []
		for element: String in pages[name][0]:
			page.append({id = element, at = Vector2.ZERO})
		for s: Array in pages[name][1]:
			page.append({id = s[0], at = _spot(s[1], s[2])})
		var plan := PagePlan.read(page)
		var laid := plan.places(plan.first, plan.first.size, PagePlan.groups(plan.first))
		print("\n", name, ": ", plan.words())
		print("   ", " ".join(plan.lines()))
		if name == "locked room":
			check(plan.ball.radius(plan.first.size) <= 0.07 and plan.ball.radius(plan.size_after()) >= 1.0, "locked room")
		print("   %d balls, radius %.2f m, %.1f kg, falls %.2f, lives %.0f s, solid %s" % [laid.spots.size() * PagePlan.groups(plan.first) / maxi(plan.first.circles(), 1), laid.radius, plan.ball.mass(), plan.ball.falls(), plan.ball.lives(plan.first.stays or plan.later.stays, plan.first.linger), plan.ball.is_solid()])

class_name LineCast
extends Node3D
## One casting of a line: how it goes, and then its elements. They gather in the hand one
## beat apart, join there, and leave as one (Jullien, 23 December 2026: "Joined them").
## Where that lands, the steps of the line happen, one quickly after the other. What each
## does is in Acts, what one element does on the detective is in OnSelf, and the numbers of
## each element are on its card (Cards).

## Seconds that an element gathers in the hand, and how long before they leave the arms go
## forward.
const GATHERS := 0.34
const THRUSTS := 0.08
## Those that are in the hand already are shown this much smaller while the next one comes.
const WAITS_AS := 0.6
## Seconds from one step of a line to the next where it lands.
const STEP_EVERY := 0.28
## Seconds from one element to the next, if they make nothing there and each works alone.
const ALONE_EVERY := 0.14
## How far over a place its bolt comes from, when lightning rode on another element.
const FROM_ABOVE := 4.5
## Where the right hand is when it has thrust: to the right, up and ahead of the feet.
const LEAVES_AT := Vector3(0.15, 0.98, 0.64)
## Thrown wider, two more go off to either side, this many radians apart.
const FAN_TURN := 0.26
## While Touch is held, the line lands again this often, in seconds.
const HELD_EVERY := 0.5
## On yourself and wider, the hit at the feet is this many times as big.
const WIDER_ON_SELF := 1.5
## Metres between two that land side by side.
const BESIDE := 0.3
## How the right arm winds up and lets go for each how, as stances of DetectiveModel. The
## left hand holds the book.
const GESTURES := {"touch": ["wound", "halt"], "throw": ["wound", "thrust"], "self": ["low", "raise"]}
## What a mix can leave that goes on to meet what was there before it: it lies there, or
## burns. A cloud hangs over it and does its own thing, and a plant or a stone stands.
const GOES_ON_TO_MEET: Array[String] = ["fire", "water", "lava", "ice sheet", "snow", "live water"]

var line: SpellLine
var player: Player
var hud: Hud
## Where what it makes goes. It has to stand at the middle of the world.
var world: Node
## Where it goes, from `look`.
var target: Dictionary
## True while Cast is still held.
var held := false
## How the arms are held now, for Hands. "" once nothing more leaves the hand.
var stance := ""
var in_hand := true
## The drawing on the page in their hand, which burns off as the line is cast.
var ink: ShaderMaterial

var _clocks: Dictionary[String, LastingSpell] = {}
var _gathering: Array[Flecks] = []
var _last_at := Vector3.INF


# --- Where it would go ----------------------------------------------------------------------

## Where a line would go from here: {at, lands, label, color, things, reach}. `lands` has
## one entry for each that leaves the hand at once: {hit, points, to}. A hit is
## {position, normal, collider}, {position, water} on open water, or only {position} in
## the air. On a cloud it is the place under that, and `up` where it goes in.
static func look(its_line: SpellLine, caster: Player, aim: Aim) -> Dictionary:
	var lands: Array[Dictionary] = []
	match its_line.how:
		"self":
			var feet := caster.global_position
			lands.append({hit = _or_water(_under(feet + Vector3.UP * 0.5, 1.6, feet)), points = PackedVector3Array(), to = feet})
		"touch":
			var hit := _touched(its_line, aim)
			lands.append({hit = hit, points = PackedVector3Array(), to = hit.position})
		"throw":
			var from := muzzle(caster)
			var to := _thrown_to(its_line, caster, aim)
			var turns: Array[float] = [0.0]
			# One to the left, one to the right, and so on outwards.
			for n in range(1, its_line.goes().get("fan", 1) as int):
				turns.append(FAN_TURN * ceilf(n / 2.0) * (1.0 if n % 2 else -1.0))
			for turn in turns:
				var there := to
				if turn != 0.0:
					there = from + (to - from).rotated(Vector3.UP, turn)
					var under := Matter.current.ray(there + Vector3.UP * 4.0, there + Vector3.DOWN * 8.0, Matter.GROUND | Matter.BIG)
					if under:
						there = _or_water(under).position
				lands.append(_way(its_line.flies(), from, there, its_line, caster, aim.cloud if turn == 0.0 else null))
	var middle: Dictionary = lands[0].hit
	var reach := its_line.steps[0].reach()
	var things: Array[Thing] = []
	if middle.has("collider"):
		things = Acts.Spot.new().put(middle).things(reach if not middle.collider is Thing or reach > 0.6 else 0.0)
	return {at = middle.position, lands = lands, label = its_line.title(), color = color_of(its_line), things = things, reach = reach}


## The colour of all its elements together.
static func color_of(its_line: SpellLine) -> Color:
	var sum := Color(0, 0, 0)
	for beat in its_line.beats:
		sum += LineMarks.color(beat.element)
	var most := maxf(maxf(sum.r, sum.g), maxf(sum.b, 0.001))
	return Color(sum.r / most, sum.g / most, sum.b / most) if its_line.beats.size() > 1 else LineMarks.color(its_line.beats[0].element)


## Where what is thrown leaves the detective: just before the hand that has pushed it off.
static func muzzle(caster: Player) -> Vector3:
	var ahead := caster.facing()
	return caster.global_position + Vector3.UP * LEAVES_AT.y + ahead * LEAVES_AT.z + ahead.cross(Vector3.UP) * LEAVES_AT.x


## What is under a place, up to so far down. In the air it is only {position}.
static func _under(from: Vector3, deep: float, in_the_air: Vector3) -> Dictionary:
	var hit := Matter.current.ray(from, from + Vector3.DOWN * deep, Matter.GROUND | Matter.BIG)
	return hit if hit else {position = in_the_air}


## That, or the top of open water if it lies under that.
static func _or_water(hit: Dictionary) -> Dictionary:
	var top := Matter.current.water_top(hit.position)
	return {position = Vector3(hit.position.x, top, hit.position.z), water = true} if hit.position.y < top - 0.05 else hit


## What Touch reaches: the thing under the crosshair, or the wall, ground or water there. If
## that is too far off, it is as far as the arm reaches that way.
static func _touched(its_line: SpellLine, aim: Aim) -> Dictionary:
	var far := its_line.reach()
	var seen := aim.pick(far + 0.3, func(_thing: Thing) -> bool: return true)
	if seen:
		return {position = seen.middle(), normal = Vector3.UP, collider = seen}
	var chest := aim.feet + Vector3.UP * 1.2
	if aim.cloud and chest.distance_to(aim.cloud_at) <= far + 0.4:
		return aim.cloud.met_at(aim.cloud_at)
	var wet := aim.on_water()
	if wet.is_finite() and chest.distance_to(wet) <= far + 0.4:
		return {position = wet, water = true}
	if aim.hit and chest.distance_to(aim.hit.position) <= far + 0.4:
		return _or_water(aim.hit)
	var out := chest + aim.way * far
	var wall := Matter.current.ray(chest, out, Matter.GROUND | Matter.BIG)
	return _or_water(wall if wall else _under(out, 4.0, out))


## Where a throw is aimed: under the crosshair, or as far that way as it flies.
static func _thrown_to(its_line: SpellLine, caster: Player, aim: Aim) -> Vector3:
	var far := its_line.reach()
	if aim.cloud and aim.away(aim.cloud_at) <= far:
		return Vector3(aim.cloud.global_position.x, aim.cloud_at.y, aim.cloud.global_position.z)
	var wet := aim.on_water()
	if wet.is_finite() and aim.away(wet) <= far:
		return wet
	if aim.hit and aim.away(aim.point) <= far:
		return aim.point
	var level := Vector3(aim.way.x, 0.0, aim.way.z)
	if level.length() < 0.05:
		return aim.feet + caster.facing() * 2.0
	var out := aim.eye + aim.way * ((far + Vector2(aim.eye.x - aim.feet.x, aim.eye.z - aim.feet.z).length()) / level.length())
	var under := Matter.current.ray(out, out + Vector3.DOWN * 60.0, Matter.GROUND | Matter.BIG)
	return _or_water(under).position if under else out


## The way that one element takes to a place, and what it lands on: {hit, points, to, into}.
## `into` is the cloud that it is thrown at, if that is what it is.
static func _way(element: String, from: Vector3, to: Vector3, its_line: SpellLine, caster: Player, into: Cloud) -> Dictionary:
	var past: Array[RID] = [caster.get_rid()]
	if SpellLine.is_at_once(element):
		var hit := _at_once(from, to, past, into)
		return {hit = hit, points = PackedVector3Array([from, hit.get("up", hit.position)]), to = to, into = into}
	var going := Flight.thrown(element, from, to, its_line.goes().has("straight"), its_line.reach(), past)
	going.into = into
	var seen := Flight.foreseen(going)
	return {hit = seen.hit, points = seen.points, to = to, into = into}


## What lightning strikes on its way to a place.
static func _at_once(from: Vector3, to: Vector3, past: Array[RID], into: Cloud) -> Dictionary:
	var hit := Matter.current.ray(from, to if into else to + from.direction_to(to) * 0.3, Flight.SOLID, past)
	if hit:
		return hit
	return into.met_at(to) if into else {position = to}


# --- Casting it -----------------------------------------------------------------------------

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_begin()


func _process(_delta: float) -> void:
	# What gathers stays in the hand, wherever that goes.
	_gathering.assign(_gathering.filter(func(one: Variant) -> bool: return is_instance_valid(one)))
	for one in _gathering:
		one.global_position = _hand()


func _begin() -> void:
	var model := player.model
	hud.say(line.title())
	player.casting = line.how == "throw"
	if line.how != "self":
		_turn_to(target.at)
	model.reads = true
	model.haste = 16.0
	var in_the_hand := GATHERS + (line.beats.size() - 1) * SpellLine.BEAT
	_burn_ink(in_the_hand)
	for n in line.beats.size():
		_gather(n)
	await _wait(in_the_hand - THRUSTS)
	stance = GESTURES[line.how][1]
	model.haste = 26.0
	await _wait(THRUSTS)
	_leave()
	await _wait(0.3)
	if is_held_on():
		await _hold_on()
	in_hand = false
	stance = ""
	if is_instance_valid(player):
		model.haste = 9.0
		model.reads = false
		player.casting = false
	# What it left goes on without the hand.
	await _wait((line.goes().get("again", 1) as float) * SpellLine.AGAIN_EVERY + 8.0)
	queue_free()


## True while Touch goes on for as long as Cast is held.
func is_held_on() -> bool:
	return held and in_hand and line.goes().has("held")


## Cast has been let go.
func let_go() -> void:
	held = false
	if is_instance_valid(player):
		player.gliding = false


## The nth element comes into the hand, and those before it stay there, a little smaller.
func _gather(nth: int) -> void:
	await _wait(nth * SpellLine.BEAT)
	if nth == 0:
		stance = GESTURES[line.how][0]
		player.model.haste = 16.0
	player.model.stir = 0.35
	for n in nth + 1:
		var beat := line.beats[n]
		var gathered := Flecks.burst("gather " + beat.element, _hand(), Acts.BIG[beat.strength()] * (1.0 if n == nth else WAITS_AS))
		world.add_child(gathered)
		_gathering.append(gathered)


## How many times stronger the strongest of its elements is.
func _strongest() -> int:
	var most := 0
	for beat in line.beats:
		most = maxi(most, beat.strength())
	return most


## Everything that has gathered leaves the hand as one.
func _leave() -> void:
	world.add_child(Shapes.flash(_hand(), color_of(line), 1.1 + 0.4 * (line.beats.size() - 1), 3.0, 0.2))
	if line.how != "throw":
		# Touch and Self go where the detective is and looks now, not where they did when
		# Cast was pressed.
		target = look(line, player, Aim.from(player))
	match line.how:
		"self":
			_on_self(_place(target.lands[0].hit, player.facing()))
		"touch":
			_touch()
		"throw":
			for landing: Dictionary in target.lands:
				_throw(muzzle(player), landing)


## It is there at once, and quietly.
func _touch() -> void:
	var hit: Dictionary = target.lands[0].hit
	var spot := _place(hit, _hand().direction_to(hit.position))
	if SpellLine.is_at_once(line.flies()):
		Acts.drawn_to(line.flies(), spot)
	if line.beats.any(func(beat: SpellLine.Beat) -> bool: return SpellLine.is_at_once(beat.element)):
		world.add_child(Flecks.between("bolt", _hand(), spot.seen_at, Acts.BIG[_strongest()]))
	_land(spot)


func _throw(from: Vector3, landing: Dictionary) -> void:
	var past: Array[RID] = [player.get_rid()]
	var to: Vector3 = landing.to
	var into := landing.into as Cloud if is_instance_valid(landing.into) else null
	if SpellLine.is_at_once(line.flies()):
		# Lightning doesn't fly. It is there.
		var spot := _place(_at_once(from, to, past, into), from.direction_to(to) * 40.0)
		Acts.drawn_to(line.flies(), spot)
		world.add_child(Flecks.between("bolt", _hand(), spot.seen_at, Acts.BIG[_strongest()]))
		_landed(spot)
		return
	var flight := Flight.new()
	flight.going = Flight.thrown(line.flies(), from, to, line.goes().has("straight"), line.reach(), past)
	flight.going.into = into
	flight.big = Acts.BIG[_strongest()]
	flight.with = line.rides()
	flight.landed.connect(func(hit: Dictionary, way: Vector3) -> void:
		var spot := _place(hit, way)
		if flight.with.any(SpellLine.is_at_once):
			_bolt_down(spot)
		_landed(spot))
	world.add_child(flight)


func _landed(spot: Acts.Spot) -> void:
	_land(spot)
	if line.goes().has("again"):
		_again(spot, line.goes().again)


## Lightning that rode on another element comes down where that landed.
func _bolt_down(spot: Acts.Spot) -> void:
	var from := spot.at + spot.normal * 0.2
	var roof := Matter.current.ray(from, from + Vector3.UP * FROM_ABOVE, Matter.GROUND)
	world.add_child(Flecks.between("bolt", roof.position if roof else from + Vector3.UP * FROM_ABOVE, spot.at, Acts.BIG[_strongest()]))


## Thrown longer, it stays where it landed and goes off again, so many times in all.
func _again(spot: Acts.Spot, times: int) -> void:
	var clock := spot.after(times * SpellLine.AGAIN_EVERY, line.flies())
	for n in times - 1:
		await _wait(SpellLine.AGAIN_EVERY - GATHERS)
		# Whoever taps its dial ends it.
		if not is_instance_valid(clock):
			return
		for beat in line.beats:
			world.add_child(Flecks.burst("gather " + beat.element, spot.at + spot.normal * 0.35, Acts.BIG[beat.strength()] * (1.0 if beat == line.beats[-1] else WAITS_AS)))
		await _wait(GATHERS)
		# Whatever has come to be there since is what it lands on now.
		var now := spot.again()
		if line.rides().any(SpellLine.is_at_once):
			_bolt_down(now)
		_land(now)


## While Cast is held the line lands again and again, wherever the detective looks.
func _hold_on() -> void:
	while held and is_instance_valid(player) and not player.busy:
		stance = GESTURES.touch[1]
		target = look(line, player, Aim.from(player))
		var hit: Dictionary = target.lands[0].hit
		var is_new: bool = _last_at.distance_to(hit.position) > maxf(line.steps[0].across() * 0.8, 0.8)
		if is_new or line.beats.size() == 1 and not Cards.of(line.beats[0].element).has("once_a_place"):
			_touch()
		await _wait(HELD_EVERY)


# --- Where it lands -------------------------------------------------------------------------

## The steps of the line happen here, one after the other: quickly enough to be one thing,
## and far enough apart to see each.
func _land(spot: Acts.Spot) -> void:
	_last_at = spot.at
	for n in line.steps.size():
		if n > 0:
			await _wait(STEP_EVERY)
			spot = spot.again()
		for place in _side_by_side(spot, line.steps[n]):
			_do(n, place)


## The place where a step happens. If there is more than one of it, they are in a row across
## the way that the spell went.
func _side_by_side(spot: Acts.Spot, step: SpellLine.Step) -> Array[Acts.Spot]:
	var places: Array[Acts.Spot] = []
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	var aside := (way if way.length() > 0.1 else player.facing()).cross(Vector3.UP).normalized()
	for n in step.count():
		var off := aside * (n - (step.count() - 1) * 0.5) * (step.across() + BESIDE)
		if off.length() < 0.01:
			places.append(spot)
			continue
		var from := spot.at + off + spot.normal * 1.2
		var hit := Matter.current.ray(from, from - spot.normal * 4.0, Matter.GROUND | Matter.BIG)
		places.append(spot.moved(_or_water(hit if hit else {position = spot.at + off})))
	return places


func _do(nth: int, spot: Acts.Spot) -> void:
	var step := line.steps[nth]
	_take_numbers(step, spot)
	if step.is_alone():
		_do_alone(step.element, spot)
		return
	spot.of.assign(step.of)
	# What the step before it left is in the step already. Anything else was here first.
	var was_there := Acts.there(spot)
	if nth > 0 and not line.steps[nth - 1].is_alone() and was_there == line.steps[nth - 1].rule.leaves:
		was_there = ""
	if not Acts.react(step.rule, spot):
		_do_each_alone(step, spot)
		return
	_flash(step.element, spot)
	await _meet_what_was_there(step, spot, was_there)


## The numbers of a step are those of the strongest, the widest and the longest of what it
## is made of. On yourself, how wide it is belongs to the how.
func _take_numbers(step: SpellLine.Step, spot: Acts.Spot) -> void:
	spot.reach = line.reach() if line.is_self() else step.across() * 0.5
	spot.hard = step.strength()
	spot.long = step.lasts()


## One element by itself: what is seen of it, and what it does, in the same moment. If
## something is there that it makes its mix with, that is what happens.
func _do_alone(element: String, spot: Acts.Spot) -> void:
	if spot.thing() == null and line.flies() != element:
		Acts.drawn_to(element, spot)
	_show_hit(element, spot, Acts.BIG[spot.hard])
	Acts.land(element, spot)


## The mix found nothing here that it needs. Then each element does what it does alone, in
## the order of the line.
func _do_each_alone(step: SpellLine.Step, spot: Acts.Spot) -> void:
	for n in step.of.size():
		if n > 0:
			await _wait(ALONE_EVERY)
			spot = spot.again()
		spot.of.clear()
		if line.is_self():
			_begin_on_self(step.of[n], spot)
		else:
			_do_alone(step.of[n], spot)


## What the mix left meets what was here before it, if that is still here: a blast over a
## puddle leaves steam, and lava that comes onto ice melts it.
func _meet_what_was_there(step: SpellLine.Step, spot: Acts.Spot, was_there: String) -> void:
	if was_there == "" or not GOES_ON_TO_MEET.has(step.rule.leaves):
		return
	await _wait(STEP_EVERY)
	var now := spot.again()
	var left := Seven.acts_as(step.rule.leaves)
	# Water that a fire has dried went up as steam, all the same.
	if not Acts.is_there(was_there, now) and not (left == "fire" and Seven.acts_as(was_there) == "water"):
		return
	var met := Seven.meet(was_there, left)
	if met.kind in ["mix", "reaction"]:
		now.of.assign([left])
		Acts.react(met, now)


# --- On yourself ----------------------------------------------------------------------------

## The whole line happens round the detective, who stands in the middle unharmed.
func _on_self(spot: Acts.Spot) -> void:
	for n in line.steps.size():
		if n > 0:
			await _wait(STEP_EVERY)
			spot = _place(_under(player.global_position + Vector3.UP * 0.5, 1.6, player.global_position), player.facing())
		var step := line.steps[n]
		if step.is_alone():
			_take_numbers(step, spot)
			_begin_on_self(step.element, spot)
		else:
			_do(n, spot)


func _begin_on_self(element: String, spot: Acts.Spot) -> void:
	_show_hit(element, spot, Acts.BIG[spot.hard] * (1.0 if line.how_more.is_empty() else WIDER_ON_SELF))
	# The pollen on them meets it first.
	if Acts.is_dusted(spot) and Acts.land(element, spot):
		return
	OnSelf.begin(element, spot, line.reach(), held)


# --- What is seen where it lands ------------------------------------------------------------

func _show_hit(element: String, spot: Acts.Spot, big: float) -> void:
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	if ahead.length() < 0.1:
		ahead = player.facing()
	world.add_child(Flecks.burst("hit " + element + (", in the air" if spot.is_in_the_air() else ""), spot.seen_at, big, spot.normal, ahead))
	_flash(element, spot)


func _flash(element: String, spot: Acts.Spot) -> void:
	var light: Dictionary = Cards.of(element).light
	world.add_child(Shapes.flash(spot.seen_at + spot.normal * 0.4, LineMarks.color(element), (light.flash as float) * (1.0 + 0.3 * spot.hard), light.shines as float, 0.3))
	if spot.hard > 0 and spot.at.distance_to(player.global_position) < 8.0:
		player.arm().shake(0.025 * spot.hard)


## A place for this casting to land on, and which way it went there.
func _place(hit: Dictionary, way: Vector3) -> Acts.Spot:
	var spot := Acts.Spot.new()
	spot.way = way
	spot.caster = player
	spot.world = world
	spot.hud = hud
	spot.clocks = _clocks
	spot.put(hit)
	_take_numbers(line.steps[0], spot)
	return spot


func _hand() -> Vector3:
	return player.model.right_hand.global_position


## The drawing burns off the page while the line is in the hand, and seeps back after.
func _burn_ink(seconds: float) -> void:
	if ink == null:
		return
	var set_burn := func(amount: float) -> void: ink.set_shader_parameter("burn", amount)
	var burn := create_tween()
	burn.tween_method(set_burn, 0.0, 1.0, seconds)
	burn.tween_interval(0.25)
	burn.tween_method(set_burn, 1.0, 2.0, 0.9)
	burn.tween_callback(set_burn.bind(0.0))


func _turn_to(at: Vector3) -> void:
	var way := at - player.global_position
	if Vector2(way.x, way.z).length() > 0.5 and not player.seat:
		var turn := player.model.rotation.y
		create_tween().tween_property(player.model, "rotation:y", turn + angle_difference(turn, atan2(-way.x, -way.z)), 0.18)


## Seconds of the game. They stand still while the book is open.
func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		if not Matter.current.paused:
			left -= get_process_delta_time()

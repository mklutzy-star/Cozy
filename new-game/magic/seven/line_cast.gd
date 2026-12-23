class_name LineCast
extends Node3D
## One casting of a line: how it goes, and then its elements, one beat apart. Each gathers
## in the hand, leaves it, and lands. What it does where it lands is in Acts, and what it
## does on the detective is in OnSelf.

## Seconds that an element gathers in the hand, and how long before it leaves the arms go
## forward.
const GATHERS := 0.34
const THRUSTS := 0.08
## Where the right hand is when it has thrust: to the right, up and ahead of the feet.
const LEAVES_AT := Vector3(0.15, 0.98, 0.64)
## Thrown wider, two more go off to either side, this many radians apart.
const FAN_TURN := 0.26
## While Touch is held, the line lands again this often, in seconds.
const HELD_EVERY := 0.5
## How big an effect is, as it is, stronger, and stronger twice.
const BIG: Array[float] = [1.0, 1.5, 2.0]
## On yourself and wider, the hit at the feet is this many times as big.
const WIDER_ON_SELF := 1.5
## How the right arm winds up and lets go for each how, as stances of DetectiveModel. The
## left hand holds the book.
const GESTURES := {"touch": ["wound", "halt"], "throw": ["wound", "thrust"], "self": ["low", "raise"]}
## How bright the flash of a hit is, and how far it shines.
const FLASHES := {"fire": [2.4, 6.0], "water": [0.7, 3.0], "air": [0.5, 3.0], "ice": [1.2, 4.0], "lightning": [3.6, 9.0], "nature": [0.7, 3.0], "earth": [0.4, 3.0]}
## While Touch is held, these don't land twice in one place: what they leave is there.
const ONCE_A_PLACE: Array[String] = ["earth", "nature", "ice"]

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
var _looked := false
var _last_at: Dictionary[String, Vector3] = {}


# --- Where it would go ----------------------------------------------------------------------

## Where a line would go from here: {at, lands, label, color, things, reach}. `lands` has
## one entry for each that leaves the hand at once: {hit, points, to}. A hit is
## {position, normal, collider}, {position, water} on open water, or only {position} in
## the air.
static func look(its_line: SpellLine, caster: Player, aim: Aim) -> Dictionary:
	var first := its_line.beats[0]
	var lands: Array[Dictionary] = []
	match its_line.how:
		"self":
			var feet := caster.global_position
			lands.append({hit = _under(feet + Vector3.UP * 0.5, 1.6, feet), points = PackedVector3Array(), to = feet})
		"touch":
			var hit := _touched(its_line, aim)
			lands.append({hit = hit, points = PackedVector3Array(), to = hit.position})
		"throw":
			var from := muzzle(caster)
			var to := _thrown_to(its_line, caster, aim)
			var turns: Array[float] = [0.0]
			if its_line.how_more.has("wider"):
				# One to the left, one to the right, and so on outwards.
				for n in range(1, SpellLine.FAN):
					turns.append(FAN_TURN * ceilf(n / 2.0) * (1.0 if n % 2 else -1.0))
			for turn in turns:
				var there := to
				if turn != 0.0:
					there = from + (to - from).rotated(Vector3.UP, turn)
					var under := Matter.current.ray(there + Vector3.UP * 4.0, there + Vector3.DOWN * 8.0, Matter.GROUND | Matter.BIG)
					if under:
						there = under.position
				lands.append(_way(first.element, from, there, its_line, caster))
	var middle: Dictionary = lands[0].hit
	var reach := first.across() * 0.5
	var things: Array[Thing] = []
	if middle.has("collider"):
		things = Acts.Spot.new().put(middle).things(reach if not middle.collider is Thing or reach > 0.6 else 0.0)
	return {at = middle.position, lands = lands, label = its_line.title(), color = LineMarks.color(first.element), things = things, reach = reach}


## Where what is thrown leaves the detective: just before the hand that has pushed it off.
static func muzzle(caster: Player) -> Vector3:
	var ahead := caster.facing()
	return caster.global_position + Vector3.UP * LEAVES_AT.y + ahead * LEAVES_AT.z + ahead.cross(Vector3.UP) * LEAVES_AT.x


## What is under a place, up to so far down. In the air it is only {position}.
static func _under(from: Vector3, deep: float, in_the_air: Vector3) -> Dictionary:
	var hit := Matter.current.ray(from, from + Vector3.DOWN * deep, Matter.GROUND | Matter.BIG)
	return hit if hit else {position = in_the_air}


## What Touch reaches: the thing under the crosshair, or the wall or ground there. If
## that is too far off, it is as far as the arm reaches that way.
static func _touched(its_line: SpellLine, aim: Aim) -> Dictionary:
	var far := its_line.reach()
	var seen := aim.pick(far + 0.3, func(_thing: Thing) -> bool: return true)
	if seen:
		return {position = seen.middle(), normal = Vector3.UP, collider = seen}
	var chest := aim.feet + Vector3.UP * 1.2
	if aim.hit and chest.distance_to(aim.hit.position) <= far + 0.4:
		return aim.hit
	var out := chest + aim.way * far
	var wall := Matter.current.ray(chest, out, Matter.GROUND | Matter.BIG)
	return wall if wall else _under(out, 4.0, out)


## Where a throw is aimed: under the crosshair, or as far that way as it flies.
static func _thrown_to(its_line: SpellLine, caster: Player, aim: Aim) -> Vector3:
	var far := its_line.reach()
	if aim.hit and aim.away(aim.point) <= far:
		return aim.point
	var level := Vector3(aim.way.x, 0.0, aim.way.z)
	if level.length() < 0.05:
		return aim.feet + caster.facing() * 2.0
	var out := aim.eye + aim.way * ((far + Vector2(aim.eye.x - aim.feet.x, aim.eye.z - aim.feet.z).length()) / level.length())
	var under := Matter.current.ray(out, out + Vector3.DOWN * 60.0, Matter.GROUND | Matter.BIG)
	return under.position if under else out


## The way that one element takes to a place, and what it lands on: {hit, points, to}.
static func _way(element: String, from: Vector3, to: Vector3, its_line: SpellLine, caster: Player) -> Dictionary:
	var past: Array[RID] = [caster.get_rid()]
	if element == "lightning":
		var hit := Matter.current.ray(from, to + from.direction_to(to) * 0.3, Flight.SOLID, past)
		return {hit = hit if hit else {position = to}, points = PackedVector3Array([from, hit.position if hit else to]), to = to}
	var seen := Flight.foreseen(Flight.thrown(element, from, to, its_line.how_more.has("stronger"), its_line.reach(), past))
	return {hit = seen.hit, points = seen.points, to = to}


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
		_send(line.beats[n], n * SpellLine.BEAT)
	await _wait(in_the_hand + 0.3)
	if is_held_on():
		await _hold_on()
	in_hand = false
	stance = ""
	if is_instance_valid(player):
		model.haste = 9.0
		model.reads = false
		player.casting = false
	# What it left goes on without the hand.
	await _wait(SpellLine.AGAIN * SpellLine.AGAIN_EVERY + 8.0)
	queue_free()


## True while Touch goes on for as long as Cast is held.
func is_held_on() -> bool:
	return held and in_hand and line.how == "touch" and line.how_more.has("longer")


## Cast has been let go.
func let_go() -> void:
	held = false
	if is_instance_valid(player):
		player.gliding = false


## One element: it gathers in the hand, the arm goes forward, and it leaves.
func _send(beat: SpellLine.Beat, after: float) -> void:
	await _wait(after)
	var gesture: Array = GESTURES[line.how]
	stance = gesture[0]
	player.model.haste = 16.0
	player.model.stir = 0.35
	var gathered := Flecks.burst("gather " + beat.element, _hand(), BIG[beat.strong])
	world.add_child(gathered)
	_gathering.append(gathered)
	await _wait(GATHERS - THRUSTS)
	stance = gesture[1]
	player.model.haste = 26.0
	await _wait(THRUSTS)
	_leave(beat)


func _leave(beat: SpellLine.Beat) -> void:
	var from := _hand()
	world.add_child(Shapes.flash(from, LineMarks.color(beat.element), 1.1, 3.0, 0.2))
	if not _looked and line.how != "throw":
		# Touch and Self go where the detective is and looks now, not where they did when
		# Cast was pressed. Every element of the line then goes to that same place.
		_looked = true
		target = look(line, player, Aim.from(player))
	match line.how:
		"self":
			var spot := _spot(beat, target.lands[0].hit)
			spot.reach = line.reach()
			_show_hit(beat, spot, BIG[beat.strong] * (WIDER_ON_SELF if line.how_more.has("wider") else 1.0))
			OnSelf.begin(beat.element, spot, line.reach(), beat.lasts_on_self(), held)
		"touch":
			_touch(beat, from)
		"throw":
			for landing: Dictionary in target.lands:
				_throw(beat, muzzle(player), landing)


## It is there at once, and quietly.
func _touch(beat: SpellLine.Beat, from: Vector3) -> void:
	var spot := _spot(beat, target.lands[0].hit)
	Acts.drawn_to(beat.element, spot)
	if beat.element == "lightning":
		world.add_child(Flecks.between("bolt", from, spot.at, BIG[beat.strong]))
	_land(beat, spot)


func _throw(beat: SpellLine.Beat, from: Vector3, landing: Dictionary) -> void:
	var past: Array[RID] = [player.get_rid()]
	var to: Vector3 = landing.to
	if beat.element == "lightning":
		# Lightning doesn't fly. It is there.
		var hit := Matter.current.ray(from, to + from.direction_to(to) * 0.3, Flight.SOLID, past)
		var spot := _spot(beat, hit if hit else {position = to})
		spot.way = from.direction_to(to) * 40.0
		Acts.drawn_to(beat.element, spot)
		world.add_child(Flecks.between("bolt", _hand(), spot.at, BIG[beat.strong]))
		_land(beat, spot)
		if line.how_more.has("longer"):
			_again(beat, spot)
		return
	var flight := Flight.new()
	flight.going = Flight.thrown(beat.element, from, to, line.how_more.has("stronger"), line.reach(), past)
	flight.big = BIG[beat.strong]
	flight.landed.connect(func(hit: Dictionary, way: Vector3) -> void:
		var spot := _spot(beat, hit)
		spot.way = way
		_land(beat, spot)
		if line.how_more.has("longer"):
			_again(beat, spot))
	world.add_child(flight)


## Thrown longer, it stays where it landed and goes off again, five times in all.
func _again(beat: SpellLine.Beat, spot: Acts.Spot) -> void:
	var clock := spot.after(SpellLine.AGAIN * SpellLine.AGAIN_EVERY, beat.element)
	for n in SpellLine.AGAIN - 1:
		await _wait(SpellLine.AGAIN_EVERY - GATHERS)
		# Whoever taps its dial ends it.
		if not is_instance_valid(clock):
			return
		world.add_child(Flecks.burst("gather " + beat.element, spot.at + spot.normal * 0.35, BIG[beat.strong]))
		await _wait(GATHERS)
		# Whatever has come to be there since is what it lands on now.
		var hit := Matter.current.ray(spot.at + spot.normal * 1.2, spot.at - spot.normal * 0.4, Flight.SOLID)
		var there := _spot(beat, hit if hit else {position = spot.at, water = spot.is_open_water()})
		_land(beat, there)


## While Cast is held the line lands again and again, wherever the detective looks.
func _hold_on() -> void:
	while held and is_instance_valid(player) and not player.busy:
		stance = GESTURES.touch[1]
		target = look(line, player, Aim.from(player))
		for beat in line.beats:
			var spot := _spot(beat, target.lands[0].hit)
			Acts.drawn_to(beat.element, spot)
			var last: Vector3 = _last_at.get(beat.element, Vector3.INF)
			if not ONCE_A_PLACE.has(beat.element) or spot.at.distance_to(last) > maxf(spot.reach * 1.6, 0.8):
				if beat.element == "lightning":
					world.add_child(Flecks.between("bolt", _hand(), spot.at, BIG[beat.strong]))
				_land(beat, spot)
			if line.beats.size() > 1:
				await _wait(SpellLine.BEAT)
		await _wait(HELD_EVERY)


## It is there: what is seen of it, and what it does, in the same moment.
func _land(beat: SpellLine.Beat, spot: Acts.Spot) -> void:
	_last_at[beat.element] = spot.at
	_show_hit(beat, spot, BIG[beat.strong])
	Acts.run(Acts.ALONE[beat.element], spot)


func _show_hit(beat: SpellLine.Beat, spot: Acts.Spot, big: float) -> void:
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	if ahead.length() < 0.1:
		ahead = player.facing()
	world.add_child(Flecks.burst("hit " + beat.element, spot.at, big, spot.normal, ahead))
	var flash: Array = FLASHES[beat.element]
	world.add_child(Shapes.flash(spot.at + spot.normal * 0.4, LineMarks.color(beat.element), (flash[0] as float) * (1.0 + 0.3 * beat.strong), flash[1] as float, 0.3))
	if beat.strong > 0 and spot.at.distance_to(player.global_position) < 8.0:
		player.arm().shake(0.025 * beat.strong)


## A place for an element of this casting to land on.
func _spot(beat: SpellLine.Beat, hit: Dictionary) -> Acts.Spot:
	var spot := Acts.Spot.new()
	spot.reach = beat.across() * 0.5
	spot.hard = beat.strong
	spot.long = beat.lasts()
	spot.caster = player
	spot.world = world
	spot.hud = hud
	spot.clocks = _clocks
	if hit.has("collider"):
		spot.put(hit)
	else:
		spot.put({}, hit.position)
		if hit.get("water", false):
			spot.stuff = "water"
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

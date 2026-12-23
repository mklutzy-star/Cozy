class_name OnSelf
extends Node3D
## What an element does on the detective, when it is cast with Self: a ring of flame,
## being soaked, a leap, ice under the feet, a dash, a cover of leaves, or the ground
## that lifts them. Which of these an element does is on its card, as acts with their
## numbers. Three are over in a moment. The other four go on for a while, as a node that
## follows the detective, and each shows as a dial.

## The acts that there are, and the numbers that each knows.
const WORDS := {
	"ring": {"rolls": [], "stays": []},
	"soak": {"douses": [], "stays": []},
	"skate": {"reach": [], "stays": []},
	"hide": {"stays": []},
	"leap": {"high": []},
	"dash": {"far": []},
	"raise": {"tall": []},
}
## From one flame of the ring to the next, in metres, and the most flames in it.
const FLAMES_APART := 0.55
const MOST_FLAMES := 24
## Seconds between two looks at what the ring warms, and what the cold freezes.
const WARMS_EVERY := 0.4
const FREEZES_EVERY := 0.25
## Seconds for a dash, however far it goes.
const DASH := 0.2
## How far from the middle the ground reaches that lifts them, without Wider.
const LIFTS := 0.7
## Squares on the detective: drops of water, and leaves.
const DROPS := 36
const LEAVES := 150

## The one of each element that is going on. A new one takes its place.
static var going: Dictionary[String, OnSelf] = {}

var element := ""
## What it does, with its numbers.
var act: Dictionary
var player: Player
## How many times stronger, how far round in metres, and for how many seconds.
var hard := 0
var reach := 1.0
var lasts := 10.0
var clock: LastingSpell

var _age := 0.0
var _since := 0.0
var _flames: Array[Flecks] = []
var _highs := PackedFloat32Array()
var _looks_at := 0
var _cover: Flecks
var _glow: Glow


static func knows(its_act: Dictionary) -> bool:
	return WORDS.has(its_act.do) and its_act.keys().all(func(word: String) -> bool: return word == "do" or WORDS[its_act.do].has(word))


## Does to the detective what this element does. `spot` is where they stand, and `round_them`
## how far round them Self reaches.
static func begin(what: String, spot: Acts.Spot, round_them: float, held: bool) -> void:
	for written: Dictionary in Cards.acts(what, true):
		var its_act := Cards.sized(written, spot.hard, 0.0, spot.long)
		match its_act.do:
			"leap":
				_leap(spot, its_act, round_them, held)
			"dash":
				_dash(spot, its_act)
			"raise":
				var under := spot.moved(spot.hit)
				under.reach = maxf(LIFTS, round_them if round_them > 1.0 else 0.0)
				Acts.raise(under, its_act)
			_:
				if is_instance_valid(going.get(what)):
					going[what].end()
				var one := OnSelf.new()
				one.element = what
				one.act = its_act
				one.player = spot.caster
				one.hard = spot.hard
				one.reach = round_them
				one.lasts = its_act.stays
				one.clock = spot.after(one.lasts, what)
				going[what] = one
				spot.world.add_child(one)


## Air throws them up, and blows away what lies round them. While Cast is held, they
## come down slowly.
static func _leap(spot: Acts.Spot, with: Dictionary, round_them: float, held: bool) -> void:
	var them := spot.caster
	if them.stalk:
		them.let_go()
	them.leap(with.high as float)
	them.gliding = held
	var gust := Gust.new()
	gust.speed = Acts.usual("push", spot).speed
	gust.reach = round_them + 1.5
	gust.position = spot.at + Vector3.UP * 0.25
	spot.world.add_child(gust)
	them.model.stir = 0.6


## Lightning takes them along, as far as there is room.
static func _dash(spot: Acts.Spot, with: Dictionary) -> void:
	var them := spot.caster
	var from := them.global_position
	them.dash(with.far as float, DASH)
	spot.world.add_child(Shapes.flash(from + Vector3.UP, LineMarks.color("lightning"), 2.4, 6.0, 0.25))
	await spot.world.get_tree().create_timer(DASH + 0.02).timeout
	if not is_instance_valid(them) or not is_instance_valid(spot.world):
		return
	var to := them.global_position
	if to.distance_to(from) > 0.5:
		spot.show(Flecks.between("bolt", from + Vector3.UP * 1.0, to + Vector3.UP * 1.0))
	spot.show(Flecks.burst("hit lightning", to, 1.0))
	spot.world.add_child(Shapes.flash(to + Vector3.UP, LineMarks.color("lightning"), 2.4, 6.0, 0.3))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = player.global_position
	clock.join(self)
	clock.ended.connect(end)
	match act.do:
		"ring":
			_light_ring()
		"soak":
			_soak()
		"skate":
			_freeze()
		"hide":
			_cover = Flecks.cover(_on_the_body(LEAVES, 0.34), "nature", 3.0, player.global_position, "leaf")
			Matter.current.add_child(_cover)
			player.hidden = 1 + hard


func _exit_tree() -> void:
	if going.get(element) == self:
		going.erase(element)
	_let_go()


## Everything that it holds on to ends with it.
func _let_go() -> void:
	for flame in _flames:
		if is_instance_valid(flame):
			flame.finish()
	_flames.clear()
	if is_instance_valid(_cover):
		_cover.finish()
	_cover = null
	if not is_instance_valid(player):
		return
	match act.do:
		"soak":
			player.soaked = 0.0
		"hide":
			player.hidden = 0


func end() -> void:
	if is_queued_for_deletion():
		return
	if act.do == "hide" and is_instance_valid(player):
		Matter.current.add_child(Flecks.burst("leaves", player.global_position + Vector3.UP * 0.2, 1.0))
	_let_go()
	queue_free()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	_since += delta
	global_position = player.global_position
	if is_instance_valid(_cover):
		_cover.global_position = global_position
	match act.do:
		"ring":
			_keep_ring(delta)
		"soak":
			player.soaked = maxf(lasts - _age, 0.0)
		"skate":
			if _since > FREEZES_EVERY:
				_since = 0.0
				_freeze()


# --- Fire: a ring of flame ----------------------------------------------------------------

func _light_ring() -> void:
	player.soaked = 0.0
	var many := clampi(roundi(TAU * reach / FLAMES_APART), 8, MOST_FLAMES)
	for n in many:
		var flame := Flecks.lasting("fire", global_position, 0.5 if hard == 0 else 1.5)
		Matter.current.add_child(flame)
		_flames.append(flame)
		_highs.append(0.0)
	_glow = Glow.new(Flame.LIGHT, 1.7, 6.0 + reach * 1.5)
	_glow.flickers = true
	_glow.position.y = 1.0
	add_child(_glow)
	_keep_ring(0.0)


## How far off the ring is now. Stronger twice, it rolls outwards for as long as it lasts.
func ring() -> float:
	return lerpf(reach, maxf(act.rolls as float, reach), smoothstep(0.0, 1.0, _age / lasts))


func _keep_ring(delta: float) -> void:
	var matter := Matter.current
	var off := ring()
	var many := _flames.size()
	if many == 0:
		return
	# Each flame stands on the ground, which is looked at for a few of them at a time.
	for n in 3:
		_looks_at = (_looks_at + 1) % many
		var out := Vector2.from_angle(TAU * _looks_at / many) * off
		var from := global_position + Vector3(out.x, 1.2, out.y)
		var under := matter.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND)
		_highs[_looks_at] = under.position.y - global_position.y if under else 0.0
	for n in many:
		var out := Vector2.from_angle(TAU * n / many) * off
		var to := global_position + Vector3(out.x, _highs[n] + 0.02, out.y)
		var flame := _flames[n]
		flame.going = (to - flame.global_position) / delta if delta > 0.0 else Vector3.ZERO
		flame.global_position = to
	if _since < WARMS_EVERY:
		return
	_since = 0.0
	# Light, warmth and dry clothes. It lights candles, and thaws and dries what it passes.
	matter.warm(global_position, off + 0.8, WARMS_EVERY * 1.5)
	for wick in Furnishings.wicks(global_position + Vector3.UP * 0.8, off + 0.4):
		matter.heated.emit(wick)
	for thing in matter.things:
		if not thing.is_inside_tree():
			continue
		var away := Vector2(thing.global_position.x - global_position.x, thing.global_position.z - global_position.z).length()
		if away > off + 0.4 or absf(thing.global_position.y - global_position.y) > 2.0:
			continue
		if thing.frozen > 0.0:
			thing.thaw()
		thing.cold = minf(thing.cold, 0.6)
		thing.damp = minf(thing.damp, 0.01)
		if absf(away - off) > 0.45 or thing.lit or thing.burning >= 0.0:
			continue
		# It lights a candle that it passes. Stronger, it is a wall of fire, and
		# whatever it touches burns.
		if hard >= 1:
			matter.heat(thing)
		elif thing.facts.has("wick"):
			thing.light_up()
	if act.rolls > 0.0:
		# As it rolls outwards it lights the ground that it passes.
		var out := Vector2.from_angle(randf() * TAU) * off
		var from := global_position + Vector3(out.x, 1.2, out.y)
		var under := matter.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND)
		if under and Blaze.fed_by(matter.tags_on(under)) > Blaze.ON_NOTHING and matter.water.depth_at(under.position) < 0.001:
			matter.heat_spot(under, 0.8)


# --- Water: soaked ------------------------------------------------------------------------

func _soak() -> void:
	var matter := Matter.current
	player.soaked = lasts
	matter.douse_near(global_position + Vector3.UP * 0.5, maxf(act.douses as float, reach))
	for n in 8:
		var out := Vector2.from_angle(n * 0.8) * 0.3
		matter.water.add_drop(global_position + Vector3(out.x, 1.2, out.y), Vector3(out.x, 0.5, out.y) * 2.0, 0.25)
	_cover = Flecks.cover(_on_the_body(DROPS, 0.3), "water", 2.0, global_position)
	matter.add_child(_cover)


# --- Ice: water freezes round the feet ----------------------------------------------------

func _freeze() -> void:
	var matter := Matter.current
	var round_feet := maxf(act.reach as float, reach if reach > 1.0 else 0.0)
	var ahead := global_position + Vector3(player.velocity.x, 0, player.velocity.z) * 0.22
	matter.water.freeze(ahead, round_feet, 4.0)
	# The sea and the tarn freeze in plates, which Ice keeps under the feet.
	if Ice.current == null or not is_instance_valid(Ice.current.spell):
		Ice.keep_under(player, clock, get_parent())
	if Ice.current and Ice.current.spell == clock:
		Ice.current.round_feet = maxf(round_feet, Ice.APART * 0.9)


# --- Squares on the detective -------------------------------------------------------------

## Places all over somebody who stands here, from their feet.
func _on_the_body(many: int, wide: float) -> PackedVector3Array:
	var places := PackedVector3Array()
	for n in many:
		var turn := n * 2.4
		var high := 0.12 + 1.6 * fmod(n * 0.618, 1.0)
		# Narrower at the feet and at the head.
		var out := wide * (0.6 + 0.4 * sin(PI * clampf(high / 1.7, 0.0, 1.0)))
		places.append(Vector3(cos(turn) * out, high, sin(turn) * out))
	return places

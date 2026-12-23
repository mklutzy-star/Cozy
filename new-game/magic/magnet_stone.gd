class_name MagnetStone
extends Node3D
## A stone that lightning has made into a magnet. It pulls every piece of iron within reach,
## one after the other, and holds on to it until its time is up. It doesn't pull through
## walls. Air makes what it holds whirl round it, and Earth turns it the other way round, so
## that it pushes iron away. See docs/research/leftovers.md.

## Seconds from one piece to the next, and how fast each comes: slow and then fast.
const ONE_BY_ONE := 0.07
const PULLS := 30.0
const FASTEST := 10.0
const LOOKS_EVERY := 0.25
## What it pulls: iron, and no brass.
const PULLS_IRON := {"do": "push", "what": "iron"}
## Seconds until what it held is out in the whirl, how high up it goes round there, how far it
## leans out as the seats of a roundabout do, and how much it goes up and down.
const OUT_IN := 0.8
const WHIRLS_AT := Vector2(0.45, 1.35)
const LEANS_OUT := 0.7
const BOBS := 0.07
## Whoever walks into the whirl is pushed back this hard, from so far outside it on, in metres.
const WIND := 46.0
const RIM := 0.35
## What it pushes away gets this fast close to it, and that much faster each second. What it
## held flies off at once.
const PUSHES := 5.5
const PUSHES_BY := 26.0
const FLIES_OFF := 4.5

static var all: Array[MagnetStone] = []

## How far off it finds iron, and the most that a piece of it weighs, in kilos.
var reach := 4.0
var kilos := 40.0
var spell: LastingSpell
var mound: Mound
## It pushes iron away and pulls none.
var pushes := false

var _pulled: Dictionary[Thing, float] = {}
var _held: Array[Thing] = []
var _since := 0.0
var _lines: Flecks
var _going := false
## Seconds that what it holds whirls round it yet, how fast that goes, how far from the middle,
## and since when.
var _whirls_for := 0.0
var _fast := 5.0
var _round := 1.2
var _whirled := 0.0
var _whirl: Flecks
## Where each piece is on its way round: the turn, how high, and how far out it was at first.
var _ways: Dictionary[Thing, Vector3] = {}


## What makes this stone a magnet, or null if it is none.
static func on(stone: Mound) -> MagnetStone:
	for magnet in all:
		if magnet.mound == stone:
			return magnet
	return null


func _ready() -> void:
	all.append(self)
	_show("magnet", 1.0)
	mound.what = "magnet stone"
	spell.join(self)
	spell.ended.connect(finish)


## The lines that run round it, in the place of those before.
func _show(what: String, big: float) -> void:
	if is_instance_valid(_lines):
		_lines.finish(0.3)
	_lines = Flecks.lasting(what, global_position, clampf(mound.wide * 1.3 * big, 0.75, 2.5))
	add_child(_lines)


## It is plain stone again, and lets go of what it holds.
func finish() -> void:
	if _going:
		return
	_going = true
	all.erase(self)
	_let_go()
	if is_instance_valid(mound) and mound.what == "magnet stone":
		mound.what = "earth"
	if is_instance_valid(spell):
		spell.part(self)
	if is_instance_valid(_whirl):
		_whirl.finish()
	_lines.finish()
	_lines.tree_exited.connect(queue_free)


func _exit_tree() -> void:
	all.erase(self)
	_let_go()


## The stone has been moved or turned like this, and what sticks to it goes along.
func go_along(by: Transform3D) -> void:
	position = by * position
	_lines.position = position
	if is_instance_valid(_whirl):
		_whirl.position = position
	for thing in _held:
		if is_instance_valid(thing) and thing.is_inside_tree():
			thing.global_transform = by * thing.global_transform


## The one that this sticks to, or null.
static func holding(thing: Thing) -> MagnetStone:
	for magnet in all:
		if magnet._held.has(thing):
			return magnet
	return null


## Whether it has hold of this.
func has_hold(thing: Thing) -> bool:
	return _held.has(thing) or _pulled.has(thing)


## What sticks to it now.
func held() -> Array[Thing]:
	return _held.duplicate()


## Something else holds this from now on.
func give_up(thing: Thing) -> void:
	_held.erase(thing)


func _let_go() -> void:
	for thing in _held:
		if is_instance_valid(thing) and not thing.facts.has("rooted"):
			thing.freeze = false
			thing.sleeping = false
	_held.clear()
	_pulled.clear()
	_ways.clear()


# --- What the next element makes of it ------------------------------------------------------

## It is a magnet by another clock from now on.
func stay_by(clock: LastingSpell) -> void:
	clock.take_over(self, spell, finish)
	spell = clock


## It pulls from this much further off, and what is as heavy as this.
func pull_from(its_reach: float, its_kilos: float) -> void:
	pushes = false
	reach = maxf(reach, its_reach)
	kilos = maxf(kilos, its_kilos)
	_since = LOOKS_EVERY
	_show("magnet", 2.0)


## Everything that it held flies off, and no iron comes this near any more.
func push_off(its_reach: float, its_kilos: float) -> void:
	pushes = true
	reach = its_reach
	kilos = maxf(kilos, its_kilos)
	var had := held()
	_let_go()
	for thing in had:
		var out := thing.middle() - global_position
		thing.linear_velocity = Vector3(out.x, 0.0, out.z).normalized() * FLIES_OFF + Vector3.UP * FLIES_OFF * 0.4
	_whirls_for = 0.0
	_show("repels", 1.0)


## What it holds goes round it for so long, this fast and this far out, and so does what it
## pulls in the meantime.
func whirl(seconds: float, fast: float, wide: float) -> void:
	pushes = false
	_whirls_for = seconds
	_fast = fast
	_round = mound.wide + wide
	_whirled = 0.0
	_ways.clear()
	if not is_instance_valid(_whirl):
		_whirl = Flecks.lasting("nail storm", global_position + Vector3.DOWN * mound.tall * 0.5, clampf(_round / 1.7, 0.75, 1.5))
		add_child(_whirl)


# --- Every step -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	# Split, melted or sunk, the stone is no magnet any more.
	if not is_instance_valid(mound) or not Mound.all.has(mound) or mound.is_molten:
		finish()
		return
	_since += delta
	if _since > LOOKS_EVERY:
		_since = 0.0
		if not pushes:
			_look()
	_held = _held.filter(func(thing: Variant) -> bool: return is_instance_valid(thing) and (thing as Thing).is_inside_tree())
	if pushes:
		for thing in _near():
			_push(thing, delta)
		return
	if _whirls_for > 0.0:
		_whirl_on(delta)
	for thing: Variant in _pulled.keys():
		if not is_instance_valid(thing) or not (thing as Thing).is_inside_tree():
			_pulled.erase(thing)
			continue
		_pull(thing as Thing, delta)


## Every piece of iron within reach that isn't too heavy, but for what stands fast in the
## ground or behind a wall.
func _near() -> Array[Thing]:
	var found: Array[Thing] = []
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or not Reactions.takes(PULLS_IRON, thing.facts.tags) or thing.facts.has("rooted") or thing.mass > kilos or thing.middle().distance_to(global_position) > reach:
			continue
		var wall := Matter.current.ray(thing.middle(), global_position, Matter.GROUND)
		if wall.is_empty() or wall.collider == mound:
			found.append(thing)
	return found


func _look() -> void:
	var waits := 0.0
	var near := _near().filter(func(thing: Thing) -> bool: return not has_hold(thing))
	near.sort_custom(func(one: Thing, other: Thing) -> bool: return one.middle().distance_squared_to(global_position) < other.middle().distance_squared_to(global_position))
	for thing: Thing in near:
		_pulled[thing] = -waits
		waits += ONE_BY_ONE


func _pull(thing: Thing, delta: float) -> void:
	_pulled[thing] += delta
	var since := _pulled[thing]
	if since < 0.0:
		return
	var off := global_position - thing.middle()
	var flat := Vector2(off.x, off.z).length()
	thing.freeze = false
	thing.sleeping = false
	var touches := mound.wide + thing.half_size() * 0.5 + 0.06
	if flat < (_round if _whirls_for > 0.0 else touches):
		# It has come to the stone, and sticks to it.
		_pulled.erase(thing)
		thing.linear_velocity = Vector3.ZERO
		thing.angular_velocity = Vector3.ZERO
		thing.freeze = true
		_held.append(thing)
		add_child(Flecks.burst("glints", thing.middle(), 0.5))
		return
	# A low arc: a little up at first.
	var speed := minf(0.6 + PULLS * since, FASTEST)
	thing.linear_velocity = off.normalized() * speed + Vector3.UP * maxf(1.6 - since * 5.0, 0.0)


## The nearer it is, the harder it is pushed.
func _push(thing: Thing, delta: float) -> void:
	var off := thing.middle() - global_position
	var out := Vector3(off.x, 0.0, off.z)
	var share := 1.0 - clampf(out.length() / reach, 0.0, 1.0)
	var speed := PUSHES * (0.25 + share)
	out = out.normalized() if out.length() > 0.05 else Vector3.FORWARD
	thing.freeze = false
	thing.sleeping = false
	if thing.linear_velocity.dot(out) < speed:
		thing.linear_velocity += out * minf(PUSHES_BY * delta, speed - thing.linear_velocity.dot(out))


## All of it goes round, each piece at its own height, and leans out as it does.
func _whirl_on(delta: float) -> void:
	_whirls_for -= delta
	_whirled += delta
	if _whirls_for <= 0.0:
		_whirl.finish()
		for thing in _held:
			_pulled[thing] = 0.0
		_held.clear()
		_ways.clear()
		return
	var foot := global_position + Vector3.DOWN * mound.tall * 0.5
	for n in _held.size():
		var thing := _held[n]
		var middle := thing.middle() - thing.global_position
		if not _ways.has(thing):
			var off := thing.middle() - global_position
			_ways[thing] = Vector3(atan2(off.z, off.x), lerpf(WHIRLS_AT.x, WHIRLS_AT.y, fposmod(n * 0.62 + 0.2, 1.0)), _whirled)
		var its := _ways[thing]
		its.x += _fast / _round * delta
		_ways[thing] = its
		var share := smoothstep(0.0, OUT_IN, _whirled - its.z)
		var out := Vector3(cos(its.x), 0.0, sin(its.x))
		var goal := foot + out * _round + Vector3.UP * (its.y + BOBS * sin(_whirled * 5.0 + n * 2.0))
		var ground := Matter.current.ray(goal + Vector3.UP * 1.5, goal + Vector3.DOWN * 1.2, Matter.GROUND, [mound.get_rid()])
		if ground:
			goal.y = maxf(goal.y, ground.position.y + thing.half_size() * 0.6)
		thing.global_position = (thing.global_position + middle).lerp(goal, share if share < 1.0 else 1.0) - middle
		var leans := Basis(out.cross(Vector3.UP), -LEANS_OUT * share) * Basis(Vector3.UP, -its.x)
		thing.global_basis = thing.global_basis.orthonormalized().slerp(leans, clampf(delta * 9.0, 0.0, 1.0))
	_keep_off(mound.rider, delta)


## Nobody comes near: the wind of it holds them off.
func _keep_off(someone: Player, delta: float) -> void:
	if someone == null:
		return
	var off := someone.global_position - global_position
	var flat := Vector3(off.x, 0.0, off.z)
	if absf(off.y) < WHIRLS_AT.y + 0.5 and flat.length() < _round + RIM and flat.length() > 0.05:
		someone.push_back(flat.normalized(), WIND * delta)

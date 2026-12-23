class_name MagnetStone
extends Node3D
## A stone that lightning has made into a magnet. It pulls every piece of iron within reach,
## one after the other, and holds on to it until its time is up. It doesn't pull through
## walls.

## Seconds from one piece to the next, and how fast each comes: slow and then fast.
const ONE_BY_ONE := 0.07
const PULLS := 30.0
const FASTEST := 10.0
const LOOKS_EVERY := 0.25
## What it pulls: iron, and no brass.
const PULLS_IRON := {"do": "push", "what": "iron"}

static var all: Array[MagnetStone] = []

## How far off it finds iron, and the most that a piece of it weighs, in kilos.
var reach := 4.0
var kilos := 40.0
var spell: LastingSpell
var mound: Mound

var _pulled: Dictionary[Thing, float] = {}
var _held: Array[Thing] = []
var _since := 0.0
var _lines: Flecks
var _going := false


## What makes this stone a magnet, or null if it is none.
static func on(stone: Mound) -> MagnetStone:
	for magnet in all:
		if magnet.mound == stone:
			return magnet
	return null


func _ready() -> void:
	all.append(self)
	_lines = Flecks.lasting("magnet", global_position, clampf(mound.wide * 1.3, 0.75, 2.0))
	add_child(_lines)
	mound.what = "magnet stone"
	spell.join(self)
	spell.ended.connect(finish)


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
	_lines.finish()
	_lines.tree_exited.connect(queue_free)


func _exit_tree() -> void:
	all.erase(self)
	_let_go()


## The stone has been moved or turned like this, and what sticks to it goes along.
func go_along(by: Transform3D) -> void:
	position = by * position
	_lines.position = position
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


func _let_go() -> void:
	for thing in _held:
		if is_instance_valid(thing):
			thing.freeze = false
			thing.sleeping = false
	_held.clear()
	_pulled.clear()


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
		_look()
	_held = _held.filter(func(thing: Variant) -> bool: return is_instance_valid(thing) and (thing as Thing).is_inside_tree())
	for thing: Variant in _pulled.keys():
		if not is_instance_valid(thing) or not (thing as Thing).is_inside_tree():
			_pulled.erase(thing)
			continue
		_pull(thing as Thing, delta)


func _look() -> void:
	var waits := 0.0
	var near := Matter.current.things.filter(func(thing: Thing) -> bool: return thing.is_inside_tree() and Reactions.takes(PULLS_IRON, thing.facts.tags) and not thing.facts.has("rooted") and thing.mass <= kilos and not _pulled.has(thing) and not _held.has(thing) and thing.middle().distance_to(global_position) < reach)
	near.sort_custom(func(one: Thing, other: Thing) -> bool: return one.middle().distance_squared_to(global_position) < other.middle().distance_squared_to(global_position))
	for thing: Thing in near:
		var wall := Matter.current.ray(thing.middle(), global_position, Matter.GROUND)
		if wall and wall.collider != mound:
			continue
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
	if flat < mound.wide + thing.half_size() * 0.5 + 0.06:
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

class_name LiveWater
extends Node3D
## Water with lightning in it. It runs through every puddle that touches this one, and iron
## that stands in it holds lightning for as long.

## Metres a second that it runs through water, and metres from one place that shows it to
## the next.
const RUNS := 6.0
const APART := 1.7
const MOST_SHOWN := 6
## Seconds between two looks at whether there is still water, and at what stands in it.
const LOOKS_EVERY := 0.4
const DRY := 0.4
## What takes lightning out of it.
const STRIKES := {"do": "strike"}
## Seconds from one arc that leaps out of it to the next.
const ARCS_EVERY := 1.6

static var all: Array[LiveWater] = []

var reach := 0.6
var big := 1.0
var spell: LastingSpell
## The water is in a tub or a sink, which never runs dry.
var in_a_tub := false
## It leaps out of the water to iron that is this near, in metres, one piece after the other.
var arcs_to := 0.0

var _pool := PackedVector3Array()
var _shown: Array[Flecks] = []
var _age := 0.0
var _since := 0.0
var _since_arc := 0.0
var _arcs := 0
var _going := false
var _glow: Glow


## Lightning goes into the water at a place. If it has some already, that stays as long.
static func make(spot: Acts.Spot, its_reach: float, seconds: float, its_big: float) -> LiveWater:
	var there := at_spot(spot.at)
	if there:
		there.spell.lasts = maxf(there.spell.lasts, seconds)
		there.spell.renew(there.spell.lasts)
		return there
	var live := LiveWater.new()
	live.reach = its_reach
	live.big = its_big
	live.in_a_tub = spot.is_on_ground() and spot.tags.has("water")
	live.spell = spot.after(seconds, "lightning")
	live.position = spot.at + Vector3.UP * 0.03
	spot.world.add_child(live)
	return live


static func at_spot(at: Vector3) -> LiveWater:
	for live in all:
		if live._going:
			continue
		if live.global_position.distance_to(at) < live.reach + 0.3:
			return live
		for place in live._pool:
			if place.distance_to(at) < 0.4:
				return live
	return null


func _ready() -> void:
	all.append(self)
	_pool = Matter.current.water.pool(global_position)
	# It shows at places that are some way apart, each as the lightning gets there.
	var places := PackedVector3Array([global_position])
	for place in _pool:
		var near := false
		for other in places:
			near = near or place.distance_to(other) < APART
		if not near and places.size() < MOST_SHOWN:
			places.append(place)
	for place in places:
		_show_at(place, place.distance_to(global_position) / RUNS)
	_glow = Glow.new(LineMarks.color("lightning"), 1.2, 4.0)
	_glow.position.y = 0.5
	_glow.flickers = true
	add_child(_glow)
	spell.join(self)
	spell.ended.connect(finish)


func _exit_tree() -> void:
	all.erase(self)


func _show_at(at: Vector3, wait: float) -> void:
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	if _going:
		return
	var shown := Flecks.lasting("live water", at + Vector3.UP * 0.02, big)
	add_child(shown)
	_shown.append(shown)


## It is plain water again.
func finish() -> void:
	if _going:
		return
	_going = true
	all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	for shown in _shown:
		shown.finish()
	create_tween().tween_callback(queue_free).set_delay(1.0)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	_age += delta
	_since += delta
	if _since < LOOKS_EVERY:
		return
	_since = 0.0
	var water := Matter.current.water
	var is_open := Matter.current.water_top(global_position) > global_position.y - 0.4
	if not is_open and not in_a_tub:
		_pool = water.pool(global_position)
		if _pool.is_empty() and _age > DRY:
			finish()
			return
	Furnishings.start_machines(global_position, reach)
	for thing in Matter.current.things:
		if thing.is_inside_tree() and Reactions.takes(STRIKES, thing.facts.tags) and _is_in(thing.global_position):
			Charge.put_in(thing, 1.0)
	_since_arc += LOOKS_EVERY
	if arcs_to > 0.0 and _since_arc > ARCS_EVERY:
		_since_arc = 0.0
		_arc()


## From where the water is nearest to it.
func _arc() -> void:
	var irons := SkyActs.iron_round(global_position, arcs_to)
	if irons.is_empty():
		return
	_arcs += 1
	var iron := irons[_arcs % irons.size()]
	var from := global_position
	for place in _pool:
		if place.distance_to(iron.global_position) < from.distance_to(iron.global_position):
			from = place
	var spot := Acts.Spot.new()
	spot.world = get_parent()
	SkyActs.jump_to(spot, from, iron, 0.75)


func _is_in(at: Vector3) -> bool:
	if at.distance_to(global_position) < reach:
		return true
	for place in _pool:
		if Vector2(place.x - at.x, place.z - at.z).length() < 0.2 and absf(place.y - at.y) < 0.4:
			return true
	return false

class_name Blow
extends RefCounted
## One blow with a blade or a club: whatever it meets on its way, and what that does. It
## looks at the tags of things, and never at their names.

enum {NOTHING, STRUCK, STOPPED}

## Things this near to the blade are hit, in metres.
const WIDE := 0.1
## A blade that is this deep in a wall stops. With less it scrapes along.
const DEEP := 0.24
## What is no higher than this over their feet is the floor to them.
const FLOOR := 0.35
## The wind of it, in m/s, and how far to the side that goes.
const WIND := 6.0
const WIND_WIDE := 0.35
## Things on furniture that are this near to where it lands come loose, in metres.
const JOLTS := 0.3
## How much weight it knocks off a table, in kg.
const KNOCKS := 0.5
## How far from it a slam is felt, in metres, and the wind of it, in m/s.
const SLAM_REACH := 1.5
const SLAM_WIND := 9.0

var strength := 1.0

var _player: Player
var _facts: Dictionary
var _move: Dictionary
## Everything it has hit already, by its instance.
var _met: Dictionary[int, bool] = {}
## What it goes through from now on.
var _past: Array[RID] = []
var _last_inner := Vector3.INF
var _last_tip := Vector3.INF
var _blade := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _blew := false
var _scraped := 0.0


func _init(player: Player, weapon: Dictionary, move: Dictionary) -> void:
	_player = player
	_facts = weapon
	_move = move
	_blade.radius = WIDE
	_query.shape = _blade
	_query.collision_mask = Matter.SMALL | Matter.BIG
	_query.exclude = [player.get_rid()]


## The weapon is here now: the hand, and the two ends of what hits. Says whether it has hit
## something, or can't get any further.
func pass_through(grip: Vector3, inner: Vector3, tip: Vector3) -> int:
	if _last_tip == Vector3.INF:
		_last_inner = inner
		_last_tip = tip
	var met := _hit_things(inner, tip)
	met = maxi(met, _hit_the_world(grip, tip))
	_wet(tip)
	if not _blew and tip.distance_to(_last_tip) > 0.02:
		_blew = true
		var way := _last_tip.direction_to(tip)
		Matter.current.blow_along(tip - way * 0.5, tip + way * 0.6, WIND_WIDE, WIND)
	_last_inner = inner
	_last_tip = tip
	return met


# --- Loose things ---------------------------------------------------------------------------

func _hit_things(inner: Vector3, tip: Vector3) -> int:
	var along := tip - inner
	_blade.height = along.length() + WIDE * 2.0
	_query.transform = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())), (inner + tip) / 2.0)
	var met := NOTHING
	for found in _player.get_world_3d().direct_space_state.intersect_shape(_query, 8):
		var thing := found.collider as Thing
		if thing == null or _met.has(thing.get_instance_id()):
			continue
		_met[thing.get_instance_id()] = true
		var at := Geometry3D.get_closest_point_to_segment(thing.middle(), inner, tip)
		_strike(thing, at.lerp(thing.middle(), 0.35), _way_at(at, inner, tip))
		met = STRUCK
	return met


## Which way that place on the blade is going.
func _way_at(at: Vector3, inner: Vector3, tip: Vector3) -> Vector3:
	var share := clampf(inner.distance_to(at) / inner.distance_to(tip), 0.0, 1.0)
	var way := inner.lerp(tip, share) - _last_inner.lerp(_last_tip, share)
	return way.normalized() if way.length() > 0.005 else _player.facing()


func _strike(thing: Thing, at: Vector3, way: Vector3) -> void:
	_chips(thing.tags(), at, -way)
	Matter.current.add_child(Flecks.burst("strikes", at, 0.8 + 0.4 * strength))
	thing.knock(at, (way + _player.facing() * 0.35 + Vector3.UP * 0.25).normalized(), _facts.push as float * strength)


# --- Walls, furniture and trees --------------------------------------------------------------

## Something in the way of its shaft stops it as well.
func _hit_the_world(grip: Vector3, tip: Vector3) -> int:
	var hit := _first_fixed(grip, tip)
	if hit.is_empty() and tip.distance_to(_last_tip) > 0.01:
		hit = _first_fixed(_last_tip, tip)
	if hit.is_empty():
		return NOTHING
	var at: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var tags := Matter.current.tags_on(hit)
	var is_floor: bool = normal.y > 0.6 and (hit.collider == Matter.current.ground_body() or at.y < _player.global_position.y + FLOOR)
	if is_floor and _move.has("slams"):
		return NOTHING
	if tags.has("glass") and _break_glass(at):
		_past.append(hit.rid)
		return STRUCK
	Furnishings.come_loose(at, JOLTS, KNOCKS * strength)
	# A scrape along a wall throws something off every so often.
	_scraped -= tip.distance_to(_last_tip)
	if _scraped <= 0.0:
		_scraped = 0.45
		_chips(tags, at, normal)
	if is_floor or Tags.most(tags, "gives") > 0.0:
		return NOTHING
	var first := not _met.has(hit.collider.get_instance_id())
	_met[hit.collider.get_instance_id()] = true
	if first:
		Matter.current.add_child(Flecks.burst("strikes", at + normal * 0.05, 0.8))
	if at.distance_to(tip) > DEEP:
		return STOPPED
	return STRUCK if first else NOTHING


## The first thing between two places that doesn't move out of the way.
func _first_fixed(from: Vector3, to: Vector3) -> Dictionary:
	var past := _past.duplicate()
	for tries in 4:
		var hit := Matter.current.ray(from, to, Matter.GROUND | Matter.BIG, past)
		if hit.is_empty() or not hit.collider is Thing:
			return hit
		past.append(hit.rid)
	return {}


func _break_glass(at: Vector3) -> bool:
	for leaf in DoorsAndWindows.panes_near(at, 0.0):
		leaf.building.break_pane(leaf, at + _player.facing())
		return true
	return false


## The first time that its tip goes into the sea or the tarn.
func _wet(tip: Vector3) -> void:
	if _met.has(0) or tip.y > Matter.current.water_top(tip):
		return
	_met[0] = true
	Matter.current.add_child(Flecks.burst("splash", tip, 0.7))


## What it is made of says what flies off it, and drops do if it is wet.
func _chips(tags: Array, at: Vector3, out: Vector3) -> void:
	var what := Tags.chips(tags)
	if what:
		Matter.current.add_child(Flecks.burst(what, at, 0.7 + 0.5 * strength, out))
	if tags.has("wet"):
		Matter.current.add_child(Flecks.burst("splash", at, 0.4 + 0.3 * strength))


# --- Slams ----------------------------------------------------------------------------------

## The head of it comes down on the ground, and everything round there feels it.
func slam(head: Vector3) -> void:
	var from := Vector3(head.x, maxf(head.y, _player.global_position.y) + 0.5, head.z)
	var hit := _first_fixed(from, from + Vector3.DOWN * 1.6)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position
	var tags := Matter.current.tags_on(hit)
	var force: float = _facts.push * strength
	_chips(tags, at, Vector3.UP)
	Matter.current.add_child(Flecks.burst("slam", at, 0.7 + 0.5 * strength))
	Matter.current.blow_out(at, SLAM_REACH * 1.6, SLAM_WIND * strength)
	Furnishings.come_loose(at, SLAM_REACH, KNOCKS * strength)
	for thing: Thing in Matter.current.things.duplicate():
		var away := thing.middle() - at
		if not thing.is_inside_tree() or away.length() > SLAM_REACH + thing.half_size():
			continue
		var share := 1.0 - 0.7 * clampf(away.length() / SLAM_REACH, 0.0, 1.0)
		if away.length() < 0.45 + thing.half_size() * 0.5 and not _met.has(thing.get_instance_id()):
			_strike(thing, thing.middle(), (away.normalized() + Vector3.UP).normalized())
		elif thing.facts.has("rooted"):
			thing.rock(Vector3(away.x, 0, away.z).normalized(), force * share * 0.5)
		elif not thing.freeze:
			# The ground jumps under it.
			thing.sleeping = false
			thing.apply_central_impulse((Vector3(away.x, 0, away.z).normalized() + Vector3.UP * 1.6) * minf(force * 0.35, 2.2 * thing.mass) * share)

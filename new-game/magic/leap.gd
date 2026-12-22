class_name Leap
extends Node3D
## A spell that goes on once it has done its work. It jumps in an arc to the
## nearest thing of the same name, then to the next, a little higher every time.
## If it landed on no thing, it hops on over the ground the way it was going.

const REACH := 10.0
const MOST := 24
## Seconds to a jump.
const EVERY := 0.35
## Over open ground: metres to a hop, and how many hops.
const HOPS := {
	"fire": [1.6, 5], "water": [1.9, 5], "earth": [1.7, 5], "wind": [3.2, 4], "spirit": [2.4, 3], "barrier": [1.9, 3], "nature": [2.6, 5],
	"water+rest": [2.6, 5], "earth+rise": [1.5, 5], "earth+part": [7.0, 2], "wind+push": [7.0, 3], "wind+rise": [2.6, 3], "nature+rise": [3.4, 2],
}
## Wisps, bolts, whirlwinds and the like stay what they are, and only their
## element goes on.
const GOES_ON_PLAIN := ["fire+rest", "fire+push", "water+push", "wind+pull"]

var _casting: Casting
var _sign := ""
## The name of the things it goes to, or "" over open ground.
var _name := ""
var _done: Array[int] = []
## The mounds and pillars it has raised, which it goes over.
var _raised: Array[RID] = []
var _at := Vector3.ZERO
var _way := Vector3.FORWARD
var _count := 0


func _init(casting: Casting, at: Vector3) -> void:
	_casting = casting
	_at = at
	_sign = casting.sign_name
	if casting.spell + "+" + _sign in GOES_ON_PLAIN or _sign == "pull" and casting.thing == null:
		_sign = ""
	if casting.thing:
		_name = casting.thing.facts.name
		for thing in casting.things:
			_done.append(thing.get_instance_id())
	var from: Vector3 = casting.target.get("from", casting.caster.player.global_position)
	var way := (at - from) * Vector3(1, 0, 1)
	_way = way.normalized() if way.length() > 0.3 else casting.caster.player.facing()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_step_over(_casting)
	await get_tree().create_timer(EVERY).timeout
	while _count < MOST:
		var there := await _next()
		if there.is_empty() or _casting.is_full():
			break
		_count += 1
		var goal: Vector3 = there.things[0].middle() if there.things else there.at
		await _jump(goal)
		if there.things and not is_instance_valid(there.things[0]):
			continue
		var next := _casting.again(there, _sign)
		SpellEffects.begin(next)
		_step_over(next)
		_at = goal
	queue_free()


func _step_over(casting: Casting) -> void:
	if casting.piece is CollisionObject3D:
		_raised.append((casting.piece as CollisionObject3D).get_rid())


## What it goes to next, from SpellBook.target. Empty when there is no more.
func _next() -> Dictionary:
	if _name:
		var thing := _nearest()
		if thing == null:
			return {}
		_done.append(thing.get_instance_id())
		var found := SpellBook.target(_casting.spell, _sign, Aim.at(thing.middle(), _at, thing), _casting.caster.market)
		return found if found.has("label") else await _next()
	var hop: Array = HOPS.get(_casting.spell + "+" + _sign, HOPS.get(_casting.spell, [2.0, 3]))
	if _count >= int(hop[1]) * _casting.manner.count("leap"):
		return {}
	if _sign == "part":
		return await _next_wall()
	var goal := _at + _way * float(hop[0])
	if _sign == "push":
		# A gust begins where the last one ended.
		goal += _way * SpellBook.REACH
	var there := SpellBook.target(_casting.spell, _sign, Aim.at(_ground(goal), _at if _sign != "push" else _at + _way * float(hop[0]), null, _raised), _casting.caster.market)
	# Something stands in the way.
	var too_near := there.has("at") and _at.distance_to(there.at) < float(hop[0]) * 0.4
	return {} if there.has("why") or too_near else there


## The next wall behind the one that has just opened.
func _next_wall() -> Dictionary:
	var opening: Opening = Opening.all.back() if Opening.all else null
	while is_instance_valid(opening) and not opening.is_through:
		await get_tree().physics_frame
	if not is_instance_valid(opening):
		return {}
	var beyond := opening.far_side()
	var there := SpellBook.target("earth", "part", Aim.at(beyond + opening.global_basis.z * SpellBook.REACH + Vector3.UP * 1.2, beyond), _casting.caster.market)
	return there if there.has("label") else {}


func _nearest() -> Thing:
	var best: Thing = null
	var least := REACH * _casting.manner.count("leap")
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.facts.name != _name or thing.get_instance_id() in _done:
			continue
		var away := thing.middle().distance_to(_at)
		if away < least and _is_open(thing.middle()):
			least = away
			best = thing
	return best


## Over a wall is fine, but not through a roof.
func _is_open(there: Vector3) -> bool:
	var top := _top(there)
	return Matter.current.ray(_at + Vector3.UP * 0.1, top, Matter.GROUND).is_empty() and Matter.current.ray(top, there, Matter.GROUND).is_empty()


## The highest point on the way there.
func _top(there: Vector3) -> Vector3:
	return (_at + there) / 2.0 + Vector3.UP * minf(0.5 + _at.distance_to(there) * 0.24 + 0.12 * _count, 4.0)


func _ground(there: Vector3) -> Vector3:
	var hit := Matter.current.ray(there + Vector3.UP * 2.6, there + Vector3.DOWN * 6.0, Matter.GROUND | Matter.BIG)
	return hit.position if hit else there


func _jump(to: Vector3) -> void:
	var from := _at
	var comet := Comet.new(_casting.spell, 0.075)
	comet.position = from
	add_child(comet)
	var top := _top(to)
	var since := [0.0]
	var fly := create_tween()
	fly.tween_method(func(t: float) -> void:
		comet.global_position = from.bezier_interpolate(from.lerp(top, 1.3), to.lerp(top, 1.3), to, t)
		if t - since[0] > 0.18:
			since[0] = t
			comet.shed(), 0.0, 1.0, maxf(EVERY, from.distance_to(to) / 24.0))
	await fly.finished
	var tones: Array = Comet.TONES[_casting.spell]
	_casting.caster.add_child(Shapes.sparks(to, tones[1], 12, 2.4, 0.45, 0.032, 4.0))
	comet.queue_free()

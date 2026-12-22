class_name PastSteps
extends Node
## Remembers where somebody has walked in the last few minutes, and where their feet have
## come down, for spells of light and dark to show. The detective has one, and anybody
## else who walks the town can have one too.

const EVERY := 0.1
## Five minutes.
const MOST := 3000
## So many moments are forgotten at a time.
const DROPS := 600
## Anything newer than this is still "now".
const PAST := 60
## Metres between two footprints, walking and running, and from each to the line they
## walk.
const STRIDE := 0.66
const RUNS := 1.3
const BESIDE := 0.1
## Further than this in one moment is no step.
const LEAPS := 1.5
## Slower than this they stand, in metres a second, and so many moments of that are enough
## to show that they did.
const STANDS := 0.25
const WAITS := 8
## How many of their last footprints mud leaves alone, and how many moments back it goes
## for the others.
const FRESH := 2
const FILLED := 40

static var all: Array[PastSteps] = []

@export var player: Player

var spots := PackedVector3Array()
var turns := PackedFloat32Array()
var speeds := PackedFloat32Array()
## Their footprints, and the moment that each one was made. The left ones are the odd
## ones in `sides`.
var footprints: Array[Transform3D] = []
var moments := PackedInt32Array()
var sides := PackedByteArray()

var _since := 0.0
var _gone := 0.0
var _side := 0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_since += delta
	if _since < EVERY:
		return
	_since = 0.0
	if spots.size() >= MOST + DROPS:
		_forget()
	spots.append(player.global_position)
	turns.append(player.model.global_rotation.y)
	speeds.append(Vector2(player.velocity.x, player.velocity.z).length())
	if spots.size() > 1:
		_step(spots.size() - 1)


## Drops a minute at a time, not one step at a time.
func _forget() -> void:
	spots = spots.slice(DROPS)
	turns = turns.slice(DROPS)
	speeds = speeds.slice(DROPS)
	var first := moments.bsearch(DROPS)
	footprints = footprints.slice(first)
	sides = sides.slice(first)
	moments = moments.slice(first)
	for n in moments.size():
		moments[n] -= DROPS


## Leaves a footprint once they have gone far enough for one.
func _step(moment: int) -> void:
	var way := spots[moment] - spots[moment - 1]
	if way.length() > LEAPS or not player.is_on_floor():
		_gone = STRIDE
		return
	_gone += Vector2(way.x, way.z).length()
	if way.length() < 0.01 or _gone < lerpf(STRIDE, RUNS, clampf(speeds[moment] / Player.RUN_SPEED, 0.0, 1.0)):
		return
	_gone = 0.0
	_side = 1 - _side
	var turn := Basis(Vector3.UP, turns[moment])
	var spot := spots[moment] - turn.x * BESIDE * (1.0 if _side == 1 else -1.0)
	var ground := Matter.current.ray(spot + Vector3.UP * 0.4, spot + Vector3.DOWN * 0.5, Matter.GROUND)
	if ground:
		Matter.current.water.tread(ground.position, turn, _side)
	if ground and ground.collider is StaticBody3D and not ground.collider is AnimatableBody3D:
		footprints.append(Transform3D(Shapes.upright_on(ground.normal) * turn, ground.position + ground.normal * 0.02))
		moments.append(moment)
		sides.append(_side)


## Mud runs into the ones they have made since it began to go round them, all but the last
## few. Nobody can find those again.
func fill_in() -> void:
	for n in range(footprints.size() - 1 - FRESH, -1, -1):
		if moments[n] < spots.size() - FILLED:
			break
		footprints.remove_at(n)
		moments.remove_at(n)
		sides.remove_at(n)


## The moment they last passed this close to a spot, or -1.
func find(at: Vector3, within: float) -> int:
	var those := passes(at, within, 1)
	return those[0] if those else -1


## Every time they passed this close to a spot, as the moment they were nearest to it, the
## newest first.
func passes(at: Vector3, within: float, most := 100) -> PackedInt32Array:
	var those := PackedInt32Array()
	var best := -1
	var least := within
	for n in range(spots.size() - PAST, -1, -1):
		var away := spots[n].distance_to(at)
		if away < least:
			least = away
			best = n
		elif best >= 0 and away > within:
			those.append(best)
			if those.size() >= most:
				return those
			best = -1
			least = within
	if best >= 0:
		those.append(best)
	return those


## Every time that they went from one side of this line to the other, the newest first.
func crossings(from: Vector3, to: Vector3) -> PackedInt32Array:
	var those := PackedInt32Array()
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for n in range(spots.size() - PAST, 0, -1):
		var one := Vector2(spots[n - 1].x, spots[n - 1].z)
		var other := Vector2(spots[n].x, spots[n].z)
		if one.distance_squared_to(other) > LEAPS * LEAPS:
			continue
		var there: Variant = Geometry2D.segment_intersects_segment(a, b, one, other)
		if there == null:
			continue
		# It has to pass between their feet and the top of their hat.
		var high := lerpf(from.y, to.y, a.distance_to(there) / maxf(a.distance_to(b), 0.01)) - spots[n].y
		if high > -0.2 and high < 2.0:
			those.append(n)
	return those


## What they did round one moment, without the time that they only stood there: so many
## moments before it and so many after it. It ends where somebody or something has put them
## somewhere else.
func round_about(moment: int, before: int, after: int) -> PackedInt32Array:
	var those := PackedInt32Array([moment])
	var stood := 0
	for n in range(moment - 1, -1, -1):
		if those.size() > before or spots[n].distance_to(spots[n + 1]) > LEAPS:
			break
		stood = 0 if speeds[n] > STANDS else stood + 1
		if stood < WAITS:
			those.append(n)
	those.reverse()
	var most := those.size() + after
	stood = 0
	for n in range(moment + 1, spots.size() - 5):
		if those.size() >= most or spots[n].distance_to(spots[n - 1]) > LEAPS:
			break
		stood = 0 if speeds[n] > STANDS else stood + 1
		if stood < WAITS:
			those.append(n)
	return those


func seconds_ago(moment: int) -> int:
	return int((spots.size() - moment) * EVERY)

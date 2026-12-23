class_name LastingSpell
extends Node
## Something a spell left that goes on for a while. Each one shows as a dial at the top of
## the screen, and tapping the dial ends it.

signal ended

## More pieces than this in the world, and the oldest spell ends.
const MOST_PIECES := 40
## More spells than this that never end by themselves, and the oldest ends.
const MOST_ENDLESS := 12

static var all: Array[LastingSpell] = []

## The element that it is of, for its dial.
var element := ""
## Seconds, or INF for one that never ends by itself.
var lasts := 20.0

var _pieces: Array[Node] = []
var _time := 0.0
var _stopped := false


func _enter_tree() -> void:
	all.append(self)
	var endless := all.filter(func(other: LastingSpell) -> bool: return other.lasts == INF)
	if endless.size() > MOST_ENDLESS:
		endless[0].stop()


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	var had := not _pieces.is_empty()
	_pieces = _pieces.filter(func(piece: Variant) -> bool: return is_instance_valid(piece) and not piece.is_queued_for_deletion())
	if _stopped or _time >= lasts or had and _pieces.is_empty():
		set_physics_process(false)
		ended.emit()
		queue_free()


## This belongs to it. Once everything that does is gone, so is the spell.
func join(piece: Node) -> void:
	_pieces.append(piece)
	var going := all.filter(func(other: LastingSpell) -> bool: return not other._stopped)
	var count := going.reduce(func(sum: int, other: LastingSpell) -> int: return sum + other._pieces.size(), 0) as int
	for other: LastingSpell in going:
		if count <= MOST_PIECES or other == self:
			break
		count -= other._pieces.size()
		other.stop()


## A piece that went by another clock goes by this one from now on. `over` is what it does when
## its time is up.
func take_over(piece: Node, before: LastingSpell, over: Callable) -> void:
	if before == self:
		return
	join(piece)
	ended.connect(over)
	if is_instance_valid(before):
		before.ended.disconnect(over)
		before.part(piece)


func part(piece: Node) -> void:
	_pieces.erase(piece)
	if _pieces.is_empty():
		stop()


## Seconds left.
func left() -> float:
	return maxf(lasts - _time, 0.0)


## Gives some of its time back.
func renew(seconds: float) -> void:
	_time = maxf(_time - seconds, 0.0)


func stop() -> void:
	_stopped = true

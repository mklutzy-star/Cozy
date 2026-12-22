class_name LastingSpell
extends Node
## A spell that goes on for a while. Some last as long as their paper does: pull
## the paper away, wet it or burn it, and the spell ends. Each one shows as a
## dial at the top of the screen, and tapping the dial ends it.

signal ended

## More pieces than this in the world, and the oldest spell ends.
const MOST_PIECES := 40
## More spells than this that are pinned to their paper, and the oldest ends.
const MOST_KEPT := 12

static var all: Array[LastingSpell] = []

## What is in it, if it comes from a page of the book.
var ball: Ball
## Element and sign, such as "fire" and "rest".
var spell := ""
var sign_name := ""
var manner: Manner
## The paper that keeps it going, if it has one.
var sheet: Thing
var skin: ShaderMaterial
## INF for one that has no end but its paper's.
var lasts := 20.0
## Seconds at the end over which the drawing fades, leaving holes.
var fades_over := 3.0
## The seal whose ring burns down like a fuse while it goes on.
var fuse: Seal
## What it does all the time, called with the seconds since the last time.
var work: Array[Callable] = []

var _pieces: Array[Node] = []
var _time := 0.0
var _stopped := false


func _enter_tree() -> void:
	all.append(self)
	var kept := all.filter(func(other: LastingSpell) -> bool: return other.lasts == INF)
	if kept.size() > MOST_KEPT:
		kept[0].stop()


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	var had := not _pieces.is_empty()
	_pieces = _pieces.filter(func(piece: Variant) -> bool: return is_instance_valid(piece) and not piece.is_queued_for_deletion())
	var papered := sheet == null and skin == null or is_instance_valid(sheet) and sheet.spell_on
	if papered and not _stopped and _time < lasts and (_pieces or not had):
		if skin:
			skin.set_shader_parameter("spent", clampf((_time - lasts + fades_over) / fades_over, 0.0, 1.0))
		if is_instance_valid(fuse):
			fuse.burn_down(left() / lasts)
		for job in work:
			job.call(delta)
		return
	_end()


func _end() -> void:
	set_physics_process(false)
	if skin:
		skin.set_shader_parameter("spent", 1.1)
	if is_instance_valid(sheet):
		sheet.end_spell()
		sheet.collision_layer = Matter.SMALL
	if is_instance_valid(fuse):
		fuse.leave(0.4)
	if manner:
		manner.over = true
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


func part(piece: Node) -> void:
	_pieces.erase(piece)
	if _pieces.is_empty():
		stop()


## How many pieces it has in the world.
func count_pieces() -> int:
	return _pieces.size()


## Seconds left.
func left() -> float:
	return maxf(lasts - _time, 0.0)


## It goes on for this long from now, if it didn't already.
func at_least(seconds: float) -> void:
	lasts = maxf(lasts, _time + seconds)


## Gives some of its time back.
func renew(seconds: float) -> void:
	_time = maxf(_time - seconds, 0.0)


func stop() -> void:
	_stopped = true

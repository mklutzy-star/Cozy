class_name InkMark
extends Node2D
## One element or symbol on a page of the book. It slides to wherever it belongs, and
## the quill inks it in a moment.

## Half its size as it is drawn here. Its scale does the rest.
const REACH := 40.0
const TAKES := 0.28

var id := ""
## Where it was put down, in rings from the middle, y down. It is at `at` for as long
## as another one needs the room.
var home := Vector2.ZERO
var at := Vector2.ZERO
## Half its size, in rings, and how many pixels a ring is.
var half := 0.13
var unit := 200.0
## How much of it is inked, from 0 to 1. The rest is still in red print.
var inked := 1.0
var inking := false
## It hangs over the page, above the finger that carries it.
var held := false
var is_pale := false
## Where the quill is while it is inking this.
var pen := Vector2.ZERO

var _lift := 0.0
var _clear := 1.0
var _going := false


func _init(its_id := "", place := Vector2.ZERO) -> void:
	id = its_id
	at = place
	home = place
	use_parent_material = true


## Goes straight to where it belongs.
func settle() -> void:
	position = at * unit
	rotation = turned(id, at)
	scale = Vector2.ONE * half * unit / REACH


func ink() -> void:
	inked = 0.0
	inking = true


## Its ink fades from the page.
func fade() -> void:
	_going = true


## The eight sides are counted clockwise, from 0 for the top.
static func side(place: Vector2) -> int:
	return wrapi(roundi(atan2(place.x, -place.y) / (PI / 4.0)), 0, 8)


## How it is turned at this place. Some point away from the middle, and Pull at it, so
## that anyone can see which way they go.
static func turned(symbol: String, place: Vector2) -> float:
	match PageMarks.facts(symbol).get("points", ""):
		"out": return side(place) * PI / 4.0
		"in": return side(place) * PI / 4.0 + PI
	return 0.0


## Whether it matters which side of the page it is on.
static func has_side(symbol: String) -> bool:
	return symbol == "spread" or PageMarks.facts(symbol).get("points", "") == "out"


func _process(delta: float) -> void:
	var soft := 1.0 - exp(-(38.0 if held else 20.0) * delta)
	position = position.lerp(at * unit, soft)
	rotation = lerp_angle(rotation, turned(id, at), 1.0 - exp(-22.0 * delta))
	var lift := move_toward(_lift, 1.0 if held else 0.0, delta * 8.0)
	scale = scale.lerp(Vector2.ONE * half * unit / REACH * (1.0 + 0.16 * lift), soft)
	if lift != _lift:
		_lift = lift
		queue_redraw()
	if inking:
		inked = minf(inked + delta / TAKES, 1.0)
		inking = inked < 1.0
		queue_redraw()
	if _going:
		_clear -= delta * 5.0
		if _clear <= 0.0:
			queue_free()
	modulate.a = maxf(_clear, 0.0) * (0.35 if is_pale else 1.0)


func _draw() -> void:
	var lines := PageMarks.strokes(id)
	if _lift > 0.0:
		# Its shadow on the page falls to the lower right, whichever way it is turned.
		BookPrint.strokes(self, lines, Vector2(7, 11).rotated(-rotation) * _lift, REACH, Color(BookPrint.BLACK, 0.2 * _lift), 9.0)
	if inked < 1.0:
		BookPrint.strokes(self, lines, Vector2.ZERO, REACH, Color(BookPrint.RED, 1.0 - inked), 8.0)
	if inked > 0.0:
		pen = BookPrint.quill(self, lines, REACH, Hud.INK, inked)

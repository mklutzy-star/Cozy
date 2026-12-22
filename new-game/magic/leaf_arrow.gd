class_name LeafArrow
extends TouchZone
## A printer's hand at the foot of a leaf. It points to the next one, or back.

signal tapped(way: int)

const WIDE := 72.0

var _way := 1
var _pressed := false


func _init(way := 1) -> void:
	super()
	_way = way
	size = Vector2(WIDE, 58)


func touch_down(_at: Vector2) -> void:
	_pressed = true
	queue_redraw()


func touch_up(at: Vector2) -> void:
	_pressed = false
	queue_redraw()
	if get_global_rect().grow(20.0).has_point(at):
		tapped.emit(_way)


func _draw() -> void:
	var nudge := 5.0 * _way if _pressed else 0.0
	BookPrint.line(self, "☞" if _way > 0 else "☜", Vector2(nudge, size.y * 0.42), size.x, 46, BookPrint.RED)

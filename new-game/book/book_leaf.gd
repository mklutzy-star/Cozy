class_name BookLeaf
extends Control
## One page of the detective's book: old paper with its number at the foot. PageTurn turns
## the one on the right.

## 0 has no number: that is the inside of a cover.
var number := 0: set = _set_number

var _is_left := false


func _init(its_number := 0, is_left := false) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	number = its_number
	_is_left = is_left


func _set_number(value: int) -> void:
	number = value
	queue_redraw()


func _draw() -> void:
	if _is_left:
		# The same paper seen from the other side.
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(BookPrint.PAGE, Rect2(Vector2.ZERO, size), Rect2(0, 0, 102, 128))
	draw_set_transform(Vector2.ZERO)
	if number > 0:
		BookPrint.line(self, str(number), Vector2(0, size.y - 24.0), size.x, 18, Color(BookPrint.BLACK, 0.62))

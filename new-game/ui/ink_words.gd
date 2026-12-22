class_name InkWords
extends TouchZone
## A line of red print on a page that can be tapped.

signal pressed

var text := "": set = _set_text

var _down := false


func _set_text(value: String) -> void:
	text = value
	queue_redraw()


func touch_down(_at: Vector2) -> void:
	_down = true
	queue_redraw()


func touch_up(at: Vector2) -> void:
	_down = false
	queue_redraw()
	if get_global_rect().grow(16.0).has_point(at):
		pressed.emit()


func _draw() -> void:
	BookPrint.line(self, text, Vector2(4.0 if _down else 0.0, size.y / 2.0), size.x, 20, BookPrint.RED, BookPrint.TYPE, HORIZONTAL_ALIGNMENT_LEFT)

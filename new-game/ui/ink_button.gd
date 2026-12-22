class_name InkButton
extends RoundButton
## A round button drawn in ink on a page.

## There is nothing for it to do now, so it is only faint.
var asleep := false: set = _set_asleep


func _set_asleep(value: bool) -> void:
	if asleep != value:
		asleep = value
		queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var ink := Color(BookPrint.BLACK, 0.32 if asleep else 1.0)
	draw_circle(middle, middle.x - 1.0, ink if down else Color("f4ead0"), true, -1.0, true)
	draw_arc(middle, middle.x - 2.0, 0, TAU, 48, ink, 2.4, true)
	draw_arc(middle, middle.x - 7.0, 0, TAU, 48, Color(ink, ink.a * 0.45), 1.3, true)
	BookPrint.line(self, text, Vector2(8, middle.y), size.x - 16.0, 21, Color("f4ead0") if down else ink)

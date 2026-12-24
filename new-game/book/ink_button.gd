class_name InkButton
extends RoundButton
## A round button drawn in ink on a page.


func _draw() -> void:
	var middle := size / 2.0
	draw_circle(middle, middle.x - 1.0, BookPrint.BLACK if down else Color("f4ead0"), true, -1.0, true)
	draw_arc(middle, middle.x - 2.0, 0, TAU, 48, BookPrint.BLACK, 2.4, true)
	draw_arc(middle, middle.x - 7.0, 0, TAU, 48, Color(BookPrint.BLACK, 0.45), 1.3, true)
	BookPrint.line(self, text, Vector2(8, middle.y), size.x - 16.0, 21, Color("f4ead0") if down else BookPrint.BLACK)

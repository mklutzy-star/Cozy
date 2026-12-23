class_name BookLeaf
extends Control
## One leaf on the right side of the book of marks, with a sheet to put a line together
## on. PageTurn turns it.

## Room at the foot for the number and the printer's hands.
const FOOT := 50.0

var sheet: LineSheet
var number := 1


func _init(page: BookPages.Page = null, its_number := 1) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	number = its_number
	sheet = LineSheet.new(page)
	sheet.number = number
	sheet.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(sheet)


## The sheet takes the whole page.
func lay_out() -> void:
	sheet.position = Vector2.ZERO
	sheet.size = size
	sheet.whole = Rect2(Vector2.ZERO, size)
	sheet.lay_out()


func _draw() -> void:
	draw_texture_rect_region(BookPrint.PAGE, Rect2(Vector2.ZERO, size), Rect2(0, 0, 102, 128))

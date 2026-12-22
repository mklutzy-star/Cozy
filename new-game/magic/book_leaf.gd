class_name BookLeaf
extends Control
## One leaf on the right side of the book of marks, with a sheet to put a spell
## together on. PageTurn turns it.

## Room at the foot for the number and the printer's hands.
const FOOT := 50.0

var sheet: PageSheet
var number := 1

var _print := Control.new()


func _init(page: BookPages.Page = null, its_number := 1) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	number = its_number
	sheet = PageSheet.new(page)
	for part: Control in [_print, sheet]:
		part.texture_filter = TEXTURE_FILTER_LINEAR
		add_child(part)
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	_print.use_parent_material = true
	_print.draw.connect(_draw_print)


## The ring goes under the words, as large as the page allows. `words` is where those
## end, and `in_the_way` are the buttons.
func lay_out(words := 116.0, in_the_way: Array[Rect2] = []) -> void:
	_print.size = size
	var side := minf(size.x * 1.05, size.y - 120.0)
	sheet.position = Vector2((size.x - side) / 2.0, size.y - side - (size.y - 112.0 - side) / 2.0)
	sheet.size = Vector2.ONE * side
	sheet.whole = Rect2(-sheet.position, size)
	var those: Array[Rect2] = []
	for thing in in_the_way:
		those.append(Rect2(thing.position - sheet.position, thing.size))
	sheet.set_room(Rect2(Vector2(4, words) - sheet.position, Vector2(size.x - 8.0, size.y - words - FOOT * 0.6)), those)
	_print.queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(BookPrint.PAGE, Rect2(Vector2.ZERO, size), Rect2(0, 0, 102, 128))


func _draw_print() -> void:
	var middle := sheet.position + sheet.size / 2.0
	var ring := sheet.unit()
	var faint := Color(BookPrint.BLACK, 0.62)
	BookPrint.line(_print, "ahead", Vector2(0, middle.y - ring * 1.5), size.x, 19, faint, BookPrint.HAND)
	BookPrint.line(_print, "back to you", Vector2(0, middle.y + ring * 1.47), size.x, 19, faint, BookPrint.HAND)
	BookPrint.line(_print, str(number), Vector2(0, size.y - 13.0), size.x, 18, faint)

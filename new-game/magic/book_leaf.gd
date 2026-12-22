class_name BookLeaf
extends Control
## One leaf on the left side of the book of marks. SpellsLeaf and SymbolsLeaf
## print something on it. PageTurn turns it.

const PAGE := preload("res://magic/book/page.png")
## Room beside the print, on the outside and by the spine.
const SIDE := 20.0
const GUTTER := 38.0
## Where the space under the heading starts.
const HEAD := 104.0

## Its place in the book, so that it turns the right way.
var order := 0
var _heading := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	put(_heading)
	_heading.draw.connect(_draw_heading)
	resized.connect(_lay_out)


## Puts something on the leaf, so that it turns with it.
func put(part: Control) -> void:
	part.mouse_filter = MOUSE_FILTER_IGNORE
	part.texture_filter = TEXTURE_FILTER_LINEAR
	part.use_parent_material = true
	add_child(part)


## How wide the print can be.
func width() -> float:
	return size.x - SIDE - GUTTER


## The leaf's heading, and a line under it: [heading, line].
func _words() -> Array[String]:
	return ["", ""]


func _lay_out() -> void:
	_heading.size = size
	_heading.queue_redraw()


func _draw() -> void:
	# The shadow of its edge on the leaf below.
	var dark := Color(PageTurn.SHADOW, 0.42)
	var clear := Color(PageTurn.SHADOW, 0.0)
	draw_primitive([Vector2(-11, 5), Vector2.ZERO, Vector2(0, size.y), Vector2(-11, size.y)], [clear, dark, dark, clear], [])
	print_paper(self, Rect2(Vector2.ZERO, size))
	draw_line(Vector2(1, 0), Vector2(1, size.y), Color("a98d5c"), 2.0)


## Paper for the left side. It is the right page's turned upside down, so that the
## stains aren't in the same places.
static func print_paper(on: CanvasItem, where: Rect2, light := Color.WHITE) -> void:
	var across := Vector2(where.size.x, 0)
	on.draw_primitive([where.position, where.position + across, where.end, where.end - across], [light, light, light, light],
		[Vector2.ONE, Vector2(0, 1), Vector2.ZERO, Vector2(1, 0)], PAGE)


func _draw_heading() -> void:
	var words := _words()
	BookPrint.line(_heading, words[0], Vector2(SIDE, 36), width(), 34)
	BookPrint.line(_heading, words[1], Vector2(SIDE, 69), width(), 20, BookPrint.BLACK, BookPrint.HAND)
	# A printer's rule, with a diamond in the middle.
	var middle := Vector2(SIDE + width() / 2.0, HEAD - 14.0)
	for way: float in [-1.0, 1.0]:
		_heading.draw_line(middle + Vector2(13 * way, 0), middle + Vector2(size.x * 0.36 * way, 0), Color(BookPrint.BLACK, 0.7), 1.6, true)
	_heading.draw_colored_polygon([middle + Vector2(-6, 0), middle + Vector2(0, -6), middle + Vector2(6, 0), middle + Vector2(0, 6)], BookPrint.RED)

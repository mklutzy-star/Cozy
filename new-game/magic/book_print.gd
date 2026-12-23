class_name BookPrint
extends RefCounted
## How the book of marks is made: its paper, its type and its inks.

const TYPE: Font = preload("res://magic/book/fell.ttf")
const HAND: Font = preload("res://magic/book/fell_italic.ttf")
const PAGE := preload("res://magic/book/page.png")
const BLACK := Color("2b2230")
const RED := Color("a03022")
const PAPER := Color("e6d7ad")


## One line of text round a height, made smaller if it is too wide.
static func line(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while points > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width:
		points -= 1
	on.draw_string(font, at + Vector2(0, points * 0.3), text, align, width, points, color)


## A heading between two printer's rules.
static func ruled(on: CanvasItem, text: String, at: Vector2, width: float, points: int) -> void:
	line(on, text, at, width, points)
	var half := TYPE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2.0 + 16.0
	var middle := at + Vector2(width / 2.0, 0)
	for way: float in [-1.0, 1.0]:
		on.draw_line(middle + Vector2(half * way, 0), middle + Vector2(width / 2.0 * way, 0), Color(BLACK, 0.6), 1.5, true)


## The quill itself, with its point here.
static func feather(on: CanvasItem, tip: Vector2, clear := 1.0) -> void:
	var up := Vector2(0.58, -0.815)
	var side := up.orthogonal()
	var vane := PackedVector2Array()
	for place: Vector2 in [Vector2(30, 0), Vector2(44, -7), Vector2(68, -11), Vector2(92, -9), Vector2(116, -2), Vector2(110, 7), Vector2(96, 12), Vector2(84, 9), Vector2(76, 14), Vector2(56, 13), Vector2(42, 7)]:
		vane.append(tip + up * place.x + side * place.y)
	var dark := Color(BLACK, 0.75 * clear)
	on.draw_colored_polygon(vane, Color(Color("f1e9d4"), clear))
	vane.append(vane[0])
	on.draw_polyline(vane, dark, 1.6, true)
	on.draw_line(tip + up * 8.0, tip + up * 108.0, Color(Color("a98d5c"), clear), 2.6, true)
	on.draw_line(tip, tip + up * 14.0, dark, 3.2, true)

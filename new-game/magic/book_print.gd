class_name BookPrint
extends RefCounted
## How the book of marks is printed: its type, its inks and its small drawings.

const TYPE: Font = preload("res://magic/book/fell.ttf")
const HAND: Font = preload("res://magic/book/fell_italic.ttf")
const WASH := preload("res://magic/book/wash.png")
const BLACK := Color("2b2230")
const RED := Color("a03022")
const PAPER := Color("e6d7ad")
## Where the drawing sits in a row, and its ring's radius.
const PLATE := Vector2(74, 74)
const RING := 58.0


## One line of text round a height, made smaller if it is too wide.
static func line(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while points > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width:
		points -= 1
	on.draw_string(font, at + Vector2(0, points * 0.3), text, align, width, points, color)


## A paragraph from the top down. Returns where it ends.
static func lines(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	on.draw_multiline_string(font, at + Vector2(0, font.get_ascent(points)), text, align, width, points, -1, color)
	return at.y + font.get_multiline_string_size(text, align, width, points).y


## The whole drawing a spell takes: its mark, its symbol in red, and the ring.
static func plate(on: CanvasItem, middle: Vector2, ring: float, spell: String, sign_name := "", closed := true, red := RED) -> void:
	if closed:
		on.draw_arc(middle, ring, 0, TAU, 48, BLACK, ring * 0.055, true)
	if spell:
		SpellPaper.draw_mark(on, spell, middle, ring * SpellPaper.MARK, BLACK, ring * 0.065)
	if sign_name:
		strokes(on, Symbols.at(sign_name, Symbols.usual_place(sign_name)), Transform2D(0.0, middle), ring, red, ring * 0.09)


## A symbol by itself, as it looks at the top of the ring. `reach` is half its size.
static func symbol(on: CanvasItem, middle: Vector2, id: String, color: Color, reach: float, wide: float, other := false) -> void:
	strokes(on, Symbols.strokes(id, other), Transform2D(0.0, middle), reach, color, wide)


## Lines with round ends, laid out by `place` and this many times larger.
static func strokes(on: CanvasItem, lines_of_it: Array[PackedVector2Array], place: Transform2D, large: float, color: Color, wide: float) -> void:
	for stroke in lines_of_it:
		var path := PackedVector2Array()
		for point in stroke:
			path.append(place * (point * large))
		on.draw_polyline(path, color, wide, true)
		for corner in path if path.size() < 12 else PackedVector2Array([path[0], path[-1]]):
			on.draw_circle(corner, wide / 2.0, color, true, -1.0, true)


## A row of a page: the drawing on the left, and what it is beside it.
static func row(on: Control, title: String, by: String, words: String) -> void:
	var left := PLATE.x + RING + 26.0
	var width := on.size.x - left
	line(on, title, Vector2(left, 24), width, 27, BLACK, TYPE, HORIZONTAL_ALIGNMENT_LEFT)
	line(on, by, Vector2(left, 51), width, 19, RED, HAND, HORIZONTAL_ALIGNMENT_LEFT)
	lines(on, words, Vector2(left, 65), width, 19)


## A spot of watercolour for behind a drawing.
static func wash(reach: float) -> TextureRect:
	var spot := TextureRect.new()
	spot.texture = WASH
	spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot.size = Vector2.ONE * reach * 2.0
	spot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.show_behind_parent = true
	spot.use_parent_material = true
	return spot

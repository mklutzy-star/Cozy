class_name BookPrint
extends RefCounted
## How the detective's book is made: its paper, its type and its inks.

const TYPE: Font = preload("res://book/fell.ttf")
const HAND: Font = preload("res://book/fell_italic.ttf")
const PAGE := preload("res://book/page.png")
const BLACK := Color("2b2230")
const RED := Color("a03022")


## One line of text round a height, made smaller if it is too wide.
static func line(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while points > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width:
		points -= 1
	on.draw_string(font, at + Vector2(0, points * 0.3), text, align, width, points, color)

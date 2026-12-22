class_name ModifierCard
extends SymbolCard
## A symbol that changes one thing about any spell. Where there are two ways to
## draw it, the other one is printed small underneath.

signal taken_off(card: ModifierCard)

const LEFT := 72.0
const MIDDLE := Vector2(35, 35)
## The minus sign that takes one off the page again.
const MINUS := Vector2(-22, 20)
const MINUS_REACH := 34.0

## How many of it are on the page.
var count := 0: set = _set_count


func _set_count(value: int) -> void:
	if value != count:
		count = value
		queue_redraw()


func _minus() -> Vector2:
	return Vector2(size.x, 0) + MINUS


func touch_up(at: Vector2) -> void:
	if count > 0 and not _dragging and (_from - global_position).distance_to(_minus()) < MINUS_REACH:
		_pressed = false
		queue_redraw()
		taken_off.emit(self)
	else:
		super(at)


func _draw() -> void:
	var facts := Symbols.facts(id)
	var pale := 0.0 if id in Symbols.READY else 0.62
	var black := BookPrint.BLACK.lerp(BookPrint.PAPER, pale)
	var red := BookPrint.RED.lerp(BookPrint.PAPER, pale)
	var large := 1.2 if _pressed else 1.0
	BookPrint.symbol(self, MIDDLE, id, red, 25.0 * large, 5.0 * large)
	if facts.has("other_way"):
		BookPrint.symbol(self, MIDDLE + Vector2(0, 46), id, black.lerp(BookPrint.PAPER, 0.35), 9.0, 2.0, true)
	var width := size.x - LEFT - 8.0
	BookPrint.line(self, facts.name, Vector2(LEFT, 18), width - 44.0, 25, black, BookPrint.TYPE, HORIZONTAL_ALIGNMENT_LEFT)
	var under := BookPrint.lines(self, facts.does, Vector2(LEFT, 32), width, 17, black)
	if facts.has("example") and size.y > 140.0:
		BookPrint.lines(self, facts.example, Vector2(LEFT, under + 3.0), width, 17, red, BookPrint.HAND)
	if count > 0:
		if count > 1:
			var after := BookPrint.TYPE.get_string_size(facts.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
			BookPrint.line(self, "×%d" % count, Vector2(LEFT + after + 6.0, 18), 40, 23, BookPrint.RED, BookPrint.TYPE, HORIZONTAL_ALIGNMENT_LEFT)
		draw_circle(_minus(), 14.0, Color("f4ead0"), true, -1.0, true)
		draw_arc(_minus(), 13.0, 0, TAU, 32, BookPrint.RED, 2.0, true)
		draw_line(_minus() - Vector2(7, 0), _minus() + Vector2(7, 0), BookPrint.RED, 3.0)

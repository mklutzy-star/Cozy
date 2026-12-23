class_name MarksLeaf
extends Control
## The left page of the book. It has the thirteen marks there are, in the order a line
## takes them: how it goes, then the elements, then how much.

signal chosen(id: String)
signal lifted(id: String, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

const SIDE := 20.0
## Room by the spine.
const GUTTER := 34.0
## The three groups: [kind, heading, how tall a row of it is, how many go in a row]. Up to
## four stand in one row even if that is more.
const GROUPS := [["how", "First, how it goes", 126.0, 3], ["element", "Then the elements", 136.0, 4], ["more", "Then, how much", 126.0, 3]]
## Room for a heading, and under each group.
const HEADING := 40.0
const UNDER := 12.0
## The page is laid out for this height. What a taller one has more goes between the
## groups.
const TALL := 760.0

var _cards: Dictionary[String, MarkCard] = {}
var _print := Control.new()
## Where each heading is, from the top.
var _headings: Array[float] = []
var _foot := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	_print.texture_filter = TEXTURE_FILTER_LINEAR
	_print.draw.connect(_draw_print)
	add_child(_print)
	for id in LineMarks.ids():
		var card := MarkCard.new(id)
		card.texture_filter = TEXTURE_FILTER_LINEAR
		card.chosen.connect(chosen.emit)
		card.lifted.connect(lifted.emit)
		card.dragged.connect(dragged.emit)
		card.dropped.connect(dropped.emit)
		_cards[id] = card
		add_child(card)
	resized.connect(_lay_out)


## Marks that would change nothing on this line are faint. A how never is, because it
## takes the place of the one that is there.
func show_for(line: SpellLine, places: int) -> void:
	var marks := SpellLine.tidied(line.marks)
	for id in _cards:
		_cards[id].is_faint = not SpellLine.is_how(id) and (marks.size() >= places or not SpellLine.takes(marks, id))


## Where the sign of a mark is, on the screen.
func home_of(id: String) -> Vector2:
	return _cards[id].sign_at() if _cards.has(id) else global_position + size / 2.0


func _lay_out() -> void:
	_print.size = size
	var wide := size.x - SIDE - GUTTER
	var spare := maxf(size.y - TALL, 0.0) / 4.0
	var top := 24.0 + spare
	_headings.clear()
	for group: Array in GROUPS:
		_headings.append(top + HEADING * 0.45)
		top += HEADING
		var ids := LineMarks.of_kind(group[0])
		var across := maxi(group[3], mini(ids.size(), 4))
		for n in ids.size():
			var card := _cards[ids[n]]
			@warning_ignore("integer_division")
			var row := n / across
			# A last row that isn't full stands in the middle.
			var in_row := mini(ids.size() - row * across, across)
			card.size = Vector2(wide / across, group[2])
			card.position = Vector2(SIDE + (wide - card.size.x * in_row) / 2.0 + card.size.x * (n % across), top + card.size.y * row)
		top += (group[2] as float) * ceili(ids.size() / float(across)) + UNDER + spare
	_foot = top + 10.0
	_print.queue_redraw()


func _draw() -> void:
	var light := Color.WHITE
	# The right page's paper turned upside down, so that the stains aren't in the
	# same places.
	draw_primitive([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [light, light, light, light], [Vector2.ONE, Vector2(0, 1), Vector2.ZERO, Vector2(1, 0)], BookPrint.PAGE)


func _draw_print() -> void:
	var wide := size.x - SIDE - GUTTER
	for n in _headings.size():
		BookPrint.ruled(_print, GROUPS[n][1], Vector2(SIDE, _headings[n]), wide, 25)
	BookPrint.line(_print, "Thirteen marks. Each one always means the same.", Vector2(SIDE, _foot), wide, 18, Color(BookPrint.BLACK, 0.75), BookPrint.HAND)

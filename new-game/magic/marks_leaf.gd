class_name MarksLeaf
extends Control
## The left page of the book. It has every element and symbol there is, to take over
## to the other page, and at the top what they make together.

signal chosen(id: String)
signal lifted(id: String, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

const SIDE := 20.0
## Room by the spine.
const GUTTER := 34.0
const GLASS := 208.0
## How far down the lines about what it does can go, beside the glass.
const FOOT := 254.0
const TOP := 58.0
## What it says there while the page is empty.
const HOW_TO: Array[String] = ["Drag an element across, or tap it. Add as many as you like.", "Then put symbols round them. They say where it goes, how big it is and how long it lasts."]

var _cards: Array[PageCard] = []
var _glass := InkGlass.new()
var _print := Control.new()
var _more := InkWords.new()
## What the spell would do, line by line, and the first of them that is shown.
var _says: Array[String] = []
var _from := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	_print.texture_filter = TEXTURE_FILTER_LINEAR
	_print.draw.connect(_draw_print)
	add_child(_print)
	_glass.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(_glass)
	_more.texture_filter = TEXTURE_FILTER_LINEAR
	_more.pressed.connect(_on_more)
	add_child(_more)
	for id: String in PageMarks.elements() + PageMarks.symbols():
		var card := PageCard.new(id)
		card.texture_filter = TEXTURE_FILTER_LINEAR
		card.chosen.connect(chosen.emit)
		card.lifted.connect(lifted.emit)
		card.dragged.connect(dragged.emit)
		card.dropped.connect(dropped.emit)
		_cards.append(card)
		add_child(card)
	resized.connect(_lay_out)


## Shows what is on the page: every {id, at}, and what that comes to.
func show_for(plan: PagePlan, marks: Array[Dictionary]) -> void:
	for card in _cards:
		card.count = marks.reduce(func(sum: int, mark: Dictionary) -> int: return sum + int(mark.id == card.id), 0)
	_glass.show_for(plan.ball)
	var says: Array[String] = []
	if plan.ball.count():
		says = plan.lines(99)
	if says == _says:
		return
	_says = says
	_from = 0
	_tell()


func _on_more() -> void:
	_from += _how_many()
	if _from >= _says.size():
		_from = 0
	_tell()


func _tell() -> void:
	_more.visible = _how_many() < _says.size()
	_more.text = "☞  and %d more" % (_says.size() - _how_many())
	_print.queue_redraw()


## How many lines fit from the first one that is shown. When that isn't all of them,
## there has to be room for the one that says so.
func _how_many() -> int:
	for foot: float in [FOOT, _more.position.y]:
		var top := TOP
		var many := 0
		for line in _says.slice(_from):
			top += BookPrint.HAND.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, _more.size.x, 20).y + 3.0
			if top > foot:
				break
			many += 1
		if many == _says.size() or foot != FOOT:
			return maxi(many, 1)
	return 1


func _lay_out() -> void:
	_print.size = size
	var wide := size.x - SIDE - GUTTER
	_glass.position = Vector2(SIDE + 20.0, 34)
	_glass.size = Vector2.ONE * GLASS
	var beside := _glass.position.x + GLASS + 26.0
	_more.position = Vector2(beside, 228)
	_more.size = Vector2(size.x - GUTTER - beside, 30)
	# The rows share out whatever height there is.
	var rows := _rows()
	var elements := PageMarks.elements().size()
	for n in _cards.size():
		var card := _cards[n]
		var across := 4 if n < elements else 5
		@warning_ignore("integer_division")
		var row := (n if n < elements else n - elements) / across
		var column := (n if n < elements else n - elements) % across
		card.size = Vector2(wide / across, rows.element if n < elements else rows.symbol)
		card.position = Vector2(SIDE + card.size.x * column, (rows.elements if n < elements else rows.symbols) + card.size.y * row)
	_print.queue_redraw()


## Where the two groups start, and how tall their rows are.
func _rows() -> Dictionary:
	var top := 288.0
	var rows := ceili(PageMarks.symbols().size() / 5.0)
	var room := size.y - top - 34.0 - 8.0
	var symbol := minf(room / (rows + 2.36), 92.0)
	var element := symbol * 1.18
	return {elements = top, element = element, symbols = top + element * 2.0 + 34.0, symbol = symbol}


func _draw() -> void:
	var light := Color.WHITE
	# The right page's paper turned upside down, so that the stains aren't in the
	# same places.
	draw_primitive([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [light, light, light, light], [Vector2.ONE, Vector2(0, 1), Vector2.ZERO, Vector2(1, 0)], BookPrint.PAGE)


func _draw_print() -> void:
	var wide := size.x - SIDE - GUTTER
	var rows := _rows()
	BookPrint.ruled(_print, "Elements", Vector2(SIDE, rows.elements - 15.0), wide, 24)
	BookPrint.ruled(_print, "Symbols", Vector2(SIDE, rows.symbols - 13.0), wide, 24)
	var beside := _more.position.x
	BookPrint.line(_print, "What it does", Vector2(beside, 42), _more.size.x, 26, BookPrint.BLACK, BookPrint.TYPE, HORIZONTAL_ALIGNMENT_LEFT)
	var top := TOP
	for line in _says.slice(_from, _from + _how_many()) if _says else HOW_TO:
		top = BookPrint.lines(_print, line, Vector2(beside, top), _more.size.x, 20, BookPrint.BLACK, BookPrint.HAND) + 3.0
